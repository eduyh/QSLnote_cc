import SwiftUI
import AppKit
import UniformTypeIdentifiers
import QSLnoteCore
import QSLnoteShared

public struct ElectronicQSLView: View {
    @Bindable var store: LogbookStore
    @ViewState private var selectedTab: Int = 0
    @ViewState private var service: ElectronicQSLServiceType = .eqsl
    @ViewState private var showQueuedOnly: Bool = true
    @ViewState private var selectedMyCallFilter: String = "すべて"
    @ViewState private var selectedIssueIDs: Set<UUID> = []
    @ViewState private var confirmToleranceMinutes: Double = 30
    @ViewState private var loadedFilename: String = ""
    @ViewState private var confirmationAnalysis: ElectronicQSLConfirmationAnalysis?

    public init(store: LogbookStore) {
        self.store = store
    }

    private func effectiveMyCallsign(_ qso: QSORecord) -> String {
        let own = qso.myCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if !own.isEmpty { return own }
        return store.stationProfile.myCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    private func effectiveMyGridSquare(_ qso: QSORecord) -> String {
        let own = qso.myGridSquare.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if !own.isEmpty { return own }
        return store.stationProfile.myGridSquare.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    private var baseUnissuedList: [QSORecord] {
        if showQueuedOnly {
            return ElectronicQSLService.queuedQSOs(from: store.qsos, service: service)
        }
        return ElectronicQSLService.unissuedQSOs(from: store.qsos, service: service)
    }

    private var availableMyCallsigns: [String] {
        let calls = Set(baseUnissuedList.map { effectiveMyCallsign($0) }.filter { !$0.isEmpty })
        return ["すべて"] + calls.sorted()
    }

    private var unissuedList: [QSORecord] {
        guard selectedMyCallFilter != "すべて" else { return baseUnissuedList }
        return baseUnissuedList.filter { effectiveMyCallsign($0) == selectedMyCallFilter }
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Picker("モード", selection: $selectedTab) {
                    Text("電子QSL発行 (ADIF出力)").tag(0)
                    Text("電子QSL到着照合 (ADIF取込)").tag(1)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 420)

                Picker("サービス", selection: $service) {
                    ForEach(ElectronicQSLServiceType.allCases) { s in
                        Text(s.displayName).tag(s)
                    }
                }
                .frame(width: 220)
                .onChange(of: service) { _, _ in
                    selectedMyCallFilter = "すべて"
                    selectedIssueIDs = Set(unissuedList.map(\.id))
                    confirmationAnalysis = nil
                    loadedFilename = ""
                }

                Spacer()
            }
            .padding()
            .background(.bar)

            Divider()

            if selectedTab == 0 {
                issuanceView
            } else {
                confirmationView
            }
        }
        .navigationTitle("電子QSL管理")
        .onAppear {
            showQueuedOnly = !ElectronicQSLService.queuedQSOs(from: store.qsos, service: service).isEmpty
            selectedIssueIDs = Set(unissuedList.map(\.id))
        }
    }

