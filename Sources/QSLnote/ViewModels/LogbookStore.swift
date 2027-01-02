import Foundation
import SwiftUI
import AppKit
import Observation
import QSLnoteCore
import QSLnoteShared

public enum AppSection: String, CaseIterable, Identifiable {
    case qsoEntry
    case logbook
    case analytics
    case qslStudio
    case electronicQSL
    case importExport
    case utilities
    case settings

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .qsoEntry: return "ログ入力"
        case .logbook: return "交信ログ一覧"
        case .analytics: return "アワード・集計"
        case .qslStudio: return "QSLカード作成・印刷"
        case .electronicQSL: return "電子QSL管理"
        case .importExport: return "インポート・エクスポート"
        case .utilities: return "便利ツール"
        case .settings: return "自局設定"
        }
    }

    public var systemImage: String {
        switch self {
        case .qsoEntry: return "square.and.pencil"
        case .logbook: return "list.bullet.rectangle"
        case .analytics: return "chart.bar.doc.horizontal"
        case .qslStudio: return "printer.filled.and.paper"
        case .electronicQSL: return "paperplane.circle"
        case .importExport: return "arrow.up.arrow.down.circle"
        case .utilities: return "wrench.and.screwdriver"
        case .settings: return "gearshape"
        }
    }
}

public struct PendingStationLocation: Equatable, Sendable {
    public let gridSquare: String
    public let qth: String
    public let jccJcg: String
    public let potaRef: String
    public let sotaRef: String

    public init(gridSquare: String, qth: String, jccJcg: String, potaRef: String = "", sotaRef: String = "") {
        self.gridSquare = gridSquare
        self.qth = qth
        self.jccJcg = jccJcg
        self.potaRef = potaRef
        self.sotaRef = sotaRef
    }
}

public struct ActiveGeoContext: Equatable, Sendable {
    public var callsign: String
    public var myGridSquare: String
    public var theirGridSquare: String
    public var theirQth: String

    public init(callsign: String = "", myGridSquare: String = "", theirGridSquare: String = "", theirQth: String = "") {
        self.callsign = callsign
        self.myGridSquare = myGridSquare
        self.theirGridSquare = theirGridSquare
        self.theirQth = theirQth
    }
}

public enum QSOFilterPreset: String, CaseIterable, Identifiable {
    case all
    case paperQueued
    case paperNotRcvd
    case eqslQueued
    case eqslNotRcvd

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .all: return "すべて"
        case .paperQueued: return "紙QSL 発送予定(予)"
        case .paperNotRcvd: return "紙QSL 未受領"
        case .eqslQueued: return "電子QSL 送信予定(予)"
        case .eqslNotRcvd: return "電子QSL 未受領"
        }
    }
}

@MainActor
@Observable
public final class LogbookStore {
    public var selectedSection: AppSection = .qsoEntry
    public var qsos: [QSORecord] = []
    public private(set) var historyByQSOID: [UUID: RadioHelpers.QSOHistoryInfo] = [:]
    public var templates: [QSLCardTemplate] = []
    public var stationProfile: StationProfile = StationProfile()
    public var stationPresets: [StationPreset] = []
    public var jccJcgOverrides: [JCCJCGOverride] = []
    public var customBands: [RadioHelpers.BandDefinition] = []
    public var integrityReport: DatabaseIntegrityReport?
    public let awardCatalogService = AwardCatalogService()
    public let jarlJCCUpdateService = JARLJCCUpdateService()
    public let callsignLookupService = CallsignLookupService()
    public let wsjtxService = WSJTXUDPListenerService()

    public var effectiveBands: [RadioHelpers.BandDefinition] {
        customBands.isEmpty ? RadioHelpers.bands : customBands
    }

    public var entryGeoContext: ActiveGeoContext = ActiveGeoContext()
    public var activeQSLPreviewQSO: QSORecord?

