import SwiftUI
import QSLnoteCore

public struct LogbookView: View {
    @Bindable var store: LogbookStore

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
                    QSOInspectorView(store: store, qso: qso)
                        .frame(minWidth: 250, idealWidth: 280, maxWidth: 330)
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
        }
    }

    @ViewBuilder
    private var logTable: some View {
        if store.filteredQSOs.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 40))
                    .foregroundStyle(.tertiary)
                Text(store.qsos.isEmpty ? "まだ交信ログがありません" : "条件に一致するQSOが見つかりません")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                if store.qsos.isEmpty {
                    HStack(spacing: 12) {
                        Button("新規QSOを登録") {
                            store.isPresentingNewQSO = true
                        }
                        .buttonStyle(.borderedProminent)
                        Button("iPhoneログ/ADIFを読み込む") {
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
            Table(store.filteredQSOs, selection: $store.selectedQSOIDs) {
                Group {
                    TableColumn("日時 (\(store.stationProfile.displayTimezone.shortLabel))") { (qso: QSORecord) in
                        Text(RadioHelpers.formatCompactDateTime(qso.qsoDateTime, timezone: store.stationProfile.displayTimezone))
                            .font(.system(.caption2, design: .monospaced))
                            .lineLimit(1)
                    }
                    .width(min: 90, ideal: 98)

                    TableColumn("コール") { (qso: QSORecord) in
                        Text(qso.callsign)
                            .font(.system(.caption, design: .monospaced).bold())
                            .lineLimit(1)
                    }
                    .width(min: 74, ideal: 86)

                    TableColumn("回数") { (qso: QSORecord) in
                        let info = store.historyInfo(for: qso.id)
                        Text("\(info.ordinal)回")
                            .font(.system(size: 10, weight: info.ordinal > 1 ? .bold : .regular))
                            .padding(.horizontal, info.ordinal > 1 ? 4 : 0)
                            .padding(.vertical, 1)
                            .background(info.ordinal > 1 ? Color.blue.opacity(0.16) : Color.clear, in: RoundedRectangle(cornerRadius: 3))
                            .foregroundStyle(info.ordinal > 1 ? Color.blue : Color.secondary)
                    }
                    .width(min: 36, ideal: 40)

                    TableColumn("過去バンド") { (qso: QSORecord) in
                        let info = store.historyInfo(for: qso.id)
                        Text(info.pastBands.isEmpty ? "—" : info.pastBands.joined(separator: ","))
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(info.pastBands.isEmpty ? .tertiary : .secondary)
                            .lineLimit(1)
                            .help(info.pastBands.isEmpty ? "初回交信" : "過去の交信バンド: \(info.pastBands.joined(separator: ", "))")
                    }
                    .width(min: 60, ideal: 78)

                    TableColumn("バンド/周波数") { (qso: QSORecord) in
                        Text(qso.frequencyMHz != nil ? "\(qso.band) \(qso.formattedFrequency)" : qso.band)
                            .font(.system(.caption2, design: .monospaced))
                            .lineLimit(1)
                    }
                    .width(min: 78, ideal: 90)

                    TableColumn("モード") { (qso: QSORecord) in
                        Text(qso.displayMode)
                            .font(.caption2.bold())
                            .lineLimit(1)
                    }
                    .width(min: 42, ideal: 50)
                }

                Group {
                    TableColumn("RST") { (qso: QSORecord) in
                        Text("\(qso.rstSent)/\(qso.rstRcvd)")
                            .font(.system(.caption2, design: .monospaced))
                            .lineLimit(1)
                    }
                    .width(min: 48, ideal: 54)

                    TableColumn("名前") { (qso: QSORecord) in
                        Text(qso.operatorName.isEmpty ? "—" : qso.operatorName)
                            .font(.caption2)
                            .foregroundStyle(qso.operatorName.isEmpty ? .tertiary : .primary)
                            .lineLimit(1)
                    }
                    .width(min: 54, ideal: 70)

                    TableColumn("QTH / JCC") { (qso: QSORecord) in
                        let text = [qso.qth, qso.jccJcg].filter { !$0.isEmpty }.joined(separator: " ")
                        Text(text.isEmpty ? "—" : text)
                            .font(.caption2)
                            .foregroundStyle(text.isEmpty ? .tertiary : .primary)
                            .lineLimit(1)
                    }
                    .width(min: 92, ideal: 126)

                    TableColumn("紙") { (qso: QSORecord) in
                        QSLCompactControl(
                            status: qso.paperQslStatus,
                            rcvdStatus: qso.paperQslRcvdStatus,
                            compact: true,
                            onStatusChange: { store.setPaperQSLStatus(id: qso.id, status: $0) },
                            onRcvdStatusChange: { store.setPaperQSLRcvdStatus(id: qso.id, status: $0) }
                        )
                    }
                    .width(min: 54, ideal: 58)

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

                    TableColumn("メモ / POTA") { (qso: QSORecord) in
                        let text = [qso.theirPotaRef, qso.otherAward, qso.remarks].filter { !$0.isEmpty }.joined(separator: " / ")
                        Text(text.isEmpty ? "—" : text)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .width(min: 72, ideal: 112)
                }
            }
            .controlSize(.small)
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
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.callout, design: .monospaced).bold())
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
                            .font(.system(.title2, design: .monospaced).bold())
                        Text(RadioHelpers.formatDateTime(qso.qsoDateTime, timezone: store.stationProfile.displayTimezone) + " \(store.stationProfile.displayTimezone.shortLabel)")
                            .font(.caption)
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
                                .font(.caption)
                        }
                    }
                    .padding(4)
                }

                GroupBox("QSL 予/送 ・ 未/受管理") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("紙").font(.caption.bold()).frame(width: 40, alignment: .leading)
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
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        if let rd = qso.paperQslRcvdDate {
                            Text("受領日: \(RadioHelpers.formatDateOnly(rd, timezone: store.stationProfile.displayTimezone))")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        Divider()
                        HStack {
                            Text("eQSL").font(.caption.bold()).frame(width: 40, alignment: .leading)
                            QSLCompactControl(
                                status: qso.eqslStatus,
                                rcvdStatus: qso.eqslRcvdStatus,
                                onStatusChange: { store.setEQSLStatus(id: qso.id, status: $0) },
                                onRcvdStatusChange: { store.setEQSLRcvdStatus(id: qso.id, status: $0) }
                            )
                        }
                        HStack {
                            Text("LoTW").font(.caption.bold()).frame(width: 40, alignment: .leading)
                            QSLCompactControl(
                                status: qso.lotwStatus,
                                rcvdStatus: qso.lotwRcvdStatus,
                                onStatusChange: { store.setLoTWStatus(id: qso.id, status: $0) },
                                onRcvdStatusChange: { store.setLoTWRcvdStatus(id: qso.id, status: $0) }
                            )
                        }
                        HStack {
                            Text("汎用").font(.caption.bold()).frame(width: 40, alignment: .leading)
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
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 82, alignment: .leading)
            Text(value)
                .font(.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
