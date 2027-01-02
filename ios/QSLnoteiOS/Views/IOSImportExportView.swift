import SwiftUI
import UniformTypeIdentifiers
import QSLnoteCore
import QSLnoteShared

struct IOSImportExportView: View {
    @Bindable var store: IOSLogbookStore

    enum ExportScope: String, CaseIterable, Identifiable {
        case all = "全件"
        case today = "今日"
        case thisMonth = "今月"
        case potaSota = "POTA/SOTA"
        var id: String { rawValue }
    }

    @State private var exportScope: ExportScope = .all
    @State private var exportProfile: ADIFExportProfile = .standardFull
    @State private var exportedURL: URL?

    @State private var isShowingImporter: Bool = false
    @State private var duplicatePolicy: DuplicatePolicy = .fillBlanks
    @State private var pendingImportResult: ADIFParseResult?
    @State private var pendingMergePlan: MergePlan?

    private var scopedRecords: [QSORecord] {
        var cal = Calendar.current
        cal.timeZone = store.stationProfile.displayTimezone.timeZone
        let now = Date()
        switch exportScope {
        case .all:
            return store.qsos
        case .today:
            return store.qsos.filter { cal.isDate($0.qsoDateTime, inSameDayAs: now) }
        case .thisMonth:
            return store.qsos.filter { cal.isDate($0.qsoDateTime, equalTo: now, toGranularity: .month) }
        case .potaSota:
            return store.qsos.filter {
                !$0.myPotaRef.isEmpty || !$0.theirPotaRef.isEmpty || !$0.mySotaRef.isEmpty || !$0.sotaRef.isEmpty
            }
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Macへ送る（ADIFエクスポート）") {
                    Picker("出力範囲", selection: $exportScope) {
                        ForEach(ExportScope.allCases) { scope in
                            Text(scope.rawValue).tag(scope)
                        }
                    }
                    Picker("形式", selection: $exportProfile) {
                        ForEach(ADIFExportProfile.allCases) { p in
                            Text(p.displayName).tag(p)
                        }
                    }
                    Text("対象件数: \(scopedRecords.count) 件")
                        .appFont(.callout, design: .monospaced)
                        .foregroundStyle(.secondary)

                    Button {
                        exportedURL = store.prepareADIFExportURL(records: scopedRecords, profile: exportProfile)
                    } label: {
                        Label("ADIFファイルを作成", systemImage: "doc.badge.plus")
                    }
                    .disabled(scopedRecords.isEmpty)

                    if let url = exportedURL {
                        ShareLink(item: url) {
                            Label("AirDrop / ファイルアプリへ送る", systemImage: "square.and.arrow.up")
                                .appFont(.callout, weight: .bold)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }

                Section("Macから取り込む（ADIFインポート）") {
                    Button {
                        isShowingImporter = true
                    } label: {
                        Label("ADIFファイルを選択 (.adi / .adif)", systemImage: "folder.badge.plus")
                    }

                    if let plan = pendingMergePlan, let result = pendingImportResult {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("解析完了（文字コード: \(result.encodingUsed)）")
                                .appFont(.callout, weight: .bold)
                            Text("新規追加: \(plan.newRecords.count) 件 / 補完統合: \(plan.enrichedPairs.count) 件 / 完全重複: \(plan.exactDuplicates.count) 件")
                                .appFont(.caption, design: .monospaced)
                                .foregroundStyle(.secondary)

                            Picker("重複時の扱い", selection: $duplicatePolicy) {
                                ForEach(DuplicatePolicy.allCases) { p in
                                    Text(p.displayName).tag(p)
                                }
                            }

                            HStack {
                                Button("キャンセル", role: .cancel) {
                                    pendingMergePlan = nil
                                    pendingImportResult = nil
                                }
                                Spacer()
                                Button("取り込み実行") {
                                    store.applyADIFImport(plan: plan, policy: duplicatePolicy)
                                    pendingMergePlan = nil
                                    pendingImportResult = nil
                                }
                                .buttonStyle(.borderedProminent)
                            }
                            .padding(.top, 4)
                        }
                    }
                }

                Section("ヒント") {
                    Text("無料 Apple ID のままでも、AirDrop や「ファイル」アプリ経由の iCloud Drive 保存を使えば Mac 版「インポート・エクスポート」と安全に合流できます。")
                        .appFont(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Mac合流・ADIF")
            .iosKeyboardDismissible()
            .fileImporter(
                isPresented: $isShowingImporter,
                allowedContentTypes: [.plainText, .data],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        loadImportPreview(from: url)
                    }
                case .failure(let error):
                    store.errorMessage = error.localizedDescription
                }
            }
            .onAppear {
                if let url = store.incomingADIFURL {
                    store.incomingADIFURL = nil
                    loadImportPreview(from: url)
                }
            }
            .onChange(of: store.incomingADIFURL) { _, url in
                if let url {
                    store.incomingADIFURL = nil
                    loadImportPreview(from: url)
                }
            }
        }
    }

    private func loadImportPreview(from url: URL) {
        do {
            let preview = try store.previewADIFImport(from: url)
            pendingImportResult = preview.parseResult
            pendingMergePlan = preview.plan
        } catch {
            store.errorMessage = "ADIFの読み込みに失敗しました: \(error.localizedDescription)"
        }
    }
}