    private var issuanceView: some View {
        let selectedTargets = unissuedList.filter { selectedIssueIDs.contains($0.id) }
        let missingMyCallCount = selectedTargets.filter { effectiveMyCallsign($0).isEmpty }.count
        let missingMyGLCount = selectedTargets.filter { effectiveMyGridSquare($0).isEmpty }.count
        let distinctSelectedMyCalls = Set(selectedTargets.map { effectiveMyCallsign($0) }.filter { !$0.isEmpty }).sorted()
        let showMixedCallWarning = (service == .eqsl && distinctSelectedMyCalls.count > 1)
        let hasWarning = missingMyCallCount > 0 || missingMyGLCount > 0 || showMixedCallWarning

        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("\(service.displayName) 対象交信: \(unissuedList.count)件")
                    .appFont(.headline)
                Toggle("送信予定 (予) のみ表示", isOn: $showQueuedOnly)
                    .toggleStyle(.checkbox)
                    .appFont(.caption)
                    .onChange(of: showQueuedOnly) { _, _ in
                        if !availableMyCallsigns.contains(selectedMyCallFilter) {
                            selectedMyCallFilter = "すべて"
                        }
                        selectedIssueIDs = Set(unissuedList.map(\.id))
                    }
                if availableMyCallsigns.count > 2 {
                    Picker("自局コール", selection: $selectedMyCallFilter) {
                        ForEach(availableMyCallsigns, id: \.self) { call in
                            Text(call).tag(call)
                        }
                    }
                    .frame(width: 190)
                    .controlSize(.small)
                    .onChange(of: selectedMyCallFilter) { _, _ in
                        selectedIssueIDs = Set(unissuedList.map(\.id))
                    }
                }
                Spacer()
                Button("すべて選択") {
                    selectedIssueIDs = Set(unissuedList.map(\.id))
                }
                .controlSize(.small)
                Button("選択解除") {
                    selectedIssueIDs.removeAll()
                }
                .controlSize(.small)
                Button {
                    issueSelectedQSOs()
                } label: {
                    Label("ADIF出力して「発行済」にする (\(selectedIssueIDs.count)件)", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedIssueIDs.isEmpty)
            }
            .padding()

            if hasWarning {
                VStack(alignment: .leading, spacing: 3) {
                    if missingMyCallCount > 0 || missingMyGLCount > 0 {
                        let parts = [
                            missingMyCallCount > 0 ? "自局コール未設定: \(missingMyCallCount)件" : nil,
                            missingMyGLCount > 0 ? "自局GL未設定: \(missingMyGLCount)件" : nil
                        ].compactMap { $0 }.joined(separator: " / ")
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                            Text("選択中のQSOに未設定項目があります（\(parts)）。各行の編集ボタンまたは「自局設定」で入力してください。")
                                .appFont(.caption)
                        }
                    }
                    if showMixedCallWarning {
                        HStack(spacing: 6) {
                            Image(systemName: "info.circle.fill").foregroundStyle(.orange)
                            Text("自局コールが複数混在しています (\(distinctSelectedMyCalls.joined(separator: ", "))) — eQSLではコールサイン/QTH Nickname別に出力してください。")
                                .appFont(.caption)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(Color.orange.opacity(0.14))
            }

            Divider()

            if unissuedList.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .appFont(size: 40)
                        .foregroundStyle(.green)
                    Text("\(service.displayName) の未発行QSOはありません")
                        .appFont(.headline)
                    Text("すべての交信ログが発行済みです。")
                        .appFont(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Table(unissuedList) {
                    TableColumn("選択") { (qso: QSORecord) in
                        Toggle("", isOn: Binding(
                            get: { selectedIssueIDs.contains(qso.id) },
                            set: { on in
                                if on { selectedIssueIDs.insert(qso.id) } else { selectedIssueIDs.remove(qso.id) }
                            }
                        ))
                        .labelsHidden()
                        .toggleStyle(.checkbox)
                    }
                    .width(40)

                    TableColumn("日時 (\(store.stationProfile.displayTimezone.shortLabel))") { (qso: QSORecord) in
                        Text(RadioHelpers.formatDateTime(qso.qsoDateTime, timezone: store.stationProfile.displayTimezone))
                            .appFont(.caption, design: .monospaced)
                            .lineLimit(1)
                    }
                    .width(min: 112, ideal: 124)

                    TableColumn("相手コール") { (qso: QSORecord) in
                        Text(qso.callsign)
                            .appFont(.callout, weight: .bold, design: .monospaced)
                            .lineLimit(1)
                    }
                    .width(min: 86, ideal: 102)

                    TableColumn("自局コール") { (qso: QSORecord) in
                        let hasOwn = !qso.myCallsign.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        let effective = effectiveMyCallsign(qso)
                        if effective.isEmpty {
                            Text("未設定")
                                .appFont(.caption2, weight: .bold)
                                .foregroundStyle(.orange)
                        } else {
                            Text(effective)
                                .appFont(.caption, weight: .bold, design: .monospaced)
                                .foregroundStyle(hasOwn ? .primary : .secondary)
                                .lineLimit(1)
                                .help(hasOwn ? "QSO個別の自局コール (STATION_CALLSIGN)" : "自局設定から引き継ぎ (STATION_CALLSIGN)")
                        }
                    }
                    .width(min: 86, ideal: 104)

                    TableColumn("自局GL") { (qso: QSORecord) in
                        let hasOwn = !qso.myGridSquare.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        let effective = effectiveMyGridSquare(qso)
                        if effective.isEmpty {
                            Text("未設定")
                                .appFont(.caption2, weight: .bold)
                                .foregroundStyle(.orange)
                        } else {
                            Text(effective)
                                .appFont(.caption, design: .monospaced)
                                .foregroundStyle(hasOwn ? .primary : .secondary)
                                .lineLimit(1)
                                .help(hasOwn ? "QSO個別の自局GL (MY_GRIDSQUARE)" : "自局設定から引き継ぎ (MY_GRIDSQUARE)")
                        }
                    }
                    .width(min: 62, ideal: 72)

                    TableColumn("バンド / モード") { (qso: QSORecord) in
                        Text("\(qso.band) \(qso.displayMode)")
                            .appFont(.caption)
                            .lineLimit(1)
                    }
                    .width(min: 82, ideal: 94)

                    TableColumn("RST") { (qso: QSORecord) in
                        Text("\(qso.rstSent)/\(qso.rstRcvd)")
                            .appFont(.caption, design: .monospaced)
                            .lineLimit(1)
                    }
                    .width(min: 58, ideal: 68)

                    TableColumn("相手GL") { (qso: QSORecord) in
                        let gl = qso.gridSquare.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                        Text(gl.isEmpty ? "—" : gl)
                            .appFont(.caption, design: .monospaced)
                            .foregroundStyle(gl.isEmpty ? .tertiary : .primary)
                            .lineLimit(1)
                    }
                    .width(min: 60, ideal: 70)

                    TableColumn("QTH / 備考") { (qso: QSORecord) in
                        Text([qso.qth, qso.remarks].filter { !$0.isEmpty }.joined(separator: " • "))
                            .appFont(.caption)
                            .lineLimit(1)
                    }
                    .width(min: 100, ideal: 150)

                    TableColumn("編集") { (qso: QSORecord) in
                        Button {
                            store.editingQSO = qso
                        } label: {
                            Image(systemName: "pencil")
                        }
                        .buttonStyle(.borderless)
                        .help("この交信を編集")
                    }
                    .width(42)
                }
            }
        }
    }

    private var confirmationView: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Button {
                    chooseConfirmationADIF()
                } label: {
                    Label("受領ADIFを選択 (eQSL/LoTW Inbox等)", systemImage: "doc.badge.plus")
                }
                .buttonStyle(.bordered)

                Picker("時刻許容幅", selection: $confirmToleranceMinutes) {
                    Text("±5分").tag(5.0)
                    Text("±15分").tag(15.0)
                    Text("±30分").tag(30.0)
                    Text("±60分").tag(60.0)
                }
                .frame(width: 155)

                if !loadedFilename.isEmpty {
                    Text("読込済: \(loadedFilename)")
                        .appFont(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if let analysis = confirmationAnalysis, !analysis.newlyConfirmed.isEmpty {
                    Button {
                        let updated = ElectronicQSLService.applyConfirmations(
                            matches: analysis.newlyConfirmed,
                            service: service
                        )
                        store.upsertQSOs(updated, status: "\(service.displayName) \(updated.count)件を「到着済」に更新しました。")
                        confirmationAnalysis = nil
                        loadedFilename = ""
                    } label: {
                        Label("新規到着 \(analysis.newlyConfirmed.count)件を一括反映", systemImage: "checkmark.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)
                }
            }

            if let analysis = confirmationAnalysis {
                HStack(spacing: 12) {
                    StatCard(title: "新規到着 (更新対象)", value: "\(analysis.newlyConfirmed.count) 件", color: .green)
                    StatCard(title: "既到着 (変更なし)", value: "\(analysis.alreadyConfirmed.count) 件", color: .secondary)
                    StatCard(title: "自ログ未一致", value: "\(analysis.unmatchedIncoming.count) 件", color: .orange)
                }

                HSplitView {
                    GroupBox("新規に「到着済」へ更新される交信 (\(analysis.newlyConfirmed.count))") {
                        List(analysis.newlyConfirmed) { match in
                            HStack {
                                Text(match.existing.callsign)
                                    .appFont(.callout, weight: .bold, design: .monospaced)
                                Text("\(match.existing.band) \(match.existing.displayMode)")
                                    .appFont(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(RadioHelpers.formatDateTime(match.existing.qsoDateTime, timezone: store.stationProfile.displayTimezone))
                                    .appFont(.caption, design: .monospaced)
                            }
                        }
                    }

                    GroupBox("未一致の受領レコード (\(analysis.unmatchedIncoming.count))") {
                        List(analysis.unmatchedIncoming) { inc in
                            HStack {
                                Text(inc.callsign)
                                    .appFont(.callout, design: .monospaced)
                                Text("\(inc.band) \(inc.displayMode)")
                                    .appFont(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(RadioHelpers.formatDateTime(inc.qsoDateTime, timezone: store.stationProfile.displayTimezone))
                                    .appFont(.caption, design: .monospaced)
                            }
                        }
                    }
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "envelope.badge.shield.half.filled")
                        .appFont(size: 40)
                        .foregroundStyle(.tertiary)
                    Text("eQSL / LoTW 等からダウンロードした確認済みADIFを読み込むと、自動で照合します")
                        .appFont(.callout)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding()
    }

    private func issueSelectedQSOs() {
        let targets = unissuedList.filter { selectedIssueIDs.contains($0.id) }
        guard !targets.isEmpty else { return }

        let bundle = ElectronicQSLService.prepareIssuanceExport(
            qsos: targets,
            service: service,
            station: store.stationProfile
        )

        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(service.rawValue)_export_\(RadioHelpers.formatADIFDateUTC(Date())).adi"
        panel.allowedContentTypes = [.init(filenameExtension: "adi") ?? .plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            try bundle.adifContent.write(to: url, atomically: true, encoding: .utf8)
            store.upsertQSOs(bundle.updatedQSOs, status: "\(service.displayName) 用ADIFを出力し、\(targets.count)件を「発行済」にしました。")
            selectedIssueIDs = Set(unissuedList.map(\.id))
        } catch {
            store.errorMessage = "ADIFの書き出しに失敗しました: \(error.localizedDescription)"
        }
    }

    private func chooseConfirmationADIF() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [
            UTType(filenameExtension: "adi") ?? .plainText,
            UTType(filenameExtension: "adif") ?? .plainText,
            .plainText
        ]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let parsed = try ADIFParser.parse(url: url)
            loadedFilename = url.lastPathComponent
            confirmationAnalysis = ElectronicQSLService.analyzeIncomingConfirmation(
                existing: store.qsos,
                incomingRecords: parsed.records,
                service: service,
                timeToleranceMinutes: confirmToleranceMinutes
            )
        } catch {
            store.errorMessage = "受領ADIFを読み込めませんでした: \(error.localizedDescription)"
        }
    }
}

private struct StatCard: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .appFont(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .appFont(.title3, weight: .bold)
                .foregroundStyle(color)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
    }
}
