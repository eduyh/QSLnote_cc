import SwiftUI
import AppKit
import QSLnoteCore
import QSLnoteShared

private enum JARLSourceFilterMode: Int, CaseIterable, Identifiable {
    case officialPeriod = 0
    case contestID = 1
    case dateRange = 2

    var id: Int { rawValue }
    var displayName: String {
        switch self {
        case .officialPeriod: return "開催期間 (自動)"
        case .contestID: return "CONTEST_ID 指定"
        case .dateRange: return "日時範囲"
        }
    }
}

private struct PersistedJARLDefaults: Codable {
    var address: String = ""
    var tel: String = ""
    var email: String = ""
    var licenseClass: String = ""
    var powerMeasurementKind: JARLPowerMeasurementKind = .rated
    var sentOperatorNameOrNumber: String = ""
    var opPlace: String = ""
    var powerSupply: String = ""
    var regClubNumber: String = ""
    var regClubName: String = ""
    var equipment: String = ""
    var comments: String = ""

    init(
        address: String = "",
        tel: String = "",
        email: String = "",
        licenseClass: String = "",
        powerMeasurementKind: JARLPowerMeasurementKind = .rated,
        sentOperatorNameOrNumber: String = "",
        opPlace: String = "",
        powerSupply: String = "",
        regClubNumber: String = "",
        regClubName: String = "",
        equipment: String = "",
        comments: String = ""
    ) {
        self.address = address
        self.tel = tel
        self.email = email
        self.licenseClass = licenseClass
        self.powerMeasurementKind = powerMeasurementKind
        self.sentOperatorNameOrNumber = sentOperatorNameOrNumber
        self.opPlace = opPlace
        self.powerSupply = powerSupply
        self.regClubNumber = regClubNumber
        self.regClubName = regClubName
        self.equipment = equipment
        self.comments = comments
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.address = try c.decodeIfPresent(String.self, forKey: .address) ?? ""
        self.tel = try c.decodeIfPresent(String.self, forKey: .tel) ?? ""
        self.email = try c.decodeIfPresent(String.self, forKey: .email) ?? ""
        self.licenseClass = try c.decodeIfPresent(String.self, forKey: .licenseClass) ?? ""
        self.powerMeasurementKind = try c.decodeIfPresent(JARLPowerMeasurementKind.self, forKey: .powerMeasurementKind) ?? .rated
        self.sentOperatorNameOrNumber = try c.decodeIfPresent(String.self, forKey: .sentOperatorNameOrNumber) ?? ""
        self.opPlace = try c.decodeIfPresent(String.self, forKey: .opPlace) ?? ""
        self.powerSupply = try c.decodeIfPresent(String.self, forKey: .powerSupply) ?? ""
        self.regClubNumber = try c.decodeIfPresent(String.self, forKey: .regClubNumber) ?? ""
        self.regClubName = try c.decodeIfPresent(String.self, forKey: .regClubName) ?? ""
        self.equipment = try c.decodeIfPresent(String.self, forKey: .equipment) ?? ""
        self.comments = try c.decodeIfPresent(String.self, forKey: .comments) ?? ""
    }
}

public struct JARLContestExportSheet: View {
    private static let defaultsKey = "QSLnote.jarlSubmissionDefaults.v1"

    @Environment(\.dismiss) private var dismiss
    @Bindable var store: LogbookStore
    let initialContestID: String?
    let initialPreset: JARLContestPreset?
    let initialYear: Int?

    @ViewState private var info = JARLContestSubmissionInfo()
    @ViewState private var sourceMode: JARLSourceFilterMode = .officialPeriod
    @ViewState private var contestYear: Int = 2027
    @ViewState private var selectedContestID: String = ""
    @ViewState private var rangeStart: Date = Date()
    @ViewState private var rangeEnd: Date = Date()

    @ViewState private var previewTab: Int = 0 // 0=電子ログ, 1=サマリー, 2=紙ログ
    @ViewState private var logPreviewPageIndex: Int = 0
    @ViewState private var didInitialize: Bool = false

