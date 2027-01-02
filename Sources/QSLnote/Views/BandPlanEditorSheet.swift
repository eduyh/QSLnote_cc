import SwiftUI
import AppKit
import UniformTypeIdentifiers
import QSLnoteCore
import QSLnoteShared

public struct BandPlanEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: LogbookStore

    @ViewState private var workingBands: [RadioHelpers.BandDefinition] = []
    @ViewState private var selectedIndex: Int?

    // Editable fields
    @ViewState private var bandName: String = ""
    @ViewState private var freqLabel: String = ""
    @ViewState private var lowerMHzText: String = ""
    @ViewState private var upperMHzText: String = ""
    @ViewState private var defaultMHzText: String = ""
    @ViewState private var japanEdgeLabel: String = ""
    @ViewState private var licenseNote: String = ""
    @ViewState private var detailNote: String = ""

    public init(store: LogbookStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("バンドプラン編集（日本国内・カスタム）")
                        .appFont(.title3, weight: .bold)
                    Text("法改正や最新のアマチュア無線バンドプラン（総務省告示・JARL公開情報）に合わせて自由に更新できます。内蔵値は参考値です。")
                        .appFont(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !store.customBands.isEmpty {
                    Text("カスタム適用中")
                        .appFont(.caption2, weight: .bold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.16), in: Capsule())
                        .foregroundStyle(.blue)
                }
            }
            .padding()

            Divider()

            HSplitView {
                // Band list
                List {
                    ForEach(Array(workingBands.enumerated()), id: \.offset) { idx, def in
                        Button {
                            selectRow(idx)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(def.menuLabel)
                                        .appFont(.callout, weight: .bold, design: .monospaced)
                                    Text(def.japanEdgeLabel)
                                        .appFont(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                if let note = def.japanLicenseNote, !note.isEmpty {
                                    Text(note)
                                        .appFont(size: 9, weight: .bold)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 1)
                                        .background(Color.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 3))
                                        .foregroundStyle(.orange)
                                }
                            }
                            .padding(.vertical, 2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(selectedIndex == idx ? Color.accentColor.opacity(0.16) : Color.clear)
                    }
                }
                .listStyle(.inset)
                .frame(minWidth: 250, idealWidth: 280, maxWidth: 320)

                // Editor pane
                VStack(alignment: .leading, spacing: 12) {
                    if let idx = selectedIndex, idx < workingBands.count {
                        Text("編集中: \(workingBands[idx].name)")
                            .appFont(.headline)

                        HStack(spacing: 10) {
                            field("バンド名", width: 100) {
                                TextField("70cm", text: $bandName)
                                    .textFieldStyle(.roundedBorder)
                                    .appFont(.body, design: .monospaced)
                            }
                            field("メニュー表示", width: 120) {
                                TextField("430MHz", text: $freqLabel)
                                    .textFieldStyle(.roundedBorder)
                            }
                        }

                        HStack(spacing: 10) {
                            field("下限 (MHz)") {
                                TextField("430.0", text: $lowerMHzText)
                                    .textFieldStyle(.roundedBorder)
                                    .appFont(.body, design: .monospaced)
                            }
                            field("上限 (MHz)") {
                                TextField("440.0", text: $upperMHzText)
                                    .textFieldStyle(.roundedBorder)
                                    .appFont(.body, design: .monospaced)
                            }
                            field("標準 (MHz)") {
                                TextField("433.0", text: $defaultMHzText)
                                    .textFieldStyle(.roundedBorder)
                                    .appFont(.body, design: .monospaced)
                            }
                        }

                        field("バンドエッジ表示") {
                            TextField("430.000 - 440.000 MHz", text: $japanEdgeLabel)
                                .textFieldStyle(.roundedBorder)
                                .appFont(.body, design: .monospaced)
                        }

                        field("資格制限注釈（任意・空欄で制限なし）") {
                            TextField("例: 4アマ不可 / 3・4アマ不可 / 1アマのみ", text: $licenseNote)
                                .textFieldStyle(.roundedBorder)
                        }

                        field("詳細ツールチップ（任意）") {
                            TextField("補足説明など", text: $detailNote)
                                .textFieldStyle(.roundedBorder)
                        }

                        HStack {
                            Button("このバンドを削除", role: .destructive) {
                                workingBands.remove(at: idx)
                                if workingBands.isEmpty {
                                    selectedIndex = nil
                                } else {
                                    selectRow(min(idx, workingBands.count - 1))
                                }
                            }
                            .controlSize(.small)
                            .disabled(workingBands.count <= 1)

                            Spacer()

                            Button("変更をリストに反映") {
                                applyEditorToRow(idx)
                            }
                            .controlSize(.small)
                            .buttonStyle(.bordered)
                        }
                    } else {
                        Text("左のリストからバンドを選択してください。")
                            .foregroundStyle(.secondary)
                    }

                    Divider()

                    Button {
                        addNewBand()
                    } label: {
                        Label("バンドを追加", systemImage: "plus")
                    }
                    .controlSize(.small)

                    Spacer()
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }

            Divider()

            HStack(spacing: 8) {
                Button("JSON書出") { exportJSON() }
                    .controlSize(.small)
                Button("JSON読込") { importJSON() }
                    .controlSize(.small)
                Button("内蔵デフォルトに戻す", role: .destructive) {
                    workingBands = RadioHelpers.bands
                    selectRow(0)
                    store.resetBandPlanToDefault()
                }
                .controlSize(.small)
                Spacer()
                Button("キャンセル") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("保存して適用") {
                    if let idx = selectedIndex, idx < workingBands.count {
                        applyEditorToRow(idx)
                    }
                    store.saveCustomBandPlan(workingBands)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
        .frame(width: 780, height: 590)
        .onAppear {
            workingBands = store.effectiveBands
            if !workingBands.isEmpty {
                selectRow(0)
            }
        }
    }

    private func field<Content: View>(_ label: String, width: CGFloat? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).appFont(.caption2).foregroundStyle(.secondary)
            content()
        }
        .frame(width: width)
        .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
    }

    private func selectRow(_ idx: Int) {
        guard idx >= 0 && idx < workingBands.count else { return }
        selectedIndex = idx
        let def = workingBands[idx]
        bandName = def.name
        freqLabel = def.frequencyLabel
        lowerMHzText = "\(def.lowerMHz)"
        upperMHzText = "\(def.upperMHz)"
        defaultMHzText = "\(def.defaultFrequencyMHz)"
        japanEdgeLabel = def.japanEdgeLabel
        licenseNote = def.japanLicenseNote ?? ""
        detailNote = def.japanDetailNote ?? ""
    }

    private func applyEditorToRow(_ idx: Int) {
        guard idx >= 0 && idx < workingBands.count else { return }
        let name = bandName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty,
              let lo = Double(lowerMHzText.trimmingCharacters(in: .whitespaces)),
              let hi = Double(upperMHzText.trimmingCharacters(in: .whitespaces)),
              let defFreq = Double(defaultMHzText.trimmingCharacters(in: .whitespaces))
        else {
            store.errorMessage = "バンド名・下限/上限/標準周波数を正しく入力してください。"
            return
        }
        let cleanNote = licenseNote.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanDetail = detailNote.trimmingCharacters(in: .whitespacesAndNewlines)
        workingBands[idx] = RadioHelpers.BandDefinition(
            name: name,
            lowerMHz: min(lo, hi),
            upperMHz: max(lo, hi),
            defaultFrequencyMHz: defFreq,
            frequencyLabel: freqLabel.trimmingCharacters(in: .whitespacesAndNewlines),
            japanEdgeLabel: japanEdgeLabel.trimmingCharacters(in: .whitespacesAndNewlines),
            japanLicenseNote: cleanNote.isEmpty ? nil : cleanNote,
            japanDetailNote: cleanDetail.isEmpty ? nil : cleanDetail
        )
    }

    private func addNewBand() {
        let newDef = RadioHelpers.BandDefinition(
            name: "6cm",
            lowerMHz: 5650.0,
            upperMHz: 5850.0,
            defaultFrequencyMHz: 5760.0,
            frequencyLabel: "5.6GHz",
            japanEdgeLabel: "5650 - 5850 MHz",
            japanLicenseNote: nil
        )
        workingBands.append(newDef)
        selectRow(workingBands.count - 1)
    }

    private func exportJSON() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "qslnote_band_plan.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(workingBands)
            try data.write(to: url, options: .atomic)
            store.showStatus("バンドプランJSONを書き出しました。")
        } catch {
            store.errorMessage = "JSON書出に失敗しました: \(error.localizedDescription)"
        }
    }

    private func importJSON() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode([RadioHelpers.BandDefinition].self, from: data)
            guard !decoded.isEmpty else { return }
            workingBands = decoded
            selectRow(0)
            store.showStatus("バンドプラン \(decoded.count) 件を読み込みました。「保存して適用」で反映されます。")
        } catch {
            store.errorMessage = "JSON読込に失敗しました: \(error.localizedDescription)"
        }
    }
}