    public var currentSidebarGeoContext: ActiveGeoContext {
        let fallbackMyGL = stationProfile.myGridSquare
        switch selectedSection {
        case .qsoEntry:
            let myGL = entryGeoContext.myGridSquare.isEmpty ? fallbackMyGL : entryGeoContext.myGridSquare
            return ActiveGeoContext(
                callsign: entryGeoContext.callsign,
                myGridSquare: myGL,
                theirGridSquare: entryGeoContext.theirGridSquare,
                theirQth: entryGeoContext.theirQth
            )
        case .logbook:
            if selectedQSOIDs.count == 1,
               let id = selectedQSOIDs.first,
               let qso = qsos.first(where: { $0.id == id }) {
                return ActiveGeoContext(
                    callsign: qso.callsign,
                    myGridSquare: qso.myGridSquare.isEmpty ? fallbackMyGL : qso.myGridSquare,
                    theirGridSquare: qso.gridSquare,
                    theirQth: qso.qth
                )
            }
            if let qso = qsos.first(where: { !$0.gridSquare.isEmpty }) {
                return ActiveGeoContext(
                    callsign: qso.callsign,
                    myGridSquare: qso.myGridSquare.isEmpty ? fallbackMyGL : qso.myGridSquare,
                    theirGridSquare: qso.gridSquare,
                    theirQth: qso.qth
                )
            }
            return ActiveGeoContext(myGridSquare: fallbackMyGL)
        case .qslStudio:
            if let qso = activeQSLPreviewQSO ?? printQueueQSOs.first {
                return ActiveGeoContext(
                    callsign: qso.callsign,
                    myGridSquare: qso.myGridSquare.isEmpty ? fallbackMyGL : qso.myGridSquare,
                    theirGridSquare: qso.gridSquare,
                    theirQth: qso.qth
                )
            }
            return ActiveGeoContext(myGridSquare: fallbackMyGL)
        default:
            if !entryGeoContext.theirGridSquare.isEmpty {
                return ActiveGeoContext(
                    callsign: entryGeoContext.callsign,
                    myGridSquare: entryGeoContext.myGridSquare.isEmpty ? fallbackMyGL : entryGeoContext.myGridSquare,
                    theirGridSquare: entryGeoContext.theirGridSquare,
                    theirQth: entryGeoContext.theirQth
                )
            }
            if let qso = qsos.first(where: { !$0.gridSquare.isEmpty }) {
                return ActiveGeoContext(
                    callsign: qso.callsign,
                    myGridSquare: qso.myGridSquare.isEmpty ? fallbackMyGL : qso.myGridSquare,
                    theirGridSquare: qso.gridSquare,
                    theirQth: qso.qth
                )
            }
            return ActiveGeoContext(myGridSquare: fallbackMyGL)
        }
    }

    // Filtering & selection
    public var searchText: String = ""
    public var filterPreset: QSOFilterPreset = .all
    public var selectedBandFilter: String = "すべて"
    public var selectedModeFilter: String = "すべて"
    public var selectedQSOIDs: Set<UUID> = []

    // Sheets & notifications
    public var isPresentingNewQSO: Bool = false
    public var editingQSO: QSORecord?
    public var editingQSOInEntryForm: QSORecord?
    public var pendingStationLocationForEntry: PendingStationLocation?
    public var entryFormResetTrigger: Int = 0
    public var pendingDroppedADIFURL: URL?
    public var statusMessage: String?
    public var errorMessage: String?

    private static let uiTextSizeDefaultsKey = "QSLnote.uiTextSize.v1"

    public var uiTextSize: UITextSize = .standard {
        didSet {
            UserDefaults.standard.set(uiTextSize.rawValue, forKey: Self.uiTextSizeDefaultsKey)
        }
    }

    // QSL Studio state
    public var selectedTemplateID: UUID?
    public var printQueueIDs: Set<UUID> = []
    public var groupCardsByCallsign: Bool = true
    public var printSortOrder: RadioHelpers.QSLPrintSortOrder = .jarlBureau
    public var printLayoutMode: QSLPrintLayoutMode = .singleCard
    public var markPaperSentAfterPrint: Bool = true

    private let database: SQLiteDatabase

