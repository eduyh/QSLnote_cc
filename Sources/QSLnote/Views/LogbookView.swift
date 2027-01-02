import SwiftUI
import QSLnoteCore
import QSLnoteShared

private enum LogbookColumn: String, CaseIterable, Identifiable {
    // Default visible (15)
    case dateTime
    case callsign
    case myCallsign
    case qsoCount
    case pastBands
    case bandFreq
    case mode
    case rst
    case operatorName
    case qthJcc
    case paperQsl
    case eqsl
    case lotw
    case qslMessage
    case remarks

    // Optional (default hidden, 8)
    case gridSquare
    case power
    case potaSota
    case myQth
    case rigAntenna
    case contest
    case otherAward
    case customEqsl

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dateTime: return "日時"
        case .callsign: return "相手コール"
        case .myCallsign: return "自局コール"
        case .qsoCount: return "回数"
        case .pastBands: return "過去バンド"
        case .bandFreq: return "バンド/周波数"
        case .mode: return "モード"
        case .rst: return "RST"
        case .operatorName: return "名前"
        case .qthJcc: return "QTH / JCC"
        case .paperQsl: return "紙QSL"
        case .eqsl: return "eQSL"
        case .lotw: return "LoTW"
        case .qslMessage: return "付記 (QSLMSG)"
        case .remarks: return "メモ / 備考"
        case .gridSquare: return "GL"
        case .power: return "出力"
        case .potaSota: return "POTA / SOTA"
        case .myQth: return "自局QTH / GL"
        case .rigAntenna: return "リグ / アンテナ"
        case .contest: return "コンテスト"
        case .otherAward: return "その他アワード"
        case .customEqsl: return "汎用電子QSL"
        }
    }

    var defaultVisible: Bool {
        switch self {
        case .gridSquare, .power, .potaSota, .myQth, .rigAntenna, .contest, .otherAward, .customEqsl:
            return false
        default:
            return true
        }
    }
}

public struct LogbookView: View {
    private static let columnCustomizationDefaultsKey = "QSLnote.logbookColumnCustomization.v1"

    @Bindable var store: LogbookStore
    @ViewState private var columnCustomization = TableColumnCustomization<QSORecord>()
    @ViewState private var didLoadColumnCustomization = false
    @ViewState private var isPresentingColumnPicker = false

    public init(store: LogbookStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Top summary KPI strip
            summaryStrip
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.bar)

            Divider()

            // Filter & search bar
            filterBar
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

            Divider()

