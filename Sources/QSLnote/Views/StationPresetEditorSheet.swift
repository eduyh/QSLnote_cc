import SwiftUI
import QSLnoteCore
import QSLnoteShared

public struct StationPresetEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: LogbookStore

    @ViewState private var editingID: UUID?
    @ViewState private var name: String = ""
    @ViewState private var myCallsign: String = ""
    @ViewState private var myGridSquare: String = ""
    @ViewState private var myQth: String = ""
    @ViewState private var myJccJcg: String = ""
    @ViewState private var rig: String = ""
    @ViewState private var antenna: String = ""
    @ViewState private var powerText: String = ""
    @ViewState private var potaRef: String = ""
    @ViewState private var sotaRef: String = ""
    @ViewState private var defaultBand: String = "70cm"
    @ViewState private var defaultMode: String = "FM"
    @ViewState private var qslMessage: String = ""

    public init(store: LogbookStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("運用プリセット管理（固定局・移動運用）")
                        .appFont(.title3, weight: .bold)
                    Text("自宅・ハンディ移動・POTA運用などの設備一式を保存し、ログ入力画面から1クリックで切り替えられます。")
                        .appFont(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("現在の自局設定から読込") {
                    loadFromCurrentStationProfile()
                }
                .controlSize(.small)
            }
            .padding()

            Divider()

            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    field("プリセット名 *", width: 170) {
                        TextField("例: 430FM 移動ハンディ", text: $name)
                            .textFieldStyle(.roundedBorder)
                    }
                    field("自局コール", width: 120) {
                        TextField("JA1*YZ/1", text: uppercasedBinding($myCallsign))
                            .textFieldStyle(.roundedBorder)
                            .appFont(.body, weight: .bold, design: .monospaced)
                    }
                    field("自局GL", width: 95) {
                        TextField("PM95tq", text: uppercasedBinding($myGridSquare))
                            .textFieldStyle(.roundedBorder)
                            .appFont(.body, design: .monospaced)
                    }
                    field("運用場所 / QTH") {
                        TextField("東京都渋谷区", text: $myQth)
                            .textFieldStyle(.roundedBorder)
                    }
                    field("自局JCC/JCG", width: 120) {
                        TextField("100113", text: $myJccJcg)
                            .textFieldStyle(.roundedBorder)
                    }
                }

                HStack(spacing: 8) {
                    field("リグ") {
                        TextField("ID-52 / IC-705", text: $rig)
                            .textFieldStyle(.roundedBorder)
                    }
                    field("アンテナ") {
                        TextField("RH770 / GP", text: $antenna)
                            .textFieldStyle(.roundedBorder)
                    }
                    field("出力(W)", width: 70) {
                        TextField("5", text: $powerText)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.body, design: .monospaced)
                    }
                    field("バンド", width: 112) {
                        Picker("バンド", selection: $defaultBand) {
                            ForEach(RadioHelpers.bands, id: \.name) { def in
                                Text(def.menuLabel).tag(def.name)
                            }
                        }
                        .labelsHidden()
                    }
                    field("モード", width: 88) {
                        Picker("モード", selection: $defaultMode) {
                            ForEach(RadioHelpers.commonModes, id: \.self) { m in
                                Text(m).tag(m)
                            }
                        }
                        .labelsHidden()
                    }
                }

                HStack(spacing: 8) {
                    field("POTA", width: 110) {
                        TextField("JP-0001", text: uppercasedBinding($potaRef))
                            .textFieldStyle(.roundedBorder)
                            .appFont(.body, design: .monospaced)
                    }
                    field("SOTA", width: 110) {
                        TextField("JA/TK-001", text: uppercasedBinding($sotaRef))
                            .textFieldStyle(.roundedBorder)
                            .appFont(.body, design: .monospaced)
                    }
                    field("QSL付記メッセージ") {
                        TextField("TNX FB QSO! 73", text: $qslMessage)
                            .textFieldStyle(.roundedBorder)
                    }
                }

                HStack {
                    Spacer()
                    Button(editingID == nil ? "クリア" : "編集キャンセル") { clearForm() }
                        .controlSize(.small)
                    Button(editingID == nil ? "プリセットを追加" : "変更を保存") { savePreset() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding()
            .background(.bar)

            Divider()

            if store.stationPresets.isEmpty {
                VStack(spacing: 8) {
                    Text("まだ運用プリセットが登録されていません。")
                        .appFont(.callout)
                        .foregroundStyle(.secondary)
                    Text("上のフォームで「自宅固定」「430FM 移動」「POTA移動」などを登録すると、ログ入力画面からワンクリックで切替できます。")
                        .appFont(.caption)
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(store.stationPresets) { preset in
                        let idx = store.stationPresets.firstIndex(where: { $0.id == preset.id }) ?? 0
                        HStack(spacing: 10) {
                            Image(systemName: "line.3.horizontal")
                                .appFont(.caption)
                                .foregroundStyle(.tertiary)
                                .help("ドラッグして並び替え")

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(preset.name)
                                        .appFont(.callout, weight: .bold)
                                    if !preset.myCallsign.isEmpty {
                                        Text(preset.myCallsign)
                                            .appFont(.caption, weight: .bold, design: .monospaced)
                                            .foregroundStyle(.blue)
                                    }
                                    Text("\(preset.defaultBand) \(preset.defaultMode)")
                                        .appFont(.caption2, design: .monospaced)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 3))
                                }
                                let details = [
                                    preset.myQth,
                                    preset.myJccJcg,
                                    preset.rig,
                                    preset.antenna,
                                    preset.powerWatts.map { $0.rounded() == $0 ? "\(Int($0))W" : String(format: "%.1fW", $0) } ?? ""
                                ].filter { !$0.isEmpty }.joined(separator: " / ")
                                Text(details.isEmpty ? "（詳細未入力）" : details)
                                    .appFont(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            HStack(spacing: 2) {
                                Button {
                                    store.moveStationPreset(id: preset.id, direction: -1)
                                } label: {
                                    Image(systemName: "chevron.up")
                                }
                                .controlSize(.small)
                                .buttonStyle(.borderless)
                                .disabled(idx == 0)
                                .help("上へ移動")

                                Button {
                                    store.moveStationPreset(id: preset.id, direction: 1)
                                } label: {
                                    Image(systemName: "chevron.down")
                                }
                                .controlSize(.small)
                                .buttonStyle(.borderless)
                                .disabled(idx >= store.stationPresets.count - 1)
                                .help("下へ移動")
                            }
                            Button("編集") { loadForEdit(preset) }
                                .controlSize(.small)
                            Button("削除", role: .destructive) {
                                store.deleteStationPreset(id: preset.id)
                                if editingID == preset.id { clearForm() }
                            }
                            .controlSize(.small)
                        }
                        .padding(.vertical, 2)
                    }
                    .onMove { source, destination in
                        store.moveStationPresets(fromOffsets: source, toOffset: destination)
                    }
                }
                .listStyle(.inset)
            }

            Divider()

            HStack {
                Text("登録数: \(store.stationPresets.count) 件（ドラッグまたは ↑↓ ボタンで並び替え可）")
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("閉じる") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding()
        }
        .frame(width: 720, height: 580)
    }

    private func field<Content: View>(_ label: String, width: CGFloat? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).appFont(.caption2).foregroundStyle(.secondary).lineLimit(1)
            content()
        }
        .frame(width: width)
        .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
    }

    private func uppercasedBinding(_ source: Binding<String>) -> Binding<String> {
        Binding(
            get: { source.wrappedValue },
            set: { source.wrappedValue = $0.uppercased() }
        )
    }

    private func loadFromCurrentStationProfile() {
        let p = store.stationProfile
        editingID = nil
        if name.isEmpty { name = "自宅固定" }
        myCallsign = p.myCallsign
        myGridSquare = p.myGridSquare
        myQth = p.myQth
        myJccJcg = p.myJccJcg
        rig = p.defaultRig
        antenna = p.defaultAntenna
        powerText = p.defaultPowerWatts.map { $0.rounded() == $0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? ""
        potaRef = p.defaultPotaRef
        sotaRef = p.defaultSotaRef
        defaultBand = p.defaultBand.isEmpty ? "70cm" : p.defaultBand
        defaultMode = p.defaultMode.isEmpty ? "FM" : p.defaultMode
        qslMessage = p.defaultQslMessage
    }

    private func loadForEdit(_ preset: StationPreset) {
        editingID = preset.id
        name = preset.name
        myCallsign = preset.myCallsign
        myGridSquare = preset.myGridSquare
        myQth = preset.myQth
        myJccJcg = preset.myJccJcg
        rig = preset.rig
        antenna = preset.antenna
        powerText = preset.powerWatts.map { $0.rounded() == $0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? ""
        potaRef = preset.potaRef
        sotaRef = preset.sotaRef
        defaultBand = preset.defaultBand.isEmpty ? "70cm" : preset.defaultBand
        defaultMode = preset.defaultMode.isEmpty ? "FM" : preset.defaultMode
        qslMessage = preset.qslMessage
    }

    private func clearForm() {
        editingID = nil
        name = ""
        myCallsign = ""
        myGridSquare = ""
        myQth = ""
        myJccJcg = ""
        rig = ""
        antenna = ""
        powerText = ""
        potaRef = ""
        sotaRef = ""
        defaultBand = "70cm"
        defaultMode = "FM"
        qslMessage = ""
    }

    private func savePreset() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }
        let preset = StationPreset(
            id: editingID ?? UUID(),
            name: trimmedName,
            myCallsign: myCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
            myGridSquare: myGridSquare.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
            myQth: myQth.trimmingCharacters(in: .whitespacesAndNewlines),
            myJccJcg: RadioHelpers.normalizeJCCJCG(myJccJcg),
            rig: rig.trimmingCharacters(in: .whitespacesAndNewlines),
            antenna: antenna.trimmingCharacters(in: .whitespacesAndNewlines),
            powerWatts: Double(powerText.trimmingCharacters(in: .whitespaces)),
            potaRef: potaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
            sotaRef: sotaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
            defaultBand: defaultBand,
            defaultMode: defaultMode,
            qslMessage: qslMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        store.upsertStationPreset(preset)
        clearForm()
    }
}