    public init(database: SQLiteDatabase? = nil) {
        if let database {
            self.database = database
        } else {
            do {
                self.database = try SQLiteDatabase(path: AppStoragePaths.databaseURL.path)
            } catch {
                // Fallback to in-memory so app still starts if disk location is unavailable
                self.database = try! SQLiteDatabase(path: ":memory:")
                self.errorMessage = "データベース起動エラー: \(error.localizedDescription)"
            }
        }
        jarlJCCUpdateService.loadCachedDatasetIfNeeded()
        callsignLookupService.loadLocalCachesIfNeeded()
        wsjtxService.onReceiveDatagram = { [weak self] data in
            self?.handleWSJTXDatagram(data)
        }
        if let storedSize = UITextSize(rawValue: UserDefaults.standard.integer(forKey: Self.uiTextSizeDefaultsKey)) {
            self.uiTextSize = storedSize
        }
        reloadAll()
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

    public func resetUITextSize() {
        guard uiTextSize != .standard else { return }
        uiTextSize = .standard
        showStatus("文字サイズ: 標準")
    }

    public var databasePath: String {
        database.path
    }

    public func reloadAll() {
        do {
            let report = database.runIntegrityCheck(full: false)
            integrityReport = report
            qsos = try database.fetchAllQSOs()
            rebuildHistoryIndex()
            templates = try database.fetchTemplates()
            stationProfile = try database.loadStationProfile()
            stationPresets = (try? database.loadStationPresets()) ?? []
            jccJcgOverrides = (try? database.loadJCCJCGOverrides()) ?? []
            customBands = (try? database.loadCustomBandPlan()) ?? []
            if selectedTemplateID == nil || !templates.contains(where: { $0.id == selectedTemplateID }) {
                selectedTemplateID = templates.first?.id
            }
            if !report.hasIssues {
                let referenced = Set(templates.compactMap(\.backgroundImageFilename))
                _ = AppStoragePaths.cleanupUnusedCardAssets(referencedFilenames: referenced)
            }
            if report.hasIssues {
                errorMessage = "\(report.summaryText)\n「自局設定 ＞ データベース・バックアップ」からSQLiteバックアップを作成し、内容をご確認ください。"
            }
            syncWSJTXListener()
        } catch {
            errorMessage = "データ読み込みに失敗しました: \(error.localizedDescription)"
        }
    }

    public func runFullIntegrityCheck() {
        let report = database.runIntegrityCheck(full: true)
        integrityReport = report
        if report.hasIssues {
            errorMessage = "\(report.summaryText)\n直ちに「SQLiteバックアップ」で退避することを推奨します。"
        } else {
            showStatus("データベース整合性チェック完了: \(report.summaryText)")
        }
    }

    public func exportSQLiteBackupWithSavePanel() -> Bool {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "QSLnote_backup_\(RadioHelpers.formatADIFDateUTC(Date())).sqlite"
        panel.allowedContentTypes = [.init(filenameExtension: "sqlite") ?? .data]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else {
            return false
        }
        do {
            try database.createBackupCopy(to: url)
            showStatus("SQLiteバックアップを保存しました: \(url.lastPathComponent)")
            return true
        } catch {
            errorMessage = "SQLiteバックアップエラー: \(error.localizedDescription)"
            return false
        }
    }

    // MARK: - JCC/JCG User Overrides

    public func upsertJCCJCGOverride(_ item: JCCJCGOverride) {
        var list = jccJcgOverrides
        if let idx = list.firstIndex(where: { $0.id == item.id }) {
            list[idx] = item
        } else {
            list.insert(item, at: 0)
        }
        persistJCCJCGOverrides(list, status: "JCC/JCGリストを更新しました。")
    }

    public func deleteJCCJCGOverride(id: UUID) {
        let list = jccJcgOverrides.filter { $0.id != id }
        persistJCCJCGOverrides(list, status: "カスタム項目を削除しました。")
    }

    public func replaceJCCJCGOverrides(_ list: [JCCJCGOverride], status: String) {
        persistJCCJCGOverrides(list, status: status)
    }

    public func resetJCCJCGOverrides() {
        persistJCCJCGOverrides([], status: "JCC/JCGカスタム設定をすべて削除し、内蔵リストのみに戻しました。")
    }

    private func persistJCCJCGOverrides(_ list: [JCCJCGOverride], status: String) {
        do {
            try database.saveJCCJCGOverrides(list)
            jccJcgOverrides = list
            showStatus(status)
        } catch {
            errorMessage = "JCC/JCG設定の保存に失敗しました: \(error.localizedDescription)"
        }
    }

    // MARK: - Station Presets

    public func upsertStationPreset(_ preset: StationPreset) {
        var list = stationPresets
        if let idx = list.firstIndex(where: { $0.id == preset.id }) {
            list[idx] = preset
        } else {
            list.append(preset)
        }
        persistStationPresets(list, status: "運用プリセット「\(preset.name)」を保存しました。")
    }

    public func deleteStationPreset(id: UUID) {
        let list = stationPresets.filter { $0.id != id }
        persistStationPresets(list, status: "運用プリセットを削除しました。")
    }

    public func moveStationPresets(fromOffsets source: IndexSet, toOffset destination: Int) {
        var list = stationPresets
        list.move(fromOffsets: source, toOffset: destination)
        persistStationPresets(list, status: "運用プリセットの並び順を更新しました。")
    }

    public func moveStationPreset(id: UUID, direction: Int) {
        var list = stationPresets
        guard let idx = list.firstIndex(where: { $0.id == id }) else { return }
        let target = idx + direction
        guard (0..<list.count).contains(target) else { return }
        list.swapAt(idx, target)
        persistStationPresets(list, status: "運用プリセットの並び順を更新しました。")
    }

    private func persistStationPresets(_ list: [StationPreset], status: String) {
        do {
            try database.saveStationPresets(list)
            stationPresets = list
            showStatus(status)
        } catch {
            errorMessage = "運用プリセットの保存に失敗しました: \(error.localizedDescription)"
        }
    }

    public func cleanupUnusedCardAssetsNow() {
        let referenced = Set(templates.compactMap(\.backgroundImageFilename))
        let removed = AppStoragePaths.cleanupUnusedCardAssets(referencedFilenames: referenced)
        if removed == 0 {
            showStatus("未使用の背景画像はありませんでした。")
        } else {
            showStatus("未使用の背景画像 \(removed) 件を削除しました。")
        }
    }

    // MARK: - Custom Band Plan

    public func saveCustomBandPlan(_ bands: [RadioHelpers.BandDefinition], status: String = "バンドプランを保存しました。") {
        do {
            try database.saveCustomBandPlan(bands)
            customBands = bands
            showStatus(status)
        } catch {
            errorMessage = "バンドプランの保存に失敗しました: \(error.localizedDescription)"
        }
    }

    public func resetBandPlanToDefault() {
        saveCustomBandPlan([], status: "バンドプランを内蔵デフォルトに戻しました。")
    }

    // MARK: - Computed Stats & Filtering

    public var filteredQSOs: [QSORecord] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return qsos.filter { q in
            switch filterPreset {
            case .all: break
            case .paperQueued: if q.paperQslStatus != .queued { return false }
            case .paperNotRcvd: if q.paperQslRcvdStatus != .pending { return false }
            case .eqslQueued: if !q.anyElectronicQslQueued { return false }
            case .eqslNotRcvd: if !q.anyElectronicQslRcvdPending { return false }
            }

            if selectedBandFilter != "すべて" && q.band.lowercased() != selectedBandFilter.lowercased() {
                return false
            }
            if selectedModeFilter != "すべて" && q.canonicalMode.uppercased() != selectedModeFilter.uppercased() {
                return false
            }

            if !query.isEmpty {
                let haystack = [
                    q.callsign, q.myCallsign, q.operatorName, q.qth, q.jccJcg, q.gridSquare,
                    q.theirPotaRef, q.myPotaRef, q.sotaRef, q.mySotaRef,
                    q.contestId, q.dxcc, q.country, q.otherAward, q.continent, q.iota, q.state, q.satName,
                    q.theirRig, q.qslMessage,
                    q.remarks, q.band, q.displayMode, q.sourceApp
                ].joined(separator: " ").lowercased()
                if !haystack.contains(query) {
                    return false
                }
            }
            return true
        }
    }