            // Main content: Table + optional inspector
            HSplitView {
                logTable
                    .frame(minWidth: 680, maxWidth: .infinity, maxHeight: .infinity)

                if store.selectedQSOIDs.count == 1,
                   let selectedID = store.selectedQSOIDs.first,
                   let qso = store.qsos.first(where: { $0.id == selectedID }) {
                    let scale = store.uiTextSize.scaleFactor
                    QSOInspectorView(store: store, qso: qso)
                        .frame(
                            minWidth: (250 * scale).rounded(),
                            idealWidth: (280 * scale).rounded(),
                            maxWidth: (380 * scale).rounded()
                        )
                }
            }
        }
        .navigationTitle("交信ログ一覧")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    store.focusNewQSOEntry()
                } label: {
                    Label("新規QSO", systemImage: "plus")
                }

                Button {
                    store.sendSelectionToPrintQueue()
                } label: {
                    Label("カードを印刷", systemImage: "printer")
                }
                .disabled(store.selectedQSOIDs.isEmpty)

                Button(role: .destructive) {
                    store.deleteQSOs(ids: store.selectedQSOIDs)
                } label: {
                    Label("削除", systemImage: "trash")
                }
                .disabled(store.selectedQSOIDs.isEmpty)
            }
        }
    }

    private var summaryStrip: some View {
        HStack(spacing: 12) {
            SummaryPill(title: "総交信", value: "\(store.qsos.count)", color: .primary)
            SummaryPill(title: "ユニーク局", value: "\(store.uniqueCallsignCount)", color: .secondary)
            SummaryPill(title: "紙QSL 予/送/受", value: "\(store.paperQueuedCount)/\(store.paperSentCount)/\(store.paperRcvdCount)", color: .orange)
            SummaryPill(title: "電子QSL 予/送/受", value: "\(store.eqslQueuedCount)/\(store.eqslSentCount)/\(store.eqslRcvdCount)", color: .blue)
            Spacer()
            if store.qsos.isEmpty {
                Button("サンプルデータを読み込む") {
                    store.loadSampleData()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }

    private var filterBar: some View {
        HStack(spacing: 10) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("コールサイン・QTH・名前・備考で検索...", text: $store.searchText)
                    .textFieldStyle(.plain)
                if !store.searchText.isEmpty {
                    Button {
                        store.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 7))

            Picker("状態", selection: $store.filterPreset) {
                ForEach(QSOFilterPreset.allCases) { preset in
                    Text(preset.displayName).tag(preset)
                }
            }
            .frame(width: 155)

            Picker("バンド", selection: $store.selectedBandFilter) {
                ForEach(store.availableBands, id: \.self) { band in
                    Text(band).tag(band)
                }
            }
            .frame(width: 115)

            Picker("モード", selection: $store.selectedModeFilter) {
                ForEach(store.availableModes, id: \.self) { mode in
                    Text(mode).tag(mode)
                }
            }
            .frame(width: 115)

            if !store.selectedQSOIDs.isEmpty {
                Button("選択(\(store.selectedQSOIDs.count))を紙発済に") {
                    store.markPaperQSLSentBatch(ids: store.selectedQSOIDs)
                }
                .controlSize(.small)
            }

            Button {
                isPresentingColumnPicker = true
            } label: {
                Label("表示項目", systemImage: "slider.horizontal.3")
            }
            .controlSize(.small)
            .popover(isPresented: $isPresentingColumnPicker, arrowEdge: .bottom) {
                columnPickerPopover
            }
        }
    }

    private var visibleColumnCount: Int {
        LogbookColumn.allCases.filter { isColumnVisible($0) }.count
    }

    private func isColumnVisible(_ column: LogbookColumn) -> Bool {
        switch columnCustomization[visibility: column.rawValue] {
        case .visible: return true
        case .hidden: return false
        default: return column.defaultVisible
        }
    }

    private func bindingForColumn(_ column: LogbookColumn) -> Binding<Bool> {
        Binding(
            get: { isColumnVisible(column) },
            set: { isOn in
                columnCustomization[visibility: column.rawValue] = isOn ? .visible : .hidden
            }
        )
    }

    private var columnPickerPopover: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("表示項目 (\(visibleColumnCount)/\(LogbookColumn.allCases.count))")
                    .appFont(.caption, weight: .bold)
                Spacer()
                Button("デフォルトに戻す") {
                    columnCustomization = TableColumnCustomization<QSORecord>()
                }
                .controlSize(.mini)
            }

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(LogbookColumn.allCases) { col in
                        Toggle(col.title, isOn: bindingForColumn(col))
                            .toggleStyle(.checkbox)
                            .appFont(.caption)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 300)

            Text("※ 列ヘッダーの右クリックやドラッグでの並び替えにも対応しています。")
                .appFont(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(width: 240)
    }

    private func loadColumnCustomizationIfNeeded() {
        guard !didLoadColumnCustomization else { return }
        didLoadColumnCustomization = true
        guard let data = UserDefaults.standard.data(forKey: Self.columnCustomizationDefaultsKey),
              let decoded = try? JSONDecoder().decode(TableColumnCustomization<QSORecord>.self, from: data) else {
            return
        }
        columnCustomization = decoded
    }

    private func saveColumnCustomization() {
        guard didLoadColumnCustomization,
              let data = try? JSONEncoder().encode(columnCustomization) else {
            return
        }
        UserDefaults.standard.set(data, forKey: Self.columnCustomizationDefaultsKey)
    }

    @ViewBuilder
    private var logTable: some View {
        if store.filteredQSOs.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "waveform.path.ecg")
                    .appFont(size: 40)
                    .foregroundStyle(.tertiary)
                Text(store.qsos.isEmpty ? "まだ交信ログがありません" : "条件に一致するQSOが見つかりません")
                    .appFont(.headline)
                    .foregroundStyle(.secondary)
                if store.qsos.isEmpty {
                    HStack(spacing: 12) {
                        Button("新規QSOを登録") {
                            store.isPresentingNewQSO = true
                        }
                        .buttonStyle(.borderedProminent)
                        Button("ADIFを読み込む") {
                            store.selectedSection = .importExport
                        }
                        .buttonStyle(.bordered)
                        Button("サンプルログを試す") {
                            store.loadSampleData()
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            Table(store.filteredQSOs, selection: $store.selectedQSOIDs, columnCustomization: $columnCustomization) {
                Group {
                    TableColumn("日時 (\(store.stationProfile.displayTimezone.shortLabel))") { (qso: QSORecord) in
                        Text(RadioHelpers.formatCompactDateTime(qso.qsoDateTime, timezone: store.stationProfile.displayTimezone))
                            .appFont(.caption2, design: .monospaced)
                            .lineLimit(1)
                    }
                    .width(min: 90, ideal: 98)
                    .customizationID(LogbookColumn.dateTime.rawValue)
                    .defaultVisibility(LogbookColumn.dateTime.defaultVisible ? .visible : .hidden)

                    TableColumn("相手コール") { (qso: QSORecord) in
                        Text(qso.callsign)
                            .appFont(.caption, weight: .bold, design: .monospaced)
                            .lineLimit(1)
                    }
                    .width(min: 74, ideal: 86)
                    .customizationID(LogbookColumn.callsign.rawValue)
                    .defaultVisibility(LogbookColumn.callsign.defaultVisible ? .visible : .hidden)

                    TableColumn("自局コール") { (qso: QSORecord) in
                        let hasOwn = !qso.myCallsign.isEmpty
                        let display = hasOwn ? qso.myCallsign : store.stationProfile.myCallsign
                        Text(display.isEmpty ? "—" : display)
                            .appFont(.caption2, design: .monospaced)
                            .foregroundStyle(hasOwn ? .primary : .secondary)
                            .lineLimit(1)
                    }
                    .width(min: 70, ideal: 86)
                    .customizationID(LogbookColumn.myCallsign.rawValue)
                    .defaultVisibility(LogbookColumn.myCallsign.defaultVisible ? .visible : .hidden)

                    TableColumn("回数") { (qso: QSORecord) in
                        let info = store.historyInfo(for: qso.id)
                        Text("\(info.ordinal)回")
                            .appFont(size: 10, weight: info.ordinal > 1 ? .bold : .regular)
                            .padding(.horizontal, info.ordinal > 1 ? 4 : 0)
                            .padding(.vertical, 1)
                            .background(info.ordinal > 1 ? Color.blue.opacity(0.16) : Color.clear, in: RoundedRectangle(cornerRadius: 3))
                            .foregroundStyle(info.ordinal > 1 ? Color.blue : Color.secondary)
                    }
                    .width(min: 36, ideal: 40)
                    .customizationID(LogbookColumn.qsoCount.rawValue)
                    .defaultVisibility(LogbookColumn.qsoCount.defaultVisible ? .visible : .hidden)

                    TableColumn("過去バンド") { (qso: QSORecord) in
                        let info = store.historyInfo(for: qso.id)
                        Text(info.pastBands.isEmpty ? "—" : info.pastBands.joined(separator: ","))
                            .appFont(.caption2, design: .monospaced)
                            .foregroundStyle(info.pastBands.isEmpty ? .tertiary : .secondary)
                            .lineLimit(1)
                            .help(info.pastBands.isEmpty ? "初回交信" : "過去の交信バンド: \(info.pastBands.joined(separator: ", "))")
                    }
                    .width(min: 60, ideal: 78)
                    .customizationID(LogbookColumn.pastBands.rawValue)
                    .defaultVisibility(LogbookColumn.pastBands.defaultVisible ? .visible : .hidden)

                    TableColumn("バンド/周波数") { (qso: QSORecord) in
                        Text(qso.frequencyMHz != nil ? "\(qso.band) \(qso.formattedFrequency)" : qso.band)
                            .appFont(.caption2, design: .monospaced)
                            .lineLimit(1)
                    }
                    .width(min: 78, ideal: 90)
                    .customizationID(LogbookColumn.bandFreq.rawValue)
                    .defaultVisibility(LogbookColumn.bandFreq.defaultVisible ? .visible : .hidden)

                    TableColumn("モード") { (qso: QSORecord) in
                        Text(qso.displayMode)
                            .appFont(.caption2, weight: .bold)
                            .lineLimit(1)
                    }
                    .width(min: 42, ideal: 50)
                    .customizationID(LogbookColumn.mode.rawValue)
                    .defaultVisibility(LogbookColumn.mode.defaultVisible ? .visible : .hidden)

                    TableColumn("RST") { (qso: QSORecord) in
                        Text("\(qso.rstSent)/\(qso.rstRcvd)")
                            .appFont(.caption2, design: .monospaced)
                            .lineLimit(1)
                    }
                    .width(min: 48, ideal: 54)
                    .customizationID(LogbookColumn.rst.rawValue)
                    .defaultVisibility(LogbookColumn.rst.defaultVisible ? .visible : .hidden)
                }

                Group {
                    TableColumn("名前") { (qso: QSORecord) in
                        Text(qso.operatorName.isEmpty ? "—" : qso.operatorName)
                            .appFont(.caption2)
                            .foregroundStyle(qso.operatorName.isEmpty ? .tertiary : .primary)
                            .lineLimit(1)
                    }
                    .width(min: 54, ideal: 70)
                    .customizationID(LogbookColumn.operatorName.rawValue)
                    .defaultVisibility(LogbookColumn.operatorName.defaultVisible ? .visible : .hidden)

                    TableColumn("QTH / JCC") { (qso: QSORecord) in
                        let text = [qso.qth, qso.jccJcg].filter { !$0.isEmpty }.joined(separator: " ")
                        Text(text.isEmpty ? "—" : text)
                            .appFont(.caption2)
                            .foregroundStyle(text.isEmpty ? .tertiary : .primary)
                            .lineLimit(1)
                    }
                    .width(min: 92, ideal: 126)
                    .customizationID(LogbookColumn.qthJcc.rawValue)
                    .defaultVisibility(LogbookColumn.qthJcc.defaultVisible ? .visible : .hidden)

                    TableColumn("紙QSL") { (qso: QSORecord) in
                        QSLCompactControl(
                            status: qso.paperQslStatus,
                            rcvdStatus: qso.paperQslRcvdStatus,
                            compact: true,
                            onStatusChange: { store.setPaperQSLStatus(id: qso.id, status: $0) },
                            onRcvdStatusChange: { store.setPaperQSLRcvdStatus(id: qso.id, status: $0) }
                        )
                    }
                    .width(min: 54, ideal: 58)
                    .customizationID(LogbookColumn.paperQsl.rawValue)
                    .defaultVisibility(LogbookColumn.paperQsl.defaultVisible ? .visible : .hidden)

                    TableColumn("eQSL") { (qso: QSORecord) in
                        QSLCompactControl(
                            status: qso.eqslStatus,
                            rcvdStatus: qso.eqslRcvdStatus,
                            compact: true,
                            onStatusChange: { store.setEQSLStatus(id: qso.id, status: $0) },
                            onRcvdStatusChange: { store.setEQSLRcvdStatus(id: qso.id, status: $0) }
                        )
                    }
                    .width(min: 54, ideal: 58)
                    .customizationID(LogbookColumn.eqsl.rawValue)
                    .defaultVisibility(LogbookColumn.eqsl.defaultVisible ? .visible : .hidden)

                    TableColumn("LoTW") { (qso: QSORecord) in
                        QSLCompactControl(
                            status: qso.lotwStatus,
                            rcvdStatus: qso.lotwRcvdStatus,
                            compact: true,
                            onStatusChange: { store.setLoTWStatus(id: qso.id, status: $0) },
                            onRcvdStatusChange: { store.setLoTWRcvdStatus(id: qso.id, status: $0) }
                        )
                    }
                    .width(min: 54, ideal: 58)
                    .customizationID(LogbookColumn.lotw.rawValue)
                    .defaultVisibility(LogbookColumn.lotw.defaultVisible ? .visible : .hidden)

                    TableColumn("付記 (QSLMSG)") { (qso: QSORecord) in
                        Text(qso.qslMessage.isEmpty ? "—" : qso.qslMessage)
                            .appFont(.caption2)
                            .foregroundStyle(qso.qslMessage.isEmpty ? .tertiary : .primary)
                            .lineLimit(1)
                            .help(qso.qslMessage)
                    }
                    .width(min: 76, ideal: 120)
                    .customizationID(LogbookColumn.qslMessage.rawValue)
                    .defaultVisibility(LogbookColumn.qslMessage.defaultVisible ? .visible : .hidden)

                    TableColumn("メモ / 備考") { (qso: QSORecord) in
                        Text(qso.remarks.isEmpty ? "—" : qso.remarks)
                            .appFont(.caption2)
                            .foregroundStyle(qso.remarks.isEmpty ? .tertiary : .secondary)
                            .lineLimit(1)
                            .help(qso.remarks)
                    }
                    .width(min: 72, ideal: 112)
                    .customizationID(LogbookColumn.remarks.rawValue)
                    .defaultVisibility(LogbookColumn.remarks.defaultVisible ? .visible : .hidden)
                }

                Group {
                    TableColumn("GL") { (qso: QSORecord) in
                        Text(qso.gridSquare.isEmpty ? "—" : qso.gridSquare)
                            .appFont(.caption2, design: .monospaced)
                            .foregroundStyle(qso.gridSquare.isEmpty ? .tertiary : .primary)
                            .lineLimit(1)
                    }
                    .width(min: 54, ideal: 64)
                    .customizationID(LogbookColumn.gridSquare.rawValue)
                    .defaultVisibility(LogbookColumn.gridSquare.defaultVisible ? .visible : .hidden)

                    TableColumn("出力") { (qso: QSORecord) in
                        Text(qso.formattedPower.isEmpty ? "—" : qso.formattedPower)
                            .appFont(.caption2, design: .monospaced)
                            .foregroundStyle(qso.formattedPower.isEmpty ? .tertiary : .secondary)
                            .lineLimit(1)
                    }
                    .width(min: 44, ideal: 52)
                    .customizationID(LogbookColumn.power.rawValue)
                    .defaultVisibility(LogbookColumn.power.defaultVisible ? .visible : .hidden)

                    TableColumn("POTA / SOTA") { (qso: QSORecord) in
                        let text = [qso.theirPotaRef, qso.sotaRef, qso.myPotaRef.isEmpty ? "" : "自:\(qso.myPotaRef)", qso.mySotaRef.isEmpty ? "" : "自:\(qso.mySotaRef)"]
                            .filter { !$0.isEmpty }.joined(separator: " ")
                        Text(text.isEmpty ? "—" : text)
                            .appFont(.caption2, design: .monospaced)
                            .foregroundStyle(text.isEmpty ? .tertiary : .primary)
                            .lineLimit(1)
                            .help(text)
                    }
                    .width(min: 80, ideal: 118)
                    .customizationID(LogbookColumn.potaSota.rawValue)
                    .defaultVisibility(LogbookColumn.potaSota.defaultVisible ? .visible : .hidden)

                    TableColumn("自局QTH / GL") { (qso: QSORecord) in
                        let text = [qso.myQth, qso.myGridSquare].filter { !$0.isEmpty }.joined(separator: " ")
                        Text(text.isEmpty ? "—" : text)
                            .appFont(.caption2)
                            .foregroundStyle(text.isEmpty ? .tertiary : .secondary)
                            .lineLimit(1)
                            .help(text)
                    }
                    .width(min: 86, ideal: 120)
                    .customizationID(LogbookColumn.myQth.rawValue)
                    .defaultVisibility(LogbookColumn.myQth.defaultVisible ? .visible : .hidden)

                    TableColumn("リグ / アンテナ") { (qso: QSORecord) in
                        let text = [qso.myRig, qso.myAntenna].filter { !$0.isEmpty }.joined(separator: " / ")
                        Text(text.isEmpty ? "—" : text)
                            .appFont(.caption2)
                            .foregroundStyle(text.isEmpty ? .tertiary : .secondary)
                            .lineLimit(1)
                            .help(text)
                    }
                    .width(min: 90, ideal: 130)
                    .customizationID(LogbookColumn.rigAntenna.rawValue)
                    .defaultVisibility(LogbookColumn.rigAntenna.defaultVisible ? .visible : .hidden)

                    TableColumn("コンテスト") { (qso: QSORecord) in
                        let nos = [qso.stxString, qso.srxString].filter { !$0.isEmpty }.joined(separator: "/")
                        let text = [qso.contestId, nos].filter { !$0.isEmpty }.joined(separator: " ")
                        Text(text.isEmpty ? "—" : text)
                            .appFont(.caption2, design: .monospaced)
                            .foregroundStyle(text.isEmpty ? .tertiary : .primary)
                            .lineLimit(1)
                            .help(text)
                    }
                    .width(min: 76, ideal: 112)
                    .customizationID(LogbookColumn.contest.rawValue)
                    .defaultVisibility(LogbookColumn.contest.defaultVisible ? .visible : .hidden)

                    TableColumn("その他アワード") { (qso: QSORecord) in
                        Text(qso.otherAward.isEmpty ? "—" : qso.otherAward)
                            .appFont(.caption2)
                            .foregroundStyle(qso.otherAward.isEmpty ? .tertiary : .primary)
                            .lineLimit(1)
                            .help(qso.otherAward)
                    }
                    .width(min: 72, ideal: 108)
                    .customizationID(LogbookColumn.otherAward.rawValue)
                    .defaultVisibility(LogbookColumn.otherAward.defaultVisible ? .visible : .hidden)

                    TableColumn("汎用電子QSL") { (qso: QSORecord) in
                        QSLCompactControl(
                            status: qso.customEqslStatus,
                            rcvdStatus: qso.customEqslRcvdStatus,
                            compact: true,
                            onStatusChange: { store.setCustomEQSLStatus(id: qso.id, status: $0) },
                            onRcvdStatusChange: { store.setCustomEQSLRcvdStatus(id: qso.id, status: $0) }
                        )
                    }
                    .width(min: 58, ideal: 68)
                    .customizationID(LogbookColumn.customEqsl.rawValue)
                    .defaultVisibility(LogbookColumn.customEqsl.defaultVisible ? .visible : .hidden)
                }
            }
            .controlSize(.small)
            .onAppear {
                loadColumnCustomizationIfNeeded()
            }
            .onChange(of: columnCustomization) { _, _ in
                saveColumnCustomization()
            }
            .contextMenu(forSelectionType: UUID.self) { ids in
                if ids.count == 1, let id = ids.first, let qso = store.qsos.first(where: { $0.id == id }) {
                    Button("編集...") { store.editingQSO = qso }
                }
                Button("QSLカード印刷キューへ送る") {
                    store.printQueueIDs = ids
                    store.selectedSection = .qslStudio
                }
                Divider()
                Button("紙QSL「発行済」にする") {
                    store.markPaperQSLSentBatch(ids: ids)
                }
                Divider()
                Button("削除", role: .destructive) {
                    store.deleteQSOs(ids: ids)
                }
            } primaryAction: { ids in
                if let id = ids.first, let qso = store.qsos.first(where: { $0.id == id }) {
                    store.editingQSO = qso
                }
            }
        }
    }
}

private struct SummaryPill: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .appFont(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .appFont(.callout, weight: .bold, design: .monospaced)
                .foregroundStyle(color)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
    }
}

