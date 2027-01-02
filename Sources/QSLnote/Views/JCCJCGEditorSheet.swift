import SwiftUI
import AppKit
import UniformTypeIdentifiers
import QSLnoteCore
import QSLnoteShared

public struct JCCJCGEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: LogbookStore

    @ViewState private var searchText: String = ""
    @ViewState private var customOnly: Bool = false

    // Add / edit form
    @ViewState private var editingOverrideID: UUID?
    @ViewState private var prefecture: String = ""
    @ViewState private var areaName: String = ""
    @ViewState private var kind: JCCJCGEntryKind = .jcc
    @ViewState private var code: String = ""
    @ViewState private var isDisabled: Bool = false
    @ViewState private var note: String = ""

    private var builtInEntries: [JCCJCGMasterEntry] {
        _ = store.jarlJCCUpdateService.datasetVersion
        return JCCJCGResolver.builtInEntries()
    }

    public init(store: LogbookStore) {
        self.store = store
    }

    private struct DisplayRow: Identifiable {
        let id: String
        let prefecture: String
        let areaName: String
        let kind: JCCJCGEntryKind
        let code: String
        let isOverride: Bool
        let isDisabled: Bool
        let note: String
        let category: String
        let overrideItem: JCCJCGOverride?
    }

    private var rows: [DisplayRow] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let overrideRows = store.jccJcgOverrides.map { ov in
            DisplayRow(
                id: "ov-\(ov.id.uuidString)",
                prefecture: ov.prefecture,
                areaName: ov.areaName,
                kind: ov.kind,
                code: ov.code,
                isOverride: true,
                isDisabled: ov.isDisabled,
                note: ov.note,
                category: ov.isDisabled ? "無効化" : "カスタム",
                overrideItem: ov
            )
        }

        let source: [DisplayRow]
        if customOnly {
            source = overrideRows
        } else {
            let builtInRows = builtInEntries.map { e in
                DisplayRow(
                    id: "bi-\(e.id)",
                    prefecture: e.prefecture,
                    areaName: e.areaName,
                    kind: e.kind,
                    code: e.code,
                    isOverride: false,
                    isDisabled: false,
                    note: "",
                    category: e.category,
                    overrideItem: nil
                )
            }
            source = overrideRows + builtInRows
        }

        guard !query.isEmpty else {
            return Array(source.prefix(400))
        }
        return Array(source.filter { row in
            row.prefecture.lowercased().contains(query)
                || row.areaName.lowercased().contains(query)
                || row.code.lowercased().contains(query)
                || row.kind.rawValue.lowercased().contains(query)
                || row.note.lowercased().contains(query)
        }.prefix(400))
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("JCC / JCG マスターリスト編集")
                        .appFont(.title3, weight: .bold)
                    Text("JARL公式サイトから最新リストを一括取得できます。市町村合併や個別修正はカスタム項目を追加/上書きできます（カスタム項目が最優先）。")
                        .appFont(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 6) {
                        if store.jarlJCCUpdateService.isUsingDownloaded {
                            Button("内蔵データに戻す") {
                                store.jarlJCCUpdateService.resetToBuiltIn()
                            }
                            .controlSize(.small)
                            .disabled(store.jarlJCCUpdateService.isUpdating)
                        }
                        Button {
                            Task { await store.jarlJCCUpdateService.refreshFromJARL() }
                        } label: {
                            if store.jarlJCCUpdateService.isUpdating {
                                HStack(spacing: 4) {
                                    ProgressView().controlSize(.mini)
                                    Text("取得中...")
                                }
                            } else {
                                Label("JARL公式リストから最新を取得", systemImage: "arrow.clockwise")
                            }
                        }
                        .controlSize(.small)
                        .buttonStyle(.bordered)
                        .disabled(store.jarlJCCUpdateService.isUpdating)
                    }
                    if let err = store.jarlJCCUpdateService.errorMessage {
                        Text(err)
                            .appFont(.caption2)
                            .foregroundStyle(.red)
                            .lineLimit(1)
                    } else if let msg = store.jarlJCCUpdateService.statusMessage {
                        Text(msg)
                            .appFont(.caption2)
                            .foregroundStyle(.green)
                            .lineLimit(1)
                    } else if store.jarlJCCUpdateService.isUsingDownloaded, let dt = store.jarlJCCUpdateService.updatedAt {
                        Text("取得済JARLデータ: \(RadioHelpers.formatDateTime(dt, timezone: store.stationProfile.displayTimezone))")
                            .appFont(.caption2)
                            .foregroundStyle(.blue)
                    } else {
                        Text("現在: 内蔵JARLデータ")
                            .appFont(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding()

            Divider()

            // Add / Edit form
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("都道府県（政令区は空欄可）").appFont(.caption2).foregroundStyle(.secondary)
                        TextField("例: 静岡 / 東京", text: $prefecture)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 140)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("市区郡町村名 *").appFont(.caption2).foregroundStyle(.secondary)
                        TextField("例: 浜松市中央区 / 〇〇市", text: $areaName)
                            .textFieldStyle(.roundedBorder)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("種別").appFont(.caption2).foregroundStyle(.secondary)
                        Picker("種別", selection: $kind) {
                            ForEach(JCCJCGEntryKind.allCases) { k in
                                Text(k.rawValue).tag(k)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 72)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("コード").appFont(.caption2).foregroundStyle(.secondary)
                        TextField("例: 180208", text: $code)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.body, design: .monospaced)
                            .frame(width: 96)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("メモ").appFont(.caption2).foregroundStyle(.secondary)
                        TextField("例: 2024再編", text: $note)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 120)
                    }
                }

                HStack {
                    Toggle("廃止・無効化する（現在地判定で除外）", isOn: $isDisabled)
                        .appFont(.caption)
                    Spacer()
                    if editingOverrideID != nil {
                        Button("編集キャンセル") { clearForm() }
                            .controlSize(.small)
                    } else {
                        Button("クリア") { clearForm() }
                            .controlSize(.small)
                    }
                    Button(editingOverrideID == nil ? "カスタム追加" : "変更を保存") {
                        saveForm()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(areaName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (!isDisabled && code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
            .background(.bar)

            Divider()

            // Search & filter bar
            HStack(spacing: 10) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("都道府県・市区町村・コードで検索...", text: $searchText)
                        .textFieldStyle(.plain)
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 6))

                Picker("表示", selection: $customOnly) {
                    Text("すべて").tag(false)
                    Text("カスタムのみ (\(store.jccJcgOverrides.count))").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(width: 240)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)

            Divider()

            // List
            Table(rows) {
                TableColumn("区分") { (row: DisplayRow) in
                    Text(row.category)
                        .appFont(size: 10, weight: .bold)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(
                            row.isDisabled
                            ? Color.orange.opacity(0.18)
                            : (row.isOverride ? Color.blue.opacity(0.18) : Color.secondary.opacity(0.12)),
                            in: RoundedRectangle(cornerRadius: 4)
                        )
                        .foregroundStyle(
                            row.isDisabled ? Color.orange : (row.isOverride ? Color.blue : Color.secondary)
                        )
                }
                .width(min: 60, ideal: 70)

                TableColumn("都道府県") { (row: DisplayRow) in
                    Text(row.prefecture.isEmpty ? "—" : row.prefecture)
                        .appFont(.caption)
                }
                .width(min: 62, ideal: 74)

                TableColumn("市区郡町村名") { (row: DisplayRow) in
                    Text(row.areaName)
                        .appFont(.caption)
                }
                .width(min: 140, ideal: 185)

                TableColumn("コード") { (row: DisplayRow) in
                    Text(row.isDisabled ? "(無効)" : "\(row.kind.rawValue) \(row.code)")
                        .appFont(.caption, weight: .bold, design: .monospaced)
                        .foregroundStyle(row.isDisabled ? .orange : .primary)
                }
                .width(min: 96, ideal: 112)

                TableColumn("メモ") { (row: DisplayRow) in
                    Text(row.note.isEmpty ? "—" : row.note)
                        .appFont(.caption2)
                        .foregroundStyle(row.note.isEmpty ? .tertiary : .secondary)
                        .lineLimit(1)
                }
                .width(min: 80, ideal: 120)

                TableColumn("操作") { (row: DisplayRow) in
                    if let ov = row.overrideItem {
                        HStack(spacing: 6) {
                            Button("編集") {
                                loadForEdit(ov)
                            }
                            .controlSize(.mini)
                            Button("削除", role: .destructive) {
                                store.deleteJCCJCGOverride(id: ov.id)
                                if editingOverrideID == ov.id { clearForm() }
                            }
                            .controlSize(.mini)
                        }
                    } else {
                        Button("上書き") {
                            editingOverrideID = nil
                            prefecture = row.prefecture
                            areaName = row.areaName
                            kind = row.kind
                            code = row.code
                            isDisabled = false
                            note = "内蔵リストを上書き"
                        }
                        .controlSize(.mini)
                    }
                }
                .width(min: 96, ideal: 110)
            }
            .controlSize(.small)

            Divider()

            // Footer
            HStack(spacing: 10) {
                let _ = store.jarlJCCUpdateService.datasetVersion
                let counts = JCCJCGResolver.builtInCounts
                let sourceTag = store.jarlJCCUpdateService.isUsingDownloaded ? "取得済JARL" : "内蔵"
                Text("\(sourceTag): 市/特別区 \(counts.cities) / 政令区 \(counts.wards) / 郡 \(counts.guns) / 町村 \(counts.towns) ・ カスタム: \(store.jccJcgOverrides.count)件")
                    .appFont(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("JSON書出") { exportOverridesJSON() }
                    .controlSize(.small)
                    .disabled(store.jccJcgOverrides.isEmpty)
                Button("JSON読込") { importOverridesJSON() }
                    .controlSize(.small)
                Button("カスタム全削除", role: .destructive) {
                    store.resetJCCJCGOverrides()
                    clearForm()
                }
                .controlSize(.small)
                .disabled(store.jccJcgOverrides.isEmpty)
                Button("閉じる") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .controlSize(.small)
            }
            .padding()
        }
        .frame(width: 780, height: 620)
    }

    private func loadForEdit(_ ov: JCCJCGOverride) {
        editingOverrideID = ov.id
        prefecture = ov.prefecture
        areaName = ov.areaName
        kind = ov.kind
        code = ov.code
        isDisabled = ov.isDisabled
        note = ov.note
    }

    private func clearForm() {
        editingOverrideID = nil
        prefecture = ""
        areaName = ""
        kind = .jcc
        code = ""
        isDisabled = false
        note = ""
    }

    private func saveForm() {
        let trimmedArea = areaName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedArea.isEmpty else { return }
        let trimmedCode = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let item = JCCJCGOverride(
            id: editingOverrideID ?? UUID(),
            prefecture: JCCJCGResolver.normalizePrefecture(prefecture),
            areaName: trimmedArea,
            kind: kind,
            code: isDisabled ? trimmedCode : trimmedCode,
            isDisabled: isDisabled,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        store.upsertJCCJCGOverride(item)
        clearForm()
    }

    private func exportOverridesJSON() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "jcc_jcg_overrides.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(store.jccJcgOverrides)
            try data.write(to: url, options: .atomic)
            store.showStatus("JCC/JCGカスタム設定を書き出しました: \(url.lastPathComponent)")
        } catch {
            store.errorMessage = "JSON書出に失敗しました: \(error.localizedDescription)"
        }
    }

    private func importOverridesJSON() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode([JCCJCGOverride].self, from: data)
            store.replaceJCCJCGOverrides(decoded, status: "JCC/JCGカスタム設定 \(decoded.count)件を読み込みました。")
        } catch {
            store.errorMessage = "JSON読込に失敗しました: \(error.localizedDescription)"
        }
    }
}