    public var uniqueCallsignCount: Int {
        Set(qsos.map { $0.callsign.uppercased() }).count
    }

    public var paperQueuedCount: Int { qsos.filter { $0.paperQslStatus == .queued }.count }
    public var paperSentCount: Int { qsos.filter(\.paperQslSent).count }
    public var paperRcvdCount: Int { qsos.filter(\.paperQslRcvd).count }
    public var eqslQueuedCount: Int { qsos.filter(\.anyElectronicQslQueued).count }
    public var eqslSentCount: Int { qsos.filter(\.anyElectronicQslSent).count }
    public var eqslRcvdCount: Int { qsos.filter(\.anyElectronicQslRcvd).count }

    public var availableBands: [String] {
        let used = Set(qsos.map(\.band).filter { !$0.isEmpty })
        return ["すべて"] + RadioHelpers.bandNames.filter { used.contains($0) } + Array(used.subtracting(Set(RadioHelpers.bandNames))).sorted()
    }

    public var availableModes: [String] {
        let used = Set(qsos.map(\.canonicalMode).filter { !$0.isEmpty })
        return ["すべて"] + used.sorted()
    }

    public var selectedTemplate: QSLCardTemplate? {
        guard let id = selectedTemplateID else { return templates.first }
        return templates.first(where: { $0.id == id }) ?? templates.first
    }

    public var printQueueQSOs: [QSORecord] {
        if printQueueIDs.isEmpty {
            let queued = qsos.filter { $0.paperQslStatus == .queued }
            if !queued.isEmpty { return queued }
            let unsent = qsos.filter { !$0.paperQslSent && $0.paperQslMethod != .none }
            return unsent.isEmpty ? Array(qsos.prefix(1)) : unsent
        }
        return qsos.filter { printQueueIDs.contains($0.id) }
    }

    // MARK: - QSO CRUD & Checkbox Toggles

    public func upsertQSO(_ qso: QSORecord) {
        var record = qso
        record.callsign = record.callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        record.updatedAt = Date()
        do {
            try database.upsertQSO(record)
            if let idx = qsos.firstIndex(where: { $0.id == record.id }) {
                qsos[idx] = record
            } else {
                qsos.append(record)
            }
            sortQSOsInMemory()
            rebuildHistoryIndex()
        } catch {
            errorMessage = "QSO保存に失敗しました: \(error.localizedDescription)"
        }
    }

    public func upsertQSOs(_ records: [QSORecord], status: String? = nil) {
        guard !records.isEmpty else { return }
        do {
            try database.upsertQSOs(records)
            qsos = try database.fetchAllQSOs()
            rebuildHistoryIndex()
            if let status {
                showStatus(status)
            }
        } catch {
            errorMessage = "一括保存に失敗しました: \(error.localizedDescription)"
        }
    }