    public init(
        store: LogbookStore,
        initialContestID: String? = nil,
        initialPreset: JARLContestPreset? = nil,
        initialYear: Int? = nil
    ) {
        self.store = store
        self.initialContestID = initialContestID
        self.initialPreset = initialPreset
        self.initialYear = initialYear
    }

    private var availableContestIDs: [String] {
        Array(Set(store.qsos.map { $0.contestId.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })).sorted()
    }

    private var availableYears: [Int] {
        let cal = Calendar(identifier: .gregorian)
        let currentYear = cal.component(.year, from: Date())
        let qsoYears = store.qsos.map { cal.component(.year, from: $0.qsoDateTime) }
        return Array(Set(qsoYears + [currentYear, currentYear - 1, currentYear + 1, contestYear])).sorted(by: >)
    }

    private var scopedQSOs: [QSORecord] {
        switch sourceMode {
        case .officialPeriod:
            guard let interval = JARLContestExporter.contestDateInterval(for: info.preset, year: contestYear) else {
                return store.qsos.filter { $0.qsoDateTime >= rangeStart && $0.qsoDateTime <= rangeEnd }
            }
            return store.qsos.filter { $0.qsoDateTime >= interval.start && $0.qsoDateTime <= interval.end }
        case .contestID:
            let target = selectedContestID.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !target.isEmpty else { return [] }
            return store.qsos.filter { $0.contestId.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == target }
        case .dateRange:
            return store.qsos.filter { $0.qsoDateTime >= rangeStart && $0.qsoDateTime <= rangeEnd }
        }
    }

    private var report: JARLContestCompiledReport {
        JARLContestExporter.compile(qsos: scopedQSOs, info: info)
    }

    private var electronicLogText: String {
        JARLContestExporter.generateElectronicLog(report: report, info: info)
    }

    private var fileBaseName: String {
        let rawCall = info.callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            .replacingOccurrences(of: "/", with: "-")
        let callPart = rawCall.isEmpty ? "JARL" : rawCall
        return "\(info.preset.filePrefix)\(contestYear)_\(callPart)"
    }

    public var body: some View {
        let currentReport = report
        VStack(spacing: 0) {
            headerBar
            Divider()

            HSplitView {
                configPane(report: currentReport)
                    .frame(minWidth: 380, idealWidth: 420, maxWidth: 470, maxHeight: .infinity)

                previewPane(report: currentReport)
                    .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
            }

            Divider()
            footerBar(report: currentReport)
        }
        .frame(minWidth: 940, idealWidth: 1080, minHeight: 680, idealHeight: 780)
        .onAppear {
            guard !didInitialize else { return }
            didInitialize = true
            setupInitialValues()
        }
        .onDisappear {
            saveDefaults()
        }
    }

    // MARK: - Header & Footer

