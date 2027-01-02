import SwiftUI
import QSLnoteCore
import QSLnoteShared

struct IOSLogbookView: View {
    @Bindable var store: IOSLogbookStore
    @State private var editingQSO: QSORecord?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(IOSQSOFilterPreset.allCases) { preset in
                            Button(preset.rawValue) {
                                store.filterPreset = preset
                            }
                            .buttonStyle(.bordered)
                            .tint(store.filterPreset == preset ? .accentColor : .secondary)
                            .controlSize(.small)
                        }

                        Menu(store.selectedBandFilter) {
                            ForEach(store.availableBands, id: \.self) { b in
                                Button(b) { store.selectedBandFilter = b }
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Menu(store.selectedModeFilter) {
                            ForEach(store.availableModes, id: \.self) { m in
                                Button(m) { store.selectedModeFilter = m }
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }

                Divider()

                if store.filteredQSOs.isEmpty {
                    ContentUnavailableView(
                        store.qsos.isEmpty ? "交信ログがありません" : "該当する交信がありません",
                        systemImage: "tray",
                        description: Text(store.qsos.isEmpty ? "「ログ入力」から交信を記録するか、サンプルデータを読み込めます。" : "検索条件を変更してください。")
                    )
                    if store.qsos.isEmpty {
                        Button("サンプルデータを読み込む") {
                            store.loadSampleData()
                        }
                        .buttonStyle(.bordered)
                        .padding(.bottom, 24)
                    }
                } else {
                    List {
                        ForEach(store.filteredQSOs) { qso in
                            Button {
                                editingQSO = qso
                            } label: {
                                qsoRow(qso)
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    store.deleteQSO(id: qso.id)
                                } label: {
                                    Label("削除", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                    .scrollDismissesKeyboard(.interactively)
                }
            }
            .navigationTitle("ログ一覧 (\(store.filteredQSOs.count))")
            .searchable(text: $store.searchText, prompt: "コールサイン・QTH・備考で検索")
            .sheet(item: $editingQSO) { qso in
                IOSQSOEditorSheet(
                    qso: qso,
                    timezone: store.stationProfile.displayTimezone
                ) { saved in
                    store.upsertQSO(saved)
                    store.showStatus("\(saved.callsign) を更新しました。")
                }
                .appTextScaling(store.uiTextSize)
            }
        }
    }

    private func qsoRow(_ qso: QSORecord) -> some View {
        let info = store.historyInfo(for: qso.id)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(qso.callsign)
                    .appFont(.headline, weight: .bold, design: .monospaced)
                    .foregroundStyle(.primary)

                if info.ordinal > 1 {
                    Text("\(info.ordinal)回目")
                        .appFont(.caption2, weight: .bold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Color.blue.opacity(0.15), in: Capsule())
                        .foregroundStyle(.blue)
                }

                Spacer()

                Text(RadioHelpers.formatCompactDateTime(qso.qsoDateTime, timezone: store.stationProfile.displayTimezone))
                    .appFont(.caption, design: .monospaced)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Text(qso.frequencyMHz != nil ? "\(qso.band) \(qso.formattedFrequency)" : qso.band)
                    .appFont(.caption, design: .monospaced)
                Text(qso.displayMode)
                    .appFont(.caption, weight: .bold)
                Text("\(qso.rstSent)/\(qso.rstRcvd)")
                    .appFont(.caption, design: .monospaced)
                    .foregroundStyle(.secondary)
                Spacer()
                badge("紙", status: qso.paperQslStatus)
                badge("eQ", status: qso.eqslStatus)
                badge("Lo", status: qso.lotwStatus)
            }

            let meta = [qso.operatorName, qso.qth, qso.jccJcg, qso.myPotaRef, qso.theirPotaRef, qso.mySotaRef, qso.sotaRef]
                .filter { !$0.isEmpty }
                .joined(separator: " ・ ")
            if !meta.isEmpty {
                Text(meta)
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 3)
    }

    private func badge(_ label: String, status: QSLSendStatus) -> some View {
        let color: Color = status == .sent ? .green : (status == .queued ? .orange : .secondary.opacity(0.4))
        return Text("\(label):\(status.shortLabel)")
            .appFont(.caption2, weight: .bold)
            .foregroundStyle(color)
    }
}
