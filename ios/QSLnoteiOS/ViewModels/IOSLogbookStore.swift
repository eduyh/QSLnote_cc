import Foundation
import Observation
import QSLnoteCore
import QSLnoteShared

public enum IOSAppTab: Int, CaseIterable, Identifiable, Sendable {
    case qsoEntry = 0
    case logbook = 1
    case importExport = 2
    case utilities = 3
    case settings = 4

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .qsoEntry: return "ログ入力"
        case .logbook: return "ログ一覧"
        case .importExport: return "Mac合流"
        case .utilities: return "便利ツール"
        case .settings: return "自局設定"
        }
    }

    public var systemImage: String {
        switch self {
        case .qsoEntry: return "square.and.pencil"
        case .logbook: return "list.bullet.rectangle"
        case .importExport: return "arrow.left.arrow.right.circle"
        case .utilities: return "wrench.and.screwdriver"
        case .settings: return "gearshape"
        }
    }
}

public enum IOSQSOFilterPreset: String, CaseIterable, Identifiable, Sendable {
    case all = "すべて"
    case paperQueued = "紙QSL予定"
    case eqslQueued = "電子QSL予定"
    case portableAward = "POTA/SOTA"

    public var id: String { rawValue }
}

public struct IOSPendingStationLocation: Equatable, Sendable {
    public let gridSquare: String
    public let qth: String
    public let jccJcg: String
    public let potaRef: String?
    public let sotaRef: String?

    public init(
        gridSquare: String,
        qth: String,
        jccJcg: String,
        potaRef: String? = nil,
        sotaRef: String? = nil
    ) {
        self.gridSquare = gridSquare
        self.qth = qth
        self.jccJcg = jccJcg
        self.potaRef = potaRef
        self.sotaRef = sotaRef
    }
}

public struct SigningExpirationInfo: Sendable {
    public let expirationDate: Date
    public let isEstimated: Bool

    public var daysRemaining: Int {
        let cal = Calendar.current
        let startToday = cal.startOfDay(for: Date())
        let startExp = cal.startOfDay(for: expirationDate)
        return cal.dateComponents([.day], from: startToday, to: startExp).day ?? 0
    }

    public var isExpiringSoon: Bool {
        daysRemaining <= 2
    }