    public func deleteQSOs(ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        do {
            try database.deleteQSOs(ids: Array(ids))
            qsos.removeAll { ids.contains($0.id) }
            rebuildHistoryIndex()
            selectedQSOIDs.subtract(ids)
            printQueueIDs.subtract(ids)
            showStatus("\(ids.count)件のQSOを削除しました。")
        } catch {
            errorMessage = "削除に失敗しました: \(error.localizedDescription)"
        }
    }

    public func setPaperQSLStatus(id: UUID, status: QSLSendStatus) {
        updateQSOField(id: id) { q in
            q.paperQslStatus = status
            if status == .none {
                q.paperQslMethod = .none
                if q.paperQslRcvdStatus == .pending {
                    q.paperQslRcvdStatus = .none
                }
            } else if q.paperQslMethod == .none {
                let fallback = stationProfile.defaultPaperQslMethod == .none ? .bureau : stationProfile.defaultPaperQslMethod
                q.paperQslMethod = fallback
                if q.paperQslRcvdStatus == .none {
                    q.paperQslRcvdStatus = .pending
                }
            }
        }
    }

    public func setPaperQSLMethod(id: UUID, method: PaperQSLMethod) {
        updateQSOField(id: id) { q in
            q.paperQslMethod = method
            if method == .none {
                if q.paperQslStatus == .queued {
                    q.paperQslStatus = .none
                }
                if q.paperQslRcvdStatus == .pending {
                    q.paperQslRcvdStatus = .none
                }
            } else {
                if q.paperQslStatus == .none {
                    q.paperQslStatus = .queued
                }
                if q.paperQslRcvdStatus == .none {
                    q.paperQslRcvdStatus = .pending
                }
            }
        }
    }

    public func setPaperQSLRcvdStatus(id: UUID, status: QSLReceiveStatus) {
        updateQSOField(id: id) { $0.paperQslRcvdStatus = status }
    }

    public func setEQSLStatus(id: UUID, status: QSLSendStatus) {
        updateQSOField(id: id) { $0.eqslStatus = status }
    }

    public func setEQSLRcvdStatus(id: UUID, status: QSLReceiveStatus) {
        updateQSOField(id: id) { $0.eqslRcvdStatus = status }
    }

    public func setLoTWStatus(id: UUID, status: QSLSendStatus) {
        updateQSOField(id: id) { $0.lotwStatus = status }
    }

    public func setLoTWRcvdStatus(id: UUID, status: QSLReceiveStatus) {
        updateQSOField(id: id) { $0.lotwRcvdStatus = status }
    }

    public func setCustomEQSLStatus(id: UUID, status: QSLSendStatus) {
        updateQSOField(id: id) { $0.customEqslStatus = status }
    }

    public func setCustomEQSLRcvdStatus(id: UUID, status: QSLReceiveStatus) {
        updateQSOField(id: id) { $0.customEqslRcvdStatus = status }
    }

    public func setPaperQSLSent(id: UUID, value: Bool) {
        setPaperQSLStatus(id: id, status: value ? .sent : .none)
    }

    public func setPaperQSLRcvd(id: UUID, value: Bool) {
        updateQSOField(id: id) { q in
            q.paperQslRcvd = value
            q.paperQslRcvdDate = value ? (q.paperQslRcvdDate ?? Date()) : nil
        }
    }

    public func setEQSLSent(id: UUID, value: Bool) {
        setEQSLStatus(id: id, status: value ? .sent : .none)
    }

    public func setEQSLRcvd(id: UUID, value: Bool) {
        updateQSOField(id: id) { q in
            q.eqslRcvd = value
            q.eqslRcvdDate = value ? (q.eqslRcvdDate ?? Date()) : nil
        }
    }

    public func setLoTWSent(id: UUID, value: Bool) {
        setLoTWStatus(id: id, status: value ? .sent : .none)
    }

    public func setLoTWRcvd(id: UUID, value: Bool) {
        updateQSOField(id: id) { q in
            q.lotwRcvd = value
            q.lotwRcvdDate = value ? (q.lotwRcvdDate ?? Date()) : nil
        }
    }

    public func setCustomEQSLSent(id: UUID, value: Bool) {
        setCustomEQSLStatus(id: id, status: value ? .sent : .none)
    }

    public func setCustomEQSLRcvd(id: UUID, value: Bool) {
        updateQSOField(id: id) { q in
            q.customEqslRcvd = value
            q.customEqslRcvdDate = value ? (q.customEqslRcvdDate ?? Date()) : nil
        }
    }