private struct QSOInspectorView: View {
    @Bindable var store: LogbookStore
    let qso: QSORecord

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(qso.callsign)
                            .appFont(.title2, weight: .bold, design: .monospaced)
                        Text(RadioHelpers.formatDateTime(qso.qsoDateTime, timezone: store.stationProfile.displayTimezone) + " \(store.stationProfile.displayTimezone.shortLabel)")
                            .appFont(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("編集") {
                        store.editingQSO = qso
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Divider()

                GroupBox("交信詳細") {
                    VStack(alignment: .leading, spacing: 6) {
                        if !qso.myCallsign.isEmpty { infoRow("自局コール", qso.myCallsign) }
                        infoRow("バンド / 周波数", qso.frequencyMHz != nil ? "\(qso.band) (\(qso.formattedFrequency) MHz)" : qso.band)
                        infoRow("モード", qso.displayMode)
                        infoRow("RST (送/受)", "\(qso.rstSent) / \(qso.rstRcvd)")
                        if !qso.formattedPower.isEmpty { infoRow("出力", qso.formattedPower) }
                        if !qso.operatorName.isEmpty { infoRow("名前", qso.operatorName) }
                        if !qso.qth.isEmpty { infoRow("QTH", qso.qth) }
                        if !qso.jccJcg.isEmpty { infoRow("JCC/JCG", qso.jccJcg) }
                        if !qso.gridSquare.isEmpty { infoRow("GL", qso.gridSquare) }
                        if !qso.theirRig.isEmpty { infoRow("相手リグ", qso.theirRig) }
                        if !qso.theirPotaRef.isEmpty { infoRow("相手POTA", qso.theirPotaRef) }
                        if !qso.sotaRef.isEmpty { infoRow("相手SOTA", qso.sotaRef) }
                        if !qso.contestId.isEmpty { infoRow("コンテスト", qso.contestId) }
                        if !qso.stxString.isEmpty || !qso.srxString.isEmpty {
                            infoRow("送/受No", "\(qso.stxString.isEmpty ? "-" : qso.stxString) / \(qso.srxString.isEmpty ? "-" : qso.srxString)")
                        }
                        if !qso.otherAward.isEmpty { infoRow("その他アワード", qso.otherAward) }
                        if !qso.dxcc.isEmpty { infoRow("DXCC", qso.dxcc) }
                        if !qso.continent.isEmpty { infoRow("大陸", qso.continent) }
                        if !qso.ituZone.isEmpty || !qso.cqZone.isEmpty {
                            infoRow("ITU / CQ", "\(qso.ituZone.isEmpty ? "-" : qso.ituZone) / \(qso.cqZone.isEmpty ? "-" : qso.cqZone)")
                        }
                        if !qso.iota.isEmpty { infoRow("IOTA", qso.iota) }
                        if !qso.state.isEmpty { infoRow("STATE", qso.state) }
                        if !qso.satName.isEmpty { infoRow("衛星", qso.satName) }
                        if !qso.myJccJcg.isEmpty { infoRow("自局JCC/JCG", qso.myJccJcg) }
                        if !qso.myPotaRef.isEmpty { infoRow("自局POTA", qso.myPotaRef) }
                        if !qso.mySotaRef.isEmpty { infoRow("自局SOTA", qso.mySotaRef) }
                        if !qso.myRig.isEmpty { infoRow("リグ", qso.myRig) }
                        if !qso.myAntenna.isEmpty { infoRow("アンテナ", qso.myAntenna) }
                        if !qso.qslMessage.isEmpty { infoRow("QSL付記", qso.qslMessage) }
                        if !qso.qslVia.isEmpty { infoRow("QSL Via", qso.qslVia) }
                        infoRow("取込元", qso.sourceApp)
                        if !qso.remarks.isEmpty {
                            Divider()
                            Text(qso.remarks)
                                .appFont(.caption)
                        }
                    }
                    .padding(4)
                }

                GroupBox("QSL 予/送 ・ 未/受管理") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("紙").appFont(.caption, weight: .bold).frame(width: 40, alignment: .leading)
                            QSLCompactControl(
                                status: qso.paperQslStatus,
                                rcvdStatus: qso.paperQslRcvdStatus,
                                onStatusChange: { store.setPaperQSLStatus(id: qso.id, status: $0) },
                                onRcvdStatusChange: { store.setPaperQSLRcvdStatus(id: qso.id, status: $0) }
                            )
                        }
                        Picker("送付方法", selection: Binding(
                            get: { qso.paperQslMethod },
                            set: { store.setPaperQSLMethod(id: qso.id, method: $0) }
                        )) {
                            ForEach(PaperQSLMethod.allCases) { m in
                                Text(m.displayName).tag(m)
                            }
                        }
                        .controlSize(.small)
                        if let sd = qso.paperQslSentDate {
                            Text("送付日: \(RadioHelpers.formatDateOnly(sd, timezone: store.stationProfile.displayTimezone))")
                                .appFont(.caption2).foregroundStyle(.secondary)
                        }
                        if let rd = qso.paperQslRcvdDate {
                            Text("受領日: \(RadioHelpers.formatDateOnly(rd, timezone: store.stationProfile.displayTimezone))")
                                .appFont(.caption2).foregroundStyle(.secondary)
                        }
                        Divider()
                        HStack {
                            Text("eQSL").appFont(.caption, weight: .bold).frame(width: 40, alignment: .leading)
                            QSLCompactControl(
                                status: qso.eqslStatus,
                                rcvdStatus: qso.eqslRcvdStatus,
                                onStatusChange: { store.setEQSLStatus(id: qso.id, status: $0) },
                                onRcvdStatusChange: { store.setEQSLRcvdStatus(id: qso.id, status: $0) }
                            )
                        }
                        HStack {
                            Text("LoTW").appFont(.caption, weight: .bold).frame(width: 40, alignment: .leading)
                            QSLCompactControl(
                                status: qso.lotwStatus,
                                rcvdStatus: qso.lotwRcvdStatus,
                                onStatusChange: { store.setLoTWStatus(id: qso.id, status: $0) },
                                onRcvdStatusChange: { store.setLoTWRcvdStatus(id: qso.id, status: $0) }
                            )
                        }
                        HStack {
                            Text("汎用").appFont(.caption, weight: .bold).frame(width: 40, alignment: .leading)
                            QSLCompactControl(
                                status: qso.customEqslStatus,
                                rcvdStatus: qso.customEqslRcvdStatus,
                                onStatusChange: { store.setCustomEQSLStatus(id: qso.id, status: $0) },
                                onRcvdStatusChange: { store.setCustomEQSLRcvdStatus(id: qso.id, status: $0) }
                            )
                        }
                        Button {
                            store.printQueueIDs = [qso.id]
                            store.selectedSection = .qslStudio
                        } label: {
                            Label("このQSOをカード印刷", systemImage: "printer")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .padding(4)
                }
            }
            .padding(12)
        }
        .background(.background)
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .appFont(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 82, alignment: .leading)
            Text(value)
                .appFont(.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
