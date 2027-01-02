import SwiftUI
import AppKit
import UniformTypeIdentifiers
import QSLnoteCore
import QSLnoteShared

public struct ImportMergeExportView: View {
    @Bindable var store: LogbookStore
    @ViewState private var incomingRecords: [QSORecord] = []
    @ViewState private var loadedFilename: String = ""
    @ViewState private var loadedEncoding: String = ""
    @ViewState private var timeToleranceMinutes: Double = 10
    @ViewState private var ignorePortableSuffix: Bool = false
    @ViewState private var duplicatePolicy: DuplicatePolicy = .fillBlanks
    @ViewState private var mergePlan: MergePlan?
    @ViewState private var isDropTargeted = false

    // Export options
    @ViewState private var exportScope: Int = 0
    @ViewState private var exportProfile: ADIFExportProfile = .standardFull

    public init(store: LogbookStore) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Section 1: ADIF Import & Duplicate Merge
                GroupBox {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Label("ADIFインポート・重複統合", systemImage: "square.and.arrow.down")
                                .appFont(.title3, weight: .bold)
                            Spacer()
                            if !loadedFilename.isEmpty {
                                Text("\(loadedFilename) (\(loadedEncoding) / \(incomingRecords.count)件)")
                                    .appFont(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Text("他のログソフトやモバイルアプリ（Turbo HAMLOG / WSJT-X / JTDX / HAMRS / PoLo / RUMlog2Go 等）から書き出した ADIF ファイル（.adi / .adif）を読み込み、重複を自動判定して安全にインポート・統合します。")
                            .appFont(.caption)
                            .foregroundStyle(.secondary)

                        // Drop zone + quick folder buttons
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(isDropTargeted ? Color.accentColor : Color.secondary.opacity(0.4), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                                .background((isDropTargeted ? Color.accentColor.opacity(0.1) : Color.clear), in: RoundedRectangle(cornerRadius: 10))
                                .frame(height: 82)
                                .overlay {
                                    HStack(spacing: 10) {
                                        Image(systemName: "arrow.down.doc.fill")
                                            .appFont(.title2)
                                            .foregroundStyle(Color.accentColor)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("ここに .adi / .adif をドラッグ＆ドロップ")
                                                .appFont(.callout, weight: .bold)
                                            Text("UTF-8 / Shift-JIS 両対応")
                                                .appFont(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                                    guard let provider = providers.first else { return false }
                                    _ = provider.loadObject(ofClass: URL.self) { url, _ in
                                        if let url {
                                            Task { @MainActor in loadADIF(from: url) }
                                        }
                                    }
                                    return true
                                }

                            VStack(spacing: 6) {
                                Button {
                                    chooseADIFFile(initialDirectory: nil)
                                } label: {
                                    Label("ファイルを選択...", systemImage: "folder")
                                        .frame(width: 190, alignment: .leading)
                                }
                                .controlSize(.small)

                                Button {
                                    let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
                                    chooseADIFFile(initialDirectory: downloads)
                                } label: {
                                    Label("ダウンロードから選択", systemImage: "arrow.down.circle")
                                        .frame(width: 190, alignment: .leading)
                                }
                                .controlSize(.small)

                                Button {
                                    let iCloud = FileManager.default.homeDirectoryForCurrentUser
                                        .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs")
                                    chooseADIFFile(initialDirectory: iCloud)
                                } label: {
                                    Label("iCloud Driveから選択", systemImage: "icloud")
                                        .frame(width: 190, alignment: .leading)
                                }
                                .controlSize(.small)
                            }
                        }

                        // Merge options
                        HStack(spacing: 16) {
                            Picker("時刻許容幅", selection: $timeToleranceMinutes) {
                                Text("±1分").tag(1.0)
                                Text("±5分").tag(5.0)
                                Text("±10分 (標準)").tag(10.0)
                                Text("±30分").tag(30.0)
                            }
                            .frame(width: 185)

                            Picker("重複時の処理", selection: $duplicatePolicy) {
                                ForEach(DuplicatePolicy.allCases) { p in
                                    Text(p.displayName).tag(p)
                                }
                            }
                            .frame(width: 280)

                            Toggle("移動サフィックス(/P,/M等)を無視して照合", isOn: $ignorePortableSuffix)
                                .appFont(.caption)
                        }
                        .onChange(of: timeToleranceMinutes) { _, _ in recomputePlan() }
                        .onChange(of: duplicatePolicy) { _, _ in recomputePlan() }
                        .onChange(of: ignorePortableSuffix) { _, _ in recomputePlan() }

                        if let plan = mergePlan {
                            Divider()

                            HStack(spacing: 12) {
                                MergeStatBadge(title: "新規追加", count: plan.newRecords.count, color: .green)
                                MergeStatBadge(title: "情報補完・更新", count: plan.enrichedPairs.count, color: .blue)
                                MergeStatBadge(title: "重複 (変更なし/スキップ)", count: plan.exactDuplicates.count, color: .secondary)

                                Spacer()

                                Button("クリア") {
                                    incomingRecords = []
                                    mergePlan = nil
                                    loadedFilename = ""
                                }

                                Button {
                                    executeMerge(plan: plan)
                                } label: {
                                    Label("インポートを実行", systemImage: "square.and.arrow.down.on.square")
                                }
                                .buttonStyle(.borderedProminent)
                                .disabled(plan.newRecords.isEmpty && (duplicatePolicy == .skip || plan.enrichedPairs.isEmpty))
                            }

                            if !plan.newRecords.isEmpty || !plan.enrichedPairs.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("プレビュー (先頭20件)")
                                        .appFont(.caption, weight: .bold)
                                        .foregroundStyle(.secondary)
                                    ForEach(Array(plan.newRecords.prefix(10))) { rec in
                                        HStack {
                                            Text("新規")
                                                .appFont(.caption2, weight: .bold)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(Color.green.opacity(0.2), in: RoundedRectangle(cornerRadius: 3))
                                                .foregroundStyle(.green)
                                            Text(rec.callsign)
                                                .appFont(.caption, weight: .bold, design: .monospaced)
                                            Text("\(rec.band) \(rec.displayMode)")
                                                .appFont(.caption)
                                                .foregroundStyle(.secondary)
                                            Spacer()
                                            Text(RadioHelpers.formatDateTime(rec.qsoDateTime, timezone: store.stationProfile.displayTimezone))
                                                .appFont(.caption, design: .monospaced)
                                        }
                                    }
                                    ForEach(Array(plan.enrichedPairs.prefix(10))) { pair in
                                        HStack {
                                            Text("補完")
                                                .appFont(.caption2, weight: .bold)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(Color.blue.opacity(0.2), in: RoundedRectangle(cornerRadius: 3))
                                                .foregroundStyle(.blue)
                                            Text(pair.existing.callsign)
                                                .appFont(.caption, weight: .bold, design: .monospaced)
                                            Text(pair.changedFields.joined(separator: ", "))
                                                .appFont(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                            Spacer()
                                            Text(RadioHelpers.formatDateTime(pair.existing.qsoDateTime, timezone: store.stationProfile.displayTimezone))
                                                .appFont(.caption, design: .monospaced)
                                        }
                                    }
                                }
                                .padding(8)
                                .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 6))
                            }
                        }
                    }
                    .padding(10)
                }