    public func markPaperQSLSentBatch(ids: Set<UUID>) {
        let now = Date()
        var updated: [QSORecord] = []
        for q in qsos where ids.contains(q.id) {
            var copy = q
            copy.paperQslStatus = .sent
            copy.paperQslSentDate = now
            if copy.paperQslMethod == .none {
                copy.paperQslMethod = stationProfile.defaultPaperQslMethod == .none ? .bureau : stationProfile.defaultPaperQslMethod
            }
            copy.updatedAt = now
            updated.append(copy)
        }
        upsertQSOs(updated, status: "\(updated.count)件を紙QSL「送」にしました。")
    }

    private func updateQSOField(id: UUID, mutate: (inout QSORecord) -> Void) {
        guard let idx = qsos.firstIndex(where: { $0.id == id }) else { return }
        var copy = qsos[idx]
        mutate(&copy)
        copy.updatedAt = Date()
        do {
            try database.upsertQSO(copy)
            qsos[idx] = copy
        } catch {
            errorMessage = "QSL状態の更新に失敗しました: \(error.localizedDescription)"
        }
    }

    private func sortQSOsInMemory() {
        qsos.sort {
            if $0.qsoDateTime != $1.qsoDateTime {
                return $0.qsoDateTime > $1.qsoDateTime
            }
            return $0.callsign < $1.callsign
        }
    }

    // MARK: - Templates

    public func saveTemplate(_ template: QSLCardTemplate) {
        var copy = template
        copy.updatedAt = Date()
        do {
            try database.upsertTemplate(copy)
            if let idx = templates.firstIndex(where: { $0.id == copy.id }) {
                templates[idx] = copy
            } else {
                templates.append(copy)
                templates.sort { $0.name < $1.name }
            }
            selectedTemplateID = copy.id
        } catch {
            errorMessage = "テンプレート保存に失敗しました: \(error.localizedDescription)"
        }
    }

    public func duplicateTemplate(_ template: QSLCardTemplate) {
        var copy = template
        copy.id = UUID()
        copy.name = "\(template.name) のコピー"
        copy.updatedAt = Date()
        saveTemplate(copy)
        showStatus("テンプレート「\(copy.name)」を作成しました。")
    }

    public func deleteTemplate(id: UUID) {
        guard templates.count > 1 else {
            errorMessage = "最後の1件のテンプレートは削除できません。"
            return
        }
        do {
            try database.deleteTemplate(id: id)
            templates.removeAll { $0.id == id }
            if selectedTemplateID == id {
                selectedTemplateID = templates.first?.id
            }
            showStatus("テンプレートを削除しました。")
        } catch {
            errorMessage = "テンプレート削除に失敗しました: \(error.localizedDescription)"
        }
    }

    public func resetBuiltInTemplates() {
        for tpl in QSLCardTemplate.builtInTemplates {
            saveTemplate(tpl)
        }
        showStatus("標準テンプレート3種を復元しました。")
    }

    // MARK: - WSJT-X / JTDX UDP Integration

    public func syncWSJTXListener() {
        let settings = stationProfile.wsjtxSettings
        if settings.enabled {
            let port = max(1024, min(65535, settings.udpPort))
            wsjtxService.start(port: port, bindAllInterfaces: settings.bindAllInterfaces)
        } else {
            wsjtxService.stop()
        }
    }

    private func handleWSJTXDatagram(_ data: Data) {
        guard let message = WSJTXUDPParser.parse(datagram: data, bands: effectiveBands) else {
            return
        }
        switch message {
        case .heartbeat(let clientId, let version):
            let label = version.isEmpty ? clientId : "\(clientId) \(version)"
            wsjtxService.updateObservedStatus(clientName: label, status: nil)

        case .status(let status):
            wsjtxService.updateObservedStatus(clientName: status.clientId, status: status)

        case .qsoLogged(let clientId, let record):
            ingestWSJTXQSOs([record], clientId: clientId)

        case .loggedADIF(let clientId, let records):
            ingestWSJTXQSOs(records, clientId: clientId)

        case .other:
            break
        }
    }