    private var headerBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "doc.text.fill")
                .appFont(.title2)
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text("JARL コンテスト / QSOパーティ (NYP) 提出書類作成")
                    .appFont(.title3, weight: .bold)
                Text("JARL推奨電子ログ (R2.1) ・ A4サマリーシート ・ A4紙ログシート を一括生成できます。")
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func footerBar(report: JARLContestCompiledReport) -> some View {
        HStack(spacing: 10) {
            Button("閉じる") {
                saveDefaults()
                dismiss()
            }
            .keyboardShortcut(.cancelAction)

            Menu("JARL公式リンク") {
                Button("JARL コンテスト TOPページ") {
                    NSWorkspace.shared.open(JARLContestExporter.contestHomeURL)
                }
                Button("選択中コンテストの公式規約") {
                    NSWorkspace.shared.open(info.preset.rulesURL)
                }
                Divider()
                Button("Web電子ログアップロードページ") {
                    NSWorkspace.shared.open(JARLContestExporter.webUploadURL)
                }
                Button("QSOパーティ (NYP) 案内ページ") {
                    NSWorkspace.shared.open(JARLContestExporter.qsoPartyInfoURL)
                }
                Button("電子ログフォーマット仕様 (R2.1)") {
                    NSWorkspace.shared.open(JARLContestExporter.logFormatInfoURL)
                }
                Divider()
                Button("公式サマリーシート様式 (PDF)") {
                    NSWorkspace.shared.open(JARLContestExporter.officialSummarySheetPDFURL)
                }
                Button("公式ログシート様式 (PDF)") {
                    NSWorkspace.shared.open(JARLContestExporter.officialLogSheetPDFURL)
                }
            }
            .controlSize(.small)

            Spacer()

            Button {
                saveDefaults()
                if let url = JARLContestPrintService.exportElectronicLog(
                    text: electronicLogText,
                    defaultFilename: "\(fileBaseName)_elog.txt"
                ) {
                    store.showStatus("JARL電子ログ (R2.1) を保存しました: \(url.lastPathComponent)")
                }
            } label: {
                Label("電子ログ (.txt)", systemImage: "doc.plaintext")
            }
            .disabled(report.rows.isEmpty)

            Menu {
                Button("PDF保存...") { exportPDF(report: report, kind: .summaryOnly, suffix: "summary") }
                Button("印刷...") { printDoc(report: report, kind: .summaryOnly, label: "サマリーシート") }
            } label: {
                Label("サマリー", systemImage: "list.clipboard")
            }

            Menu {
                Button("PDF保存...") { exportPDF(report: report, kind: .logSheetOnly, suffix: "logsheet") }
                Button("印刷...") { printDoc(report: report, kind: .logSheetOnly, label: "紙ログシート") }
            } label: {
                Label("紙ログ", systemImage: "tablecells")
            }
            .disabled(report.rows.isEmpty)

            Menu {
                Button("一括PDF保存 (サマリー+紙ログ)...") { exportPDF(report: report, kind: .combined, suffix: "full") }
                Button("一括印刷 (サマリー+紙ログ)...") { printDoc(report: report, kind: .combined, label: "サマリー+紙ログ") }
            } label: {
                Label("一括PDF / 印刷", systemImage: "printer.fill")
            }
            .buttonStyle(.borderedProminent)
            .disabled(report.rows.isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    // MARK: - Left Config Pane

    private func configPane(report: JARLContestCompiledReport) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // Preset & source filter
                GroupBox("1. コンテスト種別・対象ログ抽出") {
                    VStack(alignment: .leading, spacing: 8) {
                        Picker("プリセット", selection: $info.preset) {
                            ForEach(JARLContestPreset.allCases) { p in
                                Text(p.displayName).tag(p)
                            }
                        }
                        .onChange(of: info.preset) { _, newPreset in
                            info.contestName = newPreset.officialContestName
                            info.categoryCode = newPreset.defaultCategoryCode
                            info.categoryName = newPreset.resolvedCategoryName(for: newPreset.defaultCategoryCode)
                            info.useUTC = (newPreset.defaultTimezone == .utc)
                            if let interval = JARLContestExporter.contestDateInterval(for: newPreset, year: contestYear) {
                                rangeStart = interval.start
                                rangeEnd = interval.end
                            }
                            if newPreset.requiresFDFields && info.fdCoefficient.isEmpty {
                                info.fdCoefficient = "2"
                            }
                        }

                        // Compact official rules summary for the selected contest
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text("周波数: \(info.preset.bandsSummary)")
                                    .appFont(.caption2, weight: .semibold)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Link("規約を見る", destination: info.preset.rulesURL)
                                    .appFont(.caption2)
                            }
                            Text(info.preset.exchangeSummary)
                                .appFont(.caption2)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(6)
                        .background(Color.secondary.opacity(0.07), in: RoundedRectangle(cornerRadius: 5))

                        TextField("コンテスト名 (<CONTESTNAME>)", text: $info.contestName)
                            .textFieldStyle(.roundedBorder)

                        Picker("抽出方法", selection: $sourceMode) {
                            ForEach(JARLSourceFilterMode.allCases) { m in
                                Text(m.displayName).tag(m)
                            }
                        }
                        .pickerStyle(.segmented)

                        switch sourceMode {
                        case .officialPeriod:
                            if info.preset == .custom {
                                Text("カスタムコンテストは「日時範囲」または「CONTEST_ID 指定」を使用してください。")
                                    .appFont(.caption2)
                                    .foregroundStyle(.secondary)
                            } else {
                                HStack(spacing: 8) {
                                    Picker("開催年", selection: $contestYear) {
                                        ForEach(availableYears, id: \.self) { yr in
                                            Text(verbatim: "\(yr)年").tag(yr)
                                        }
                                    }
                                    .frame(width: 110)
                                    Text(JARLContestExporter.formattedIntervalSummary(for: info.preset, year: contestYear))
                                        .appFont(.caption, design: .monospaced)
                                        .foregroundStyle(.secondary)
                                }
                            }

                        case .contestID:
                            if availableContestIDs.isEmpty {
                                Text("CONTEST_ID が記録された交信がありません。")
                                    .appFont(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                Picker("CONTEST_ID", selection: $selectedContestID) {
                                    ForEach(availableContestIDs, id: \.self) { cid in
                                        Text(cid).tag(cid)
                                    }
                                }
                            }

                        case .dateRange:
                            DatePicker("開始", selection: $rangeStart)
                            DatePicker("終了", selection: $rangeEnd)
                        }

                        // KPI / NYP 20-station progress
                        Divider()
                        if info.preset.isNYP {
                            let target = JARLContestExporter.nypRequiredStations
                            HStack {
                                Text(report.validQSOs >= target
                                     ? "✓ ステッカー申請条件達成 (\(report.validQSOs) / \(target) 局)"
                                     : "有効交信: \(report.validQSOs) / \(target) 局（あと \(target - report.validQSOs) 局）")
                                    .appFont(.caption, weight: .bold)
                                    .foregroundStyle(report.validQSOs >= target ? .green : .orange)
                                Spacer()
                                Text("重複 \(report.duplicateCount)")
                                    .appFont(.caption2, design: .monospaced)
                                    .foregroundStyle(.secondary)
                            }
                            ProgressView(value: Double(min(report.validQSOs, target)), total: Double(target))
                                .tint(report.validQSOs >= target ? .green : .orange)
                        } else {
                            HStack(spacing: 12) {
                                Text("QSO: \(report.totalQSOs)").appFont(.caption, weight: .bold, design: .monospaced)
                                Text("有効: \(report.validQSOs)").appFont(.caption, design: .monospaced)
                                Text("重複: \(report.duplicateCount)").appFont(.caption, design: .monospaced).foregroundStyle(report.duplicateCount > 0 ? .orange : .secondary)
                                Text("マルチ: \(report.totalMultipliers)").appFont(.caption, design: .monospaced).foregroundStyle(.blue)
                                Spacer()
                                Text("総得点: \(report.totalScore)").appFont(.caption, weight: .bold, design: .monospaced)
                            }
                        }
                    }
                    .padding(4)
                }

                // Entrant & category info
                GroupBox("2. サマリーシート・提出者情報") {
                    VStack(alignment: .leading, spacing: 8) {
                        labeledField("コールサイン", text: uppercased($info.callsign), monospaced: true)

                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 4) {
                                    Text("部門コード").appFont(.caption).foregroundStyle(.secondary)
                                    Menu("候補") {
                                        ForEach(info.preset.categorySuggestions, id: \.code) { item in
                                            Button(item.label) {
                                                info.categoryCode = item.code
                                                info.categoryName = info.preset.resolvedCategoryName(for: item.code)
                                            }
                                        }
                                    }
                                    .controlSize(.mini)
                                }
                                TextField("30", text: uppercased($info.categoryCode))
                                    .textFieldStyle(.roundedBorder)
                                    .appFont(.body, weight: .bold, design: .monospaced)
                            }
                            .frame(width: 118)

                            labeledField("部門名称 (自動補完可)", text: $info.categoryName)
                        }

                        HStack(spacing: 8) {
                            labeledField("最大電力 (W)", text: $info.maxPowerWatts, monospaced: true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("出力種別").appFont(.caption).foregroundStyle(.secondary)
                                Picker("出力種別", selection: $info.powerMeasurementKind) {
                                    ForEach(JARLPowerMeasurementKind.allCases) { kind in
                                        Text(kind.displayName).tag(kind)
                                    }
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)
                            }
                            .frame(width: 120)
                        }

                        labeledField(info.preset.isNYP ? "送信オペ名 (空欄時補完)" : "送信No (STX空欄時補完)", text: $info.sentOperatorNameOrNumber)

                        labeledField("氏名 / クラブ名称", text: $info.name)
                        labeledField("連絡先住所 (〒含む)", text: $info.address)
                        HStack(spacing: 8) {
                            labeledField("電話番号", text: $info.tel, monospaced: true)
                            labeledField("E-mail (電子提出必須)", text: $info.email, monospaced: true)
                        }
                        labeledField("無線従事者資格 (例: 第3級アマチュア無線技士)", text: $info.licenseClass)

                        HStack(spacing: 8) {
                            labeledField("運用地 (連絡先と同一時は空欄可)", text: $info.opPlace)
                            labeledField("ゲストオペ (任意)", text: uppercased($info.opCallsign), monospaced: true)
                        }

                        labeledField("使用した設備 (リグ名称・空中線)", text: $info.equipment)

                        if info.preset.requiresFDFields {
                            HStack(spacing: 8) {
                                labeledField("局種係数 (FD)", text: $info.fdCoefficient, monospaced: true)
                                labeledField("使用電源 (FD)", text: $info.powerSupply)
                            }
                        }

                        HStack(spacing: 8) {
                            labeledField("登録クラブ番号", text: $info.regClubNumber, monospaced: true)
                                .frame(width: 128)
                            labeledField("登録クラブ名称 (任意)", text: $info.regClubName)
                        }

                        Toggle("ログ時刻を UTC 表記にする（未チェック時は JST）", isOn: $info.useUTC)
                            .toggleStyle(.checkbox)

                        VStack(alignment: .leading, spacing: 3) {
                            Text("意見・感想 (COMMENTS)").appFont(.caption).foregroundStyle(.secondary)
                            TextField("任意", text: $info.comments, axis: .vertical)
                                .textFieldStyle(.roundedBorder)
                                .lineLimit(2...4)
                        }

                        DisclosureGroup("詳細項目（ニューカマー・シルバー/ジュニア・電源・マルチオペ・署名）") {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) {
                                    labeledField("局免許年月日 (PN用)", text: $info.licenseDate)
                                    labeledField("年齢 (XS/SOJR用)", text: $info.age, monospaced: true)
                                        .frame(width: 118)
                                }
                                if !info.preset.requiresFDFields {
                                    labeledField("使用電源 (任意)", text: $info.powerSupply)
                                }
                                labeledField("マルチオペ運用者リスト (任意)", text: $info.multiOpList)
                                labeledField("署名 (電子ログ用・紙サマリーは手書き用に空欄)", text: $info.signature)
                            }
                            .padding(.top, 4)
                        }
                        .appFont(.caption)
                    }
                    .padding(4)
                }

                // Validation warnings
                if !report.warnings.isEmpty {
                    GroupBox("提出前チェック (\(report.warnings.count) 件)") {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(Array(report.warnings.enumerated()), id: \.offset) { _, msg in
                                HStack(alignment: .top, spacing: 6) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundStyle(.orange)
                                        .appFont(.caption)
                                    Text(msg)
                                        .appFont(.caption)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(4)
                    }
                }
            }
            .padding(12)
        }
    }

    // MARK: - Right Preview Pane

    private func previewPane(report: JARLContestCompiledReport) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Picker("プレビュー", selection: $previewTab) {
                    Text("電子ログ (R2.1)").tag(0)
                    Text("サマリーシート (A4)").tag(1)
                    Text("紙ログ (A4)").tag(2)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 380)

                Spacer()

                if previewTab == 0 {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(electronicLogText, forType: .string)
                        store.showStatus("JARL電子ログ (R2.1) をクリップボードにコピーしました。")
                    } label: {
                        Label("コピー", systemImage: "doc.on.doc")
                    }
                    .controlSize(.small)
                } else if previewTab == 2 {
                    let totalLogPages = JARLContestDocumentRenderer.logPageCount(report: report)
                    let safeIdx = min(max(0, logPreviewPageIndex), max(0, totalLogPages - 1))
                    Button {
                        logPreviewPageIndex = max(0, safeIdx - 1)
                    } label: {
                        Image(systemName: "chevron.left")
                    }
                    .disabled(safeIdx <= 0)
                    Text("\(safeIdx + 1) / \(totalLogPages)")
                        .appFont(.caption, design: .monospaced)
                    Button {
                        logPreviewPageIndex = min(totalLogPages - 1, safeIdx + 1)
                    } label: {
                        Image(systemName: "chevron.right")
                    }
                    .disabled(safeIdx >= totalLogPages - 1)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.bar)

            Divider()

            switch previewTab {
            case 0:
                ScrollView([.vertical, .horizontal]) {
                    Text(electronicLogText)
                        .appFont(.caption, design: .monospaced)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .padding(14)
                }
                .background(Color(nsColor: .textBackgroundColor))

            case 1:
                pdfImagePreview(pageIndex: 0, report: report, kind: .summaryOnly)

            default:
                let totalLogPages = JARLContestDocumentRenderer.logPageCount(report: report)
                let safeIdx = min(max(0, logPreviewPageIndex), max(0, totalLogPages - 1))
                pdfImagePreview(pageIndex: safeIdx, report: report, kind: .logSheetOnly)
            }
        }
    }

    private func pdfImagePreview(pageIndex: Int, report: JARLContestCompiledReport, kind: JARLDocumentKind) -> some View {
        ScrollView {
            if let cgImg = JARLContestDocumentRenderer.renderPreviewImage(
                pageIndex: pageIndex,
                report: report,
                info: info,
                kind: kind,
                dpi: 132
            ) {
                let sz = JARLContestDocumentRenderer.a4PortraitSizePt
                Image(nsImage: NSImage(cgImage: cgImg, size: sz))
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(sz.width / sz.height, contentMode: .fit)
                    .shadow(color: .black.opacity(0.2), radius: 8, y: 3)
                    .padding(16)
                    .frame(maxWidth: .infinity)
            } else {
                Text("プレビューを生成できませんでした。")
                    .appFont(.callout)
                    .foregroundStyle(.secondary)
                    .padding(32)
            }
        }
        .background(Color(nsColor: .underPageBackgroundColor))
    }

    // MARK: - Helpers

    private func labeledField(_ label: String, text: Binding<String>, monospaced: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).appFont(.caption).foregroundStyle(.secondary)
            TextField("", text: text)
                .textFieldStyle(.roundedBorder)
                .appFont(.body, design: monospaced ? .monospaced : .default)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func uppercased(_ binding: Binding<String>) -> Binding<String> {
        Binding(get: { binding.wrappedValue }, set: { binding.wrappedValue = $0.uppercased() })
    }

    private func setupInitialValues() {
        let p = store.stationProfile
        let cal = Calendar(identifier: .gregorian)
        contestYear = initialYear ?? cal.component(.year, from: Date())
        let nypInterval = JARLContestExporter.nypDateInterval(year: contestYear)
        rangeStart = nypInterval.start
        rangeEnd = nypInterval.end

        info.callsign = p.myCallsign
        info.name = p.operatorName
        info.sentOperatorNameOrNumber = p.operatorName
        info.opPlace = p.myQth
        info.maxPowerWatts = p.defaultPowerWatts.map { $0.rounded() == $0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? ""
        info.categoryName = info.preset.resolvedCategoryName(for: info.categoryCode)

        let defaultEquipmentParts = [p.defaultRig, p.defaultAntenna]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !defaultEquipmentParts.isEmpty {
            info.equipment = defaultEquipmentParts.joined(separator: " / ")
        }

        if let data = UserDefaults.standard.data(forKey: Self.defaultsKey),
           let saved = try? JSONDecoder().decode(PersistedJARLDefaults.self, from: data) {
            if !saved.address.isEmpty { info.address = saved.address }
            if !saved.tel.isEmpty { info.tel = saved.tel }
            if !saved.email.isEmpty { info.email = saved.email }
            if !saved.licenseClass.isEmpty { info.licenseClass = saved.licenseClass }
            info.powerMeasurementKind = saved.powerMeasurementKind
            if !saved.sentOperatorNameOrNumber.isEmpty { info.sentOperatorNameOrNumber = saved.sentOperatorNameOrNumber }
            if !saved.opPlace.isEmpty { info.opPlace = saved.opPlace }
            if !saved.powerSupply.isEmpty { info.powerSupply = saved.powerSupply }
            if !saved.regClubNumber.isEmpty { info.regClubNumber = saved.regClubNumber }
            if !saved.regClubName.isEmpty { info.regClubName = saved.regClubName }
            if !saved.equipment.isEmpty { info.equipment = saved.equipment }
            if !saved.comments.isEmpty { info.comments = saved.comments }
        }

        if let cid = initialContestID, !cid.isEmpty {
            selectedContestID = cid
            sourceMode = .contestID
            let lower = cid.lowercased()
            if lower.contains("nyp") || lower.contains("qso") || lower.contains("party") {
                info.preset = .nyp
            } else if lower.contains("allja") || lower.contains("all ja") {
                info.preset = .allJA
            } else if lower.contains("6m") || lower.contains("6d") {
                info.preset = .sixMeterAndDown
            } else if lower.contains("iaru") {
                info.preset = .iaruHF
            } else if lower.contains("fd") || lower.contains("field") {
                info.preset = .fieldDay
            } else if lower.contains("acag") {
                info.preset = .acag
            } else if lower.contains("rtty") {
                info.preset = .worldWideRTTY
            } else if lower.contains("aadx") || lower.contains("all asian") {
                if lower.contains("ph") || lower.contains("ssb") {
                    info.preset = .allAsianDXPhone
                } else {
                    info.preset = .allAsianDXCW
                }
            } else {
                info.preset = .custom
                info.contestName = cid
            }
            if info.preset != .custom {
                info.contestName = info.preset.officialContestName
                info.categoryCode = info.preset.defaultCategoryCode
                info.categoryName = info.preset.resolvedCategoryName(for: info.preset.defaultCategoryCode)
                info.useUTC = (info.preset.defaultTimezone == .utc)
            }
        } else if let preset = initialPreset {
            info.preset = preset
            info.contestName = preset.officialContestName
            info.categoryCode = preset.defaultCategoryCode
            info.categoryName = preset.resolvedCategoryName(for: preset.defaultCategoryCode)
            info.useUTC = (preset.defaultTimezone == .utc)
            sourceMode = (preset == .custom) ? .dateRange : .officialPeriod
            if let interval = JARLContestExporter.contestDateInterval(for: preset, year: contestYear) {
                rangeStart = interval.start
                rangeEnd = interval.end
            }
            if preset.requiresFDFields && info.fdCoefficient.isEmpty {
                info.fdCoefficient = "2"
            }
            if let first = availableContestIDs.first {
                selectedContestID = first
            }
        } else if let first = availableContestIDs.first {
            selectedContestID = first
        }
    }

    private func saveDefaults() {
        let saved = PersistedJARLDefaults(
            address: info.address,
            tel: info.tel,
            email: info.email,
            licenseClass: info.licenseClass,
            powerMeasurementKind: info.powerMeasurementKind,
            sentOperatorNameOrNumber: info.sentOperatorNameOrNumber,
            opPlace: info.opPlace,
            powerSupply: info.powerSupply,
            regClubNumber: info.regClubNumber,
            regClubName: info.regClubName,
            equipment: info.equipment,
            comments: info.comments
        )
        if let data = try? JSONEncoder().encode(saved) {
            UserDefaults.standard.set(data, forKey: Self.defaultsKey)
        }
    }

    private func exportPDF(report: JARLContestCompiledReport, kind: JARLDocumentKind, suffix: String) {
        saveDefaults()
        if let url = JARLContestPrintService.exportPDF(
            report: report,
            info: info,
            kind: kind,
            defaultFilename: "\(fileBaseName)_\(suffix).pdf"
        ) {
            store.showStatus("PDFを書き出しました: \(url.lastPathComponent)")
        }
    }

    private func printDoc(report: JARLContestCompiledReport, kind: JARLDocumentKind, label: String) {
        saveDefaults()
        let title = "\(fileBaseName) \(label)"
        _ = JARLContestPrintService.printDocument(report: report, info: info, kind: kind, jobTitle: title)
    }
}