                // Section 2: ADIF Export
                GroupBox {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("ADIFエクスポート", systemImage: "square.and.arrow.up")
                            .appFont(.title3, weight: .bold)

                        HStack(spacing: 16) {
                            Picker("出力対象", selection: $exportScope) {
                                Text("全ログ (\(store.qsos.count)件)").tag(0)
                                Text("現在のフィルタ結果 (\(store.filteredQSOs.count)件)").tag(1)
                                Text("選択中のみ (\(store.selectedQSOIDs.count)件)").tag(2)
                            }
                            .frame(width: 240)

                            Picker("出力形式", selection: $exportProfile) {
                                ForEach(ADIFExportProfile.allCases) { p in
                                    Text(p.displayName).tag(p)
                                }
                            }
                            .frame(width: 260)

                            Spacer()

                            Button {
                                let records = exportTargetRecords()
                                let filename = "QSLnote_\(RadioHelpers.formatADIFDateUTC(Date())).adi"
                                _ = store.exportADIFWithSavePanel(records: records, profile: exportProfile, defaultFilename: filename)
                            } label: {
                                Label("ADIFを保存...", systemImage: "square.and.arrow.up.fill")
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(exportTargetRecords().isEmpty)
                        }
                    }
                    .padding(10)
                }
            }
            .padding(18)
        }
        .navigationTitle("インポート・エクスポート")
        .onAppear {
            if let dropped = store.pendingDroppedADIFURL {
                store.pendingDroppedADIFURL = nil
                loadADIF(from: dropped)
            }
        }
        .onChange(of: store.pendingDroppedADIFURL) { _, url in
            if let url {
                store.pendingDroppedADIFURL = nil
                loadADIF(from: url)
            }
        }
    }

    private func exportTargetRecords() -> [QSORecord] {
        switch exportScope {
        case 1: return store.filteredQSOs
        case 2: return store.qsos.filter { store.selectedQSOIDs.contains($0.id) }
        default: return store.qsos
        }
    }

    private func chooseADIFFile(initialDirectory: URL?) {
        let panel = NSOpenPanel()
        if let initialDirectory, FileManager.default.fileExists(atPath: initialDirectory.path) {
            panel.directoryURL = initialDirectory
        }
        panel.allowedContentTypes = [
            UTType(filenameExtension: "adi") ?? .plainText,
            UTType(filenameExtension: "adif") ?? .plainText,
            .plainText
        ]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        loadADIF(from: url)
    }

    private func loadADIF(from url: URL) {
        do {
            let result = try ADIFParser.parse(url: url)
            incomingRecords = result.records
            loadedFilename = url.lastPathComponent
            loadedEncoding = result.encodingUsed
            recomputePlan()
            if result.records.isEmpty {
                store.errorMessage = "ADIFファイル内に有効なQSOレコードが見つかりませんでした。"
            }
        } catch {
            store.errorMessage = "ADIF読み込みエラー: \(error.localizedDescription)"
        }
    }

    private func recomputePlan() {
        guard !incomingRecords.isEmpty else {
            mergePlan = nil
            return
        }
        let options = MergeOptions(
            timeToleranceMinutes: timeToleranceMinutes,
            ignorePortableSuffix: ignorePortableSuffix,
            duplicatePolicy: duplicatePolicy,
            sourceLabel: loadedFilename.isEmpty ? "ADIF Import" : loadedFilename
        )
        mergePlan = QSOImportMerger.analyze(existing: store.qsos, incoming: incomingRecords, options: options)
    }

    private func executeMerge(plan: MergePlan) {
        let toUpsert = QSOImportMerger.apply(plan: plan, policy: duplicatePolicy)
        let msg = "インポート完了: 新規 \(plan.newRecords.count)件 / 更新 \(plan.enrichedPairs.count)件"
        store.upsertQSOs(toUpsert, status: msg)
        incomingRecords = []
        mergePlan = nil
        loadedFilename = ""
    }
}

private struct MergeStatBadge: View {
    let title: String
    let count: Int
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .appFont(.caption)
                .foregroundStyle(.secondary)
            Text("\(count)")
                .appFont(.callout, weight: .bold, design: .monospaced)
                .foregroundStyle(color)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
    }
}