    private func ingestWSJTXQSOs(_ incoming: [QSORecord], clientId: String) {
        guard !incoming.isEmpty else { return }
        let profile = stationProfile
        let wsjtx = profile.wsjtxSettings

        let prepared: [QSORecord] = incoming.map { raw in
            var rec = raw
            if wsjtx.autoFillFromProfile {
                if rec.myCallsign.isEmpty { rec.myCallsign = profile.myCallsign }
                if rec.myGridSquare.isEmpty { rec.myGridSquare = profile.myGridSquare }
                if rec.myQth.isEmpty { rec.myQth = profile.myQth }
                if rec.myJccJcg.isEmpty { rec.myJccJcg = profile.myJccJcg }
                if rec.myRig.isEmpty { rec.myRig = profile.defaultRig }
                if rec.myAntenna.isEmpty { rec.myAntenna = profile.defaultAntenna }
                if rec.qslMessage.isEmpty { rec.qslMessage = profile.defaultQslMessage }
            }
            if wsjtx.applyDefaultQSLFlags
                && rec.paperQslStatus == .none
                && rec.eqslStatus == .none
                && rec.lotwStatus == .none
                && rec.customEqslStatus == .none {
                rec.paperQslMethod = profile.defaultPaperQslMethod
                rec.paperQslStatus = profile.defaultPaperQslStatus
                rec.paperQslRcvdStatus = profile.defaultPaperQslRcvdStatus
                rec.eqslStatus = profile.defaultEqslStatus
                rec.eqslRcvdStatus = profile.defaultEqslRcvdStatus
                rec.lotwStatus = profile.defaultLotwStatus
                rec.lotwRcvdStatus = profile.defaultLotwRcvdStatus
                rec.customEqslStatus = profile.defaultCustomEqslStatus
                rec.customEqslRcvdStatus = profile.defaultCustomEqslRcvdStatus
            }
            if profile.lookupSettings.enableCTYAutoFill,
               let cty = callsignLookupService.offlineCTYResult(for: rec.callsign) {
                if rec.country.isEmpty { rec.country = cty.country }
                if rec.dxcc.isEmpty { rec.dxcc = cty.dxcc }
                if rec.continent.isEmpty { rec.continent = cty.continent }
                if rec.cqZone.isEmpty { rec.cqZone = cty.cqZone }
                if rec.ituZone.isEmpty { rec.ituZone = cty.ituZone }
            }
            return rec
        }

        let plan = QSOImportMerger.analyze(existing: qsos, incoming: prepared)
        let toSave = QSOImportMerger.apply(plan: plan, policy: .fillBlanks)
        guard !toSave.isEmpty else { return }

        do {
            try database.upsertQSOs(toSave)
            qsos = try database.fetchAllQSOs()
            rebuildHistoryIndex()
            if let firstNew = plan.newRecords.first {
                let src = clientId.isEmpty ? "WSJT-X" : clientId
                let summary = "\(firstNew.callsign) (\(firstNew.band) \(firstNew.displayMode))"
                wsjtxService.recordLoggedQSO(summary: summary)
                showStatus("\(src) から自動記録: \(summary)")
            }
        } catch {
            errorMessage = "WSJT-X ログの自動保存に失敗しました: \(error.localizedDescription)"
        }
    }

    // MARK: - Station Profile

    public func saveStationProfile(_ profile: StationProfile, silent: Bool = false) {
        do {
            try database.saveStationProfile(profile)
            stationProfile = profile
            syncWSJTXListener()
            if !silent {
                showStatus("自局設定を保存しました。")
            }
        } catch {
            errorMessage = "設定の保存に失敗しました: \(error.localizedDescription)"
        }
    }

    public func recordLastOperatingParams(band: String, frequencyMHz: Double?, mode: String) {
        var profile = stationProfile
        profile.lastBand = band.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        profile.lastFrequencyMHz = frequencyMHz
        profile.lastMode = mode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        saveStationProfile(profile, silent: true)
    }

    public func resolvedInitialOperatingParams() -> (band: String, frequencyMHz: Double?, mode: String) {
        let p = stationProfile
        let latest = qsos.first
        let band = (p.lastBand?.isEmpty == false ? p.lastBand : nil)
            ?? (latest?.band.isEmpty == false ? latest?.band : nil)
            ?? (p.defaultBand.isEmpty ? "70cm" : p.defaultBand)
        let mode = (p.lastMode?.isEmpty == false ? p.lastMode : nil)
            ?? (latest?.displayMode.isEmpty == false ? latest?.displayMode : nil)
            ?? (p.defaultMode.isEmpty ? "FM" : p.defaultMode)
        let freq = p.lastFrequencyMHz
            ?? latest?.frequencyMHz
            ?? RadioHelpers.defaultFrequency(forBand: band, mode: mode)
            ?? 433.000
        return (band, freq, mode)
    }

    // MARK: - Queue & Samples

    public func sendSelectionToPrintQueue() {
        guard !selectedQSOIDs.isEmpty else { return }
        printQueueIDs = selectedQSOIDs
        selectedSection = .qslStudio
        showStatus("\(selectedQSOIDs.count)件のQSOをカード印刷キューへ送りました。")
    }

    public func loadQueuedPaperIntoQueue() {
        printQueueIDs = Set(qsos.filter { $0.paperQslStatus == .queued }.map(\.id))
        showStatus("紙QSL発送予定(予)の \(printQueueIDs.count)件をキューに読み込みました。")
    }

    public func loadUnsentPaperIntoQueue() {
        printQueueIDs = Set(qsos.filter { !$0.paperQslSent && $0.paperQslMethod != .none }.map(\.id))
        showStatus("紙QSL未発送の \(printQueueIDs.count)件をキューに読み込みました。")
    }