    public static func detect() -> SigningExpirationInfo? {
        if let profileURL = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
           let data = try? Data(contentsOf: profileURL),
           let raw = String(data: data, encoding: .isoLatin1),
           let keyRange = raw.range(of: "<key>ExpirationDate</key>"),
           let dateStart = raw.range(of: "<date>", range: keyRange.upperBound..<raw.endIndex),
           let dateEnd = raw.range(of: "</date>", range: dateStart.upperBound..<raw.endIndex) {
            let isoString = String(raw[dateStart.upperBound..<dateEnd.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            let iso = ISO8601DateFormatter()
            if let expDate = iso.date(from: isoString) {
                return SigningExpirationInfo(expirationDate: expDate, isEstimated: false)
            }
        }

        if let execURL = Bundle.main.executableURL,
           let attrs = try? FileManager.default.attributesOfItem(atPath: execURL.path),
           let modDate = attrs[.modificationDate] as? Date {
            return SigningExpirationInfo(
                expirationDate: modDate.addingTimeInterval(7 * 86_400),
                isEstimated: true
            )
        }
        return nil
    }
}

@MainActor
@Observable
public final class IOSLogbookStore {
    public var selectedTab: IOSAppTab = .qsoEntry

    // Data
    public private(set) var qsos: [QSORecord] = []
    public var stationProfile: StationProfile = StationProfile()
    public var stationPresets: [StationPreset] = []
    public var jccJcgOverrides: [JCCJCGOverride] = []
    public var customBands: [RadioHelpers.BandDefinition] = []
    public private(set) var integrityReport: DatabaseIntegrityReport?
    private var historyIndex: [UUID: RadioHelpers.QSOHistoryInfo] = [:]

    // Shared services
    public let jarlJCCUpdateService = JARLJCCUpdateService()
    public let awardCatalogService = AwardCatalogService()
    public let callsignLookupService = CallsignLookupService()

    // Filter state
    public var searchText: String = ""
    public var filterPreset: IOSQSOFilterPreset = .all
    public var selectedBandFilter: String = "すべて"
    public var selectedModeFilter: String = "すべて"

    // Cross-tab actions & feedback
    public var pendingStationLocationForEntry: IOSPendingStationLocation?
    public var incomingADIFURL: URL?
    public var statusMessage: String?
    public var errorMessage: String?
    public private(set) var signingInfo: SigningExpirationInfo?

    // UI text scaling (persisted)
    private static let uiTextSizeDefaultsKey = "QSLnote.iOS.uiTextSize.v1"
    public var uiTextSize: UITextSize = .standard {
        didSet {
            UserDefaults.standard.set(uiTextSize.rawValue, forKey: Self.uiTextSizeDefaultsKey)
        }
    }

    private let database: SQLiteDatabase
    private var statusClearTask: Task<Void, Never>?

    public init(database: SQLiteDatabase? = nil) {
        if let database {
            self.database = database
        } else {
            do {
                self.database = try SQLiteDatabase(path: AppStoragePaths.databaseURL.path)
            } catch {
                self.database = try! SQLiteDatabase(path: ":memory:")
                self.errorMessage = "データベース起動エラー: \(error.localizedDescription)"
            }
        }
        if let stored = UITextSize(rawValue: UserDefaults.standard.integer(forKey: Self.uiTextSizeDefaultsKey)) {
            self.uiTextSize = stored
        }
        self.signingInfo = SigningExpirationInfo.detect()
        jarlJCCUpdateService.loadCachedDatasetIfNeeded()
        callsignLookupService.loadLocalCachesIfNeeded()
        reloadAll()
    }

    public var databasePath: String { database.path }

    public var effectiveBands: [RadioHelpers.BandDefinition] {
        customBands.isEmpty ? RadioHelpers.bands : customBands
    }

    public var uniqueCallsignCount: Int {
        Set(qsos.map { RadioHelpers.baseCallsign($0.callsign).uppercased() }.filter { !$0.isEmpty }).count
    }

    public var availableBands: [String] {
        ["すべて"] + RadioHelpers.orderedUniqueBands(from: qsos)
    }

    public var availableModes: [String] {
        let modes = Set(qsos.map(\.displayMode).filter { !$0.isEmpty }).sorted()
        return ["すべて"] + modes
    }

    public var filteredQSOs: [QSORecord] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return qsos.filter { rec in
            if selectedBandFilter != "すべて" && rec.band != selectedBandFilter { return false }
            if selectedModeFilter != "すべて" && rec.displayMode != selectedModeFilter { return false }
            switch filterPreset {
            case .all: break
            case .paperQueued:
                if !rec.paperQslQueued { return false }
            case .eqslQueued:
                if !(rec.eqslQueued || rec.lotwQueued || rec.customEqslQueued) { return false }
            case .portableAward:
                let hasAward = !rec.myPotaRef.isEmpty || !rec.theirPotaRef.isEmpty || !rec.mySotaRef.isEmpty || !rec.sotaRef.isEmpty
                if !hasAward { return false }
            }
            guard !q.isEmpty else { return true }
            return rec.callsign.lowercased().contains(q)
                || rec.myCallsign.lowercased().contains(q)
                || rec.operatorName.lowercased().contains(q)
                || rec.qth.lowercased().contains(q)
                || rec.jccJcg.lowercased().contains(q)
                || rec.gridSquare.lowercased().contains(q)
                || rec.myPotaRef.lowercased().contains(q)
                || rec.theirPotaRef.lowercased().contains(q)
                || rec.mySotaRef.lowercased().contains(q)
                || rec.sotaRef.lowercased().contains(q)
                || rec.remarks.lowercased().contains(q)
                || rec.band.lowercased().contains(q)
                || rec.displayMode.lowercased().contains(q)
        }
    }

    public func reloadAll() {
        do {
            let report = database.runIntegrityCheck(full: false)
            integrityReport = report
            qsos = try database.fetchAllQSOs()
            historyIndex = RadioHelpers.buildHistoryIndex(for: qsos)
            stationProfile = try database.loadStationProfile()
            stationPresets = (try? database.loadStationPresets()) ?? []
            jccJcgOverrides = (try? database.loadJCCJCGOverrides()) ?? []
            customBands = (try? database.loadCustomBandPlan()) ?? []
            if report.hasIssues {
                errorMessage = "\(report.summaryText)\n「自局設定 ＞ データベース管理」からバックアップを退避してください。"
            }
        } catch {
            errorMessage = "データ読み込みに失敗しました: \(error.localizedDescription)"
        }
    }

    public func runFullIntegrityCheck() {
        let report = database.runIntegrityCheck(full: true)
        integrityReport = report
        if report.hasIssues {
            errorMessage = report.summaryText
        } else {
            showStatus("データベース整合性チェック: 異常なし")
        }
    }

    public func increaseUITextSize() {
        let next = uiTextSize.increased
        guard next != uiTextSize else { return }
        uiTextSize = next
        showStatus("文字サイズ: \(next.displayName)")
    }

    public func decreaseUITextSize() {
        let next = uiTextSize.decreased
        guard next != uiTextSize else { return }
        uiTextSize = next
        showStatus("文字サイズ: \(next.displayName)")
    }

    public func showStatus(_ message: String) {
        statusMessage = message
        statusClearTask?.cancel()
        statusClearTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(3.0))
            if self?.statusMessage == message {
                self?.statusMessage = nil
            }
        }
    }

    public func historyInfo(for qsoID: UUID) -> RadioHelpers.QSOHistoryInfo {
        historyIndex[qsoID] ?? RadioHelpers.QSOHistoryInfo(ordinal: 1, pastBands: [])
    }

    public func previousQSOs(forCallsign callsign: String) -> [QSORecord] {
        let target = RadioHelpers.baseCallsign(callsign).uppercased()
        guard target.count >= 3 else { return [] }
        return qsos.filter { RadioHelpers.baseCallsign($0.callsign).uppercased() == target }
    }

    public func resolvedInitialOperatingParams() -> (band: String, mode: String, frequencyMHz: Double?) {
        if let latest = qsos.first {
            let b = latest.band.isEmpty ? stationProfile.defaultBand : latest.band
            let m = latest.displayMode.isEmpty ? stationProfile.defaultMode : latest.displayMode
            let f = latest.frequencyMHz ?? RadioHelpers.defaultFrequency(forBand: b, mode: m)
            return (b, m, f)
        }
        let b = stationProfile.defaultBand
        let m = stationProfile.defaultMode
        let f = RadioHelpers.defaultFrequency(forBand: b, mode: m)
        return (b, m, f)
    }

    public func upsertQSO(_ record: QSORecord) {
        var updated = record
        updated.callsign = updated.callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        updated.myCallsign = updated.myCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        updated.updatedAt = Date()
        do {
            try database.upsertQSO(updated)
            qsos = try database.fetchAllQSOs()
            historyIndex = RadioHelpers.buildHistoryIndex(for: qsos)
        } catch {
            errorMessage = "交信の保存に失敗しました: \(error.localizedDescription)"
        }
    }

    public func deleteQSO(id: UUID) {
        deleteQSOs(ids: [id])
    }

    public func deleteQSOs(ids: [UUID]) {
        guard !ids.isEmpty else { return }
        do {
            try database.deleteQSOs(ids: ids)
            qsos = try database.fetchAllQSOs()
            historyIndex = RadioHelpers.buildHistoryIndex(for: qsos)
            showStatus("\(ids.count) 件の交信を削除しました。")
        } catch {
            errorMessage = "交信の削除に失敗しました: \(error.localizedDescription)"
        }
    }

    public func saveStationProfile(_ profile: StationProfile) {
        do {
            try database.saveStationProfile(profile)
            stationProfile = profile
            showStatus("自局設定を保存しました。")
        } catch {
            errorMessage = "自局設定の保存に失敗しました: \(error.localizedDescription)"
        }
    }

    public func saveStationPresets(_ presets: [StationPreset]) {
        do {
            try database.saveStationPresets(presets)
            stationPresets = presets
        } catch {
            errorMessage = "プリセットの保存に失敗しました: \(error.localizedDescription)"
        }
    }

    public func saveJCCJCGOverrides(_ overrides: [JCCJCGOverride]) {
        do {
            try database.saveJCCJCGOverrides(overrides)
            jccJcgOverrides = overrides
        } catch {
            errorMessage = "JCC/JCG設定の保存に失敗しました: \(error.localizedDescription)"
        }
    }

    public func saveCustomBandPlan(_ bands: [RadioHelpers.BandDefinition]) {
        do {
            try database.saveCustomBandPlan(bands)
            customBands = bands
            showStatus("バンドプランを保存しました。")
        } catch {
            errorMessage = "バンドプランの保存に失敗しました: \(error.localizedDescription)"
        }
    }

    public func loadSampleData() {
        do {
            let samples = SampleData.sampleQSOs(station: stationProfile)
            try database.upsertQSOs(samples)
            qsos = try database.fetchAllQSOs()
            historyIndex = RadioHelpers.buildHistoryIndex(for: qsos)
            showStatus("サンプル交信ログ \(samples.count) 件を追加しました。")
        } catch {
            errorMessage = "サンプルデータの追加に失敗しました: \(error.localizedDescription)"
        }
    }

    public func handleIncomingFileURL(_ url: URL) {
        let ext = url.pathExtension.lowercased()
        guard ext == "adi" || ext == "adif" else { return }
        incomingADIFURL = url
        selectedTab = .importExport
    }

    public func prepareADIFExportURL(records: [QSORecord], profile: ADIFExportProfile, filenamePrefix: String = "QSLnote_iOS") -> URL? {
        let content = ADIFExporter.export(qsos: records, profile: profile, station: stationProfile)
        let datePart = RadioHelpers.formatADIFDateUTC(Date())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(filenamePrefix)_\(datePart).adi")
        do {
            try content.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            errorMessage = "ADIFファイルの作成に失敗しました: \(error.localizedDescription)"
            return nil
        }
    }

    public func prepareSQLiteBackupURL() -> URL? {
        let datePart = RadioHelpers.formatADIFDateUTC(Date())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("QSLnote_iOS_backup_\(datePart).sqlite")
        try? FileManager.default.removeItem(at: url)
        do {
            try database.createBackupCopy(to: url)
            return url
        } catch {
            errorMessage = "バックアップ作成に失敗しました: \(error.localizedDescription)"
            return nil
        }
    }

    public func previewADIFImport(from url: URL) throws -> (parseResult: ADIFParseResult, plan: MergePlan) {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        let parseResult = try ADIFParser.parse(url: url)
        let plan = QSOImportMerger.analyze(existing: qsos, incoming: parseResult.records)
        return (parseResult, plan)
    }

    public func applyADIFImport(plan: MergePlan, policy: DuplicatePolicy) {
        let toSave = QSOImportMerger.apply(plan: plan, policy: policy)
        guard !toSave.isEmpty else {
            showStatus("追加・更新対象の交信はありませんでした。")
            return
        }
        do {
            try database.upsertQSOs(toSave)
            qsos = try database.fetchAllQSOs()
            historyIndex = RadioHelpers.buildHistoryIndex(for: qsos)
            showStatus("\(toSave.count) 件の交信を取り込み・統合しました。")
        } catch {
            errorMessage = "インポート保存に失敗しました: \(error.localizedDescription)"
        }
    }
}