    public func loadSampleData() {
        let samples = SampleData.sampleQSOs(station: stationProfile)
        upsertQSOs(samples, status: "サンプル交信ログ \(samples.count)件を追加しました。")
    }

    public func handleDroppedADIF(url: URL) {
        pendingDroppedADIFURL = url
        selectedSection = .importExport
    }

    public func showStatus(_ message: String) {
        statusMessage = message
        Task {
            try? await Task.sleep(for: .seconds(4))
            if self.statusMessage == message {
                self.statusMessage = nil
            }
        }
    }

    public func historyInfo(for qsoID: UUID) -> RadioHelpers.QSOHistoryInfo {
        historyByQSOID[qsoID] ?? RadioHelpers.QSOHistoryInfo(ordinal: 1, pastBands: [])
    }

    private func rebuildHistoryIndex() {
        historyByQSOID = RadioHelpers.buildHistoryIndex(for: qsos)
    }

    public func previousQSOs(forCallsign callsign: String) -> [QSORecord] {
        let cleaned = callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard cleaned.count >= 3 else { return [] }
        let base = RadioHelpers.baseCallsign(cleaned)
        return qsos
            .filter { $0.callsign.uppercased() == cleaned || $0.normalizedBaseCallsign == base }
            .sorted { $0.qsoDateTime > $1.qsoDateTime }
    }

    public func focusNewQSOEntry() {
        editingQSOInEntryForm = nil
        entryFormResetTrigger += 1
        selectedSection = .qsoEntry
    }

    public func newQSODraft() -> QSORecord {
        let initial = resolvedInitialOperatingParams()
        let defRST = RadioHelpers.defaultRST(forMode: initial.mode)
        return QSORecord(
            callsign: "",
            qsoDateTime: Date(),
            frequencyMHz: initial.frequencyMHz,
            band: initial.band,
            mode: initial.mode,
            rstSent: defRST,
            rstRcvd: defRST,
            txPowerWatts: stationProfile.defaultPowerWatts,
            myRig: stationProfile.defaultRig,
            myAntenna: stationProfile.defaultAntenna,
            myQth: stationProfile.myQth,
            myJccJcg: stationProfile.myJccJcg,
            myGridSquare: stationProfile.myGridSquare,
            myCallsign: stationProfile.myCallsign,
            myPotaRef: stationProfile.defaultPotaRef,
            mySotaRef: stationProfile.defaultSotaRef,
            qslMessage: stationProfile.defaultQslMessage,
            sourceApp: "QSLnote",
            paperQslQueued: stationProfile.defaultPaperQslStatus == .queued,
            paperQslSent: stationProfile.defaultPaperQslStatus == .sent,
            paperQslRcvdPending: stationProfile.defaultPaperQslRcvdStatus == .pending,
            paperQslRcvd: stationProfile.defaultPaperQslRcvdStatus == .received,
            paperQslMethod: stationProfile.defaultPaperQslStatus == .none ? .none : stationProfile.defaultPaperQslMethod,
            eqslQueued: stationProfile.defaultEqslStatus == .queued,
            eqslSent: stationProfile.defaultEqslStatus == .sent,
            eqslRcvdPending: stationProfile.defaultEqslRcvdStatus == .pending,
            eqslRcvd: stationProfile.defaultEqslRcvdStatus == .received,
            lotwQueued: stationProfile.defaultLotwStatus == .queued,
            lotwSent: stationProfile.defaultLotwStatus == .sent,
            lotwRcvdPending: stationProfile.defaultLotwRcvdStatus == .pending,
            lotwRcvd: stationProfile.defaultLotwRcvdStatus == .received,
            customEqslQueued: stationProfile.defaultCustomEqslStatus == .queued,
            customEqslSent: stationProfile.defaultCustomEqslStatus == .sent,
            customEqslRcvdPending: stationProfile.defaultCustomEqslRcvdStatus == .pending,
            customEqslRcvd: stationProfile.defaultCustomEqslRcvdStatus == .received
        )
    }

    // MARK: - File Export Helpers

    public func exportADIFWithSavePanel(records: [QSORecord], profile: ADIFExportProfile, defaultFilename: String) -> Bool {
        guard !records.isEmpty else {
            errorMessage = "出力対象のQSOがありません。"
            return false
        }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = defaultFilename
        panel.allowedContentTypes = [.init(filenameExtension: "adi") ?? .plainText]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else {
            return false
        }
        let adif = ADIFExporter.export(qsos: records, profile: profile, station: stationProfile)
        do {
            try adif.write(to: url, atomically: true, encoding: .utf8)
            showStatus("ADIF (\(records.count)件) を保存しました: \(url.lastPathComponent)")
            return true
        } catch {
            errorMessage = "ADIF保存エラー: \(error.localizedDescription)"
            return false
        }
    }
}
