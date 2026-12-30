import SwiftUI
import AppKit
import QSLnoteCore

public struct StationSettingsView: View {
    @Bindable var store: LogbookStore
    @ViewState private var draft: StationProfile = StationProfile()
    @ViewState private var powerText: String = ""
    @ViewState private var isPresentingJCCEditor: Bool = false
    @ViewState private var isPresentingPresetEditor: Bool = false
    @ViewState private var isPresentingBandPlanEditor: Bool = false

    public init(store: LogbookStore) {
        self.store = store
    }

    public var body: some View {
        Form {
            Section("自局プロフィール (新規QSO・QSLカードに反映)") {
                TextField("自局コールサイン", text: uppercasedBinding($draft.myCallsign))
                    .font(.system(.body, design: .monospaced).bold())
                TextField("オペレーター名", text: $draft.operatorName)
                TextField("常置場所 / QTH", text: $draft.myQth)
                TextField("JCC / JCG (数字のみ可)", text: $draft.myJccJcg)
                TextField("グリッドロケーター", text: uppercasedBinding($draft.myGridSquare))
                    .font(.system(.body, design: .monospaced))
            }

            Section("デフォルト運用設備") {
                HStack(spacing: 12) {
                    Picker("デフォルトバンド", selection: $draft.defaultBand) {
                        ForEach(RadioHelpers.bands, id: \.name) { def in
                            Text(def.menuLabel).tag(def.name)
                        }
                    }
                    Picker("デフォルトモード", selection: $draft.defaultMode) {
                        ForEach(RadioHelpers.commonModes, id: \.self) { m in
                            Text(m).tag(m)
                        }
                    }
                }
                TextField("使用リグ", text: $draft.defaultRig)
                TextField("使用アンテナ", text: $draft.defaultAntenna)
                TextField("送信出力 (W)", text: $powerText)
                TextField("デフォルトPOTA (移動時)", text: uppercasedBinding($draft.defaultPotaRef))
                    .font(.system(.body, design: .monospaced))
                TextField("デフォルトSOTA (山岳移動時)", text: uppercasedBinding($draft.defaultSotaRef))
                    .font(.system(.body, design: .monospaced))
                TextField("QSLカード標準メッセージ", text: $draft.defaultQslMessage)
            }

            Section("JCC / JCG マスターリスト (現在地自動判定)") {
                let _ = store.jarlJCCUpdateService.datasetVersion
                let counts = JCCJCGResolver.builtInCounts
                LabeledContent(store.jarlJCCUpdateService.isUsingDownloaded ? "取得済JARLデータ" : "内蔵JARLデータ") {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("市/特別区 \(counts.cities) ・ 政令区 \(counts.wards) ・ 郡 \(counts.guns) ・ 町村 \(counts.towns)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if store.jarlJCCUpdateService.isUsingDownloaded, let dt = store.jarlJCCUpdateService.updatedAt {
                            Text("最終更新: \(RadioHelpers.formatDateTime(dt, timezone: draft.displayTimezone))")
                                .font(.caption2)
                                .foregroundStyle(.blue)
                        }
                    }
                }
                LabeledContent("カスタム上書き / 追加") {
                    Text("\(store.jccJcgOverrides.count) 件")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(store.jccJcgOverrides.isEmpty ? Color.secondary : Color.blue)
                }
                HStack(spacing: 10) {
                    Button("JCC / JCG リストを編集...") {
                        isPresentingJCCEditor = true
                    }
                    Button {
                        Task { await store.jarlJCCUpdateService.refreshFromJARL() }
                    } label: {
                        if store.jarlJCCUpdateService.isUpdating {
                            ProgressView().controlSize(.mini)
                        } else {
                            Label("JARL公式リスト更新", systemImage: "arrow.clockwise")
                        }
                    }
                    .disabled(store.jarlJCCUpdateService.isUpdating)
                }
                if let err = store.jarlJCCUpdateService.errorMessage {
                    Text(err).font(.caption2).foregroundStyle(.red)
                } else if let msg = store.jarlJCCUpdateService.statusMessage {
                    Text(msg).font(.caption2).foregroundStyle(.green)
                }
            }

            Section("運用プリセット (固定局・移動運用)") {
                LabeledContent("登録済みプリセット") {
                    Text("\(store.stationPresets.count) 件")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(store.stationPresets.isEmpty ? Color.secondary : Color.blue)
                }
                Button("運用プリセットを管理...") {
                    isPresentingPresetEditor = true
                }
            }

            Section("バンドプラン（日本国内・更新対応）") {
                LabeledContent("現在のバンドプラン") {
                    Text(store.customBands.isEmpty ? "内蔵デフォルト (\(RadioHelpers.bands.count)バンド)" : "カスタム (\(store.customBands.count)バンド)")
                        .font(.caption)
                        .foregroundStyle(store.customBands.isEmpty ? Color.secondary : Color.blue)
                }
                Button("バンドプランを編集...") {
                    isPresentingBandPlanEditor = true
                }
            }

            Section("新規ログ入力時のQSL初期設定") {
                HStack(spacing: 10) {
                    Text("紙QSL").frame(width: 90, alignment: .leading)
                    Picker("紙送", selection: Binding(
                        get: { draft.defaultPaperQslStatus },
                        set: { next in
                            draft.defaultPaperQslStatus = next
                            if next == .none {
                                draft.defaultPaperQslMethod = .none
                                if draft.defaultPaperQslRcvdStatus == .pending { draft.defaultPaperQslRcvdStatus = .none }
                            } else if draft.defaultPaperQslMethod == .none {
                                draft.defaultPaperQslMethod = .bureau
                                if draft.defaultPaperQslRcvdStatus == .none { draft.defaultPaperQslRcvdStatus = .pending }
                            }
                        }
                    )) {
                        ForEach(QSLSendStatus.allCases) { st in Text(st.displayName).tag(st) }
                    }
                    .labelsHidden()
                    .frame(width: 130)

                    Picker("紙受", selection: $draft.defaultPaperQslRcvdStatus) {
                        ForEach(QSLReceiveStatus.allCases) { st in Text(st.displayName).tag(st) }
                    }
                    .labelsHidden()
                    .frame(width: 130)

                    Picker("送付方法", selection: Binding(
                        get: { draft.defaultPaperQslMethod },
                        set: { newMethod in
                            draft.defaultPaperQslMethod = newMethod
                            if newMethod == .none {
                                if draft.defaultPaperQslStatus == .queued { draft.defaultPaperQslStatus = .none }
                                if draft.defaultPaperQslRcvdStatus == .pending { draft.defaultPaperQslRcvdStatus = .none }
                            } else {
                                if draft.defaultPaperQslStatus == .none { draft.defaultPaperQslStatus = .queued }
                                if draft.defaultPaperQslRcvdStatus == .none { draft.defaultPaperQslRcvdStatus = .pending }
                            }
                        }
                    )) {
                        ForEach(PaperQSLMethod.allCases) { method in
                            Text(method.displayName).tag(method)
                        }
                    }
                    .frame(width: 185)
                }

                HStack(spacing: 10) {
                    Text("eQSL").frame(width: 90, alignment: .leading)
                    Picker("eQSL送", selection: $draft.defaultEqslStatus) {
                        ForEach(QSLSendStatus.allCases) { st in Text(st.displayName).tag(st) }
                    }.labelsHidden().frame(width: 130)
                    Picker("eQSL受", selection: $draft.defaultEqslRcvdStatus) {
                        ForEach(QSLReceiveStatus.allCases) { st in Text(st.displayName).tag(st) }
                    }.labelsHidden().frame(width: 130)
                }

                HStack(spacing: 10) {
                    Text("LoTW").frame(width: 90, alignment: .leading)
                    Picker("LoTW送", selection: $draft.defaultLotwStatus) {
                        ForEach(QSLSendStatus.allCases) { st in Text(st.displayName).tag(st) }
                    }.labelsHidden().frame(width: 130)
                    Picker("LoTW受", selection: $draft.defaultLotwRcvdStatus) {
                        ForEach(QSLReceiveStatus.allCases) { st in Text(st.displayName).tag(st) }
                    }.labelsHidden().frame(width: 130)
                }

                HStack(spacing: 10) {
                    Text("汎用電子QSL").frame(width: 90, alignment: .leading)
                    Picker("汎用送", selection: $draft.defaultCustomEqslStatus) {
                        ForEach(QSLSendStatus.allCases) { st in Text(st.displayName).tag(st) }
                    }.labelsHidden().frame(width: 130)
                    Picker("汎用受", selection: $draft.defaultCustomEqslRcvdStatus) {
                        ForEach(QSLReceiveStatus.allCases) { st in Text(st.displayName).tag(st) }
                    }.labelsHidden().frame(width: 130)
                }

                Text("※ 紙QSLを「なし / 不要」にすると送付方法も自動で「ノーカード」になります。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("表示設定") {
                Picker("ログ画面の標準タイムゾーン", selection: $draft.displayTimezone) {
                    ForEach(DisplayTimezone.allCases) { tz in
                        Text(tz.displayName).tag(tz)
                    }
                }
                Text("※ ADIFファイルの入出力は国際標準に従い常にUTCへ自動変換されます。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Text("※ 入力内容はこの画面を離れると自動保存され、新規ログ入力にも即座に反映されます。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("自局設定を保存") {
                        persistDraft(silent: false)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }

            Section("データベース・バックアップ") {
                LabeledContent("SQLiteファイル") {
                    Text(store.databasePath)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                if let report = store.integrityReport {
                    LabeledContent("整合性ステータス") {
                        HStack(spacing: 6) {
                            Image(systemName: report.hasIssues ? "exclamationmark.triangle.fill" : "checkmark.shield.fill")
                                .foregroundStyle(report.hasIssues ? .orange : .green)
                            Text(report.summaryText)
                                .font(.caption)
                                .foregroundStyle(report.hasIssues ? .orange : .secondary)
                        }
                    }
                    LabeledContent("最終チェック") {
                        Text(RadioHelpers.formatDateTime(report.checkedAt, timezone: draft.displayTimezone))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                Text("自局設定・交信ログ・カード背景画像は ~/Library/Application Support/QSLnote/ に分離保存されるため、Gitリポジトリには含まれません。")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 12) {
                    Button("保存フォルダをFinderで開く") {
                        let url = URL(fileURLWithPath: store.databasePath).deletingLastPathComponent()
                        NSWorkspace.shared.open(url)
                    }

                    Button("整合性チェック") {
                        store.runFullIntegrityCheck()
                    }

                    Button("SQLiteバックアップ") {
                        _ = store.exportSQLiteBackupWithSavePanel()
                    }

                    Button("全ログをADIFバックアップ") {
                        let filename = "QSLnote_backup_\(RadioHelpers.formatADIFDateUTC(Date())).adi"
                        _ = store.exportADIFWithSavePanel(records: store.qsos, profile: .standardFull, defaultFilename: filename)
                    }
                    .disabled(store.qsos.isEmpty)

                    Button("未使用画像を整理") {
                        store.cleanupUnusedCardAssetsNow()
                    }

                    Button("サンプル交信ログを追加") {
                        store.loadSampleData()
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("自局設定")
        .sheet(isPresented: $isPresentingJCCEditor) {
            JCCJCGEditorSheet(store: store)
        }
        .sheet(isPresented: $isPresentingPresetEditor) {
            StationPresetEditorSheet(store: store)
        }
        .sheet(isPresented: $isPresentingBandPlanEditor) {
            BandPlanEditorSheet(store: store)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("保存") {
                    persistDraft(silent: false)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut("s", modifiers: .command)
            }
        }
        .onAppear {
            draft = store.stationProfile
            powerText = draft.defaultPowerWatts.map {
                $0.rounded() == $0 ? "\(Int($0))" : String(format: "%.1f", $0)
            } ?? ""
        }
        .onDisappear {
            persistDraft(silent: true)
        }
    }

    private func uppercasedBinding(_ source: Binding<String>) -> Binding<String> {
        Binding(
            get: { source.wrappedValue },
            set: { source.wrappedValue = $0.uppercased() }
        )
    }

    private func persistDraft(silent: Bool) {
        draft.myCallsign = draft.myCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        draft.myGridSquare = draft.myGridSquare.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        draft.defaultPotaRef = draft.defaultPotaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        draft.defaultSotaRef = draft.defaultSotaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        draft.defaultPowerWatts = Double(powerText.trimmingCharacters(in: .whitespaces))
        draft.myJccJcg = RadioHelpers.normalizeJCCJCG(draft.myJccJcg)
        if draft.defaultBand != store.stationProfile.defaultBand || draft.defaultMode != store.stationProfile.defaultMode {
            draft.lastBand = draft.defaultBand
            draft.lastMode = draft.defaultMode
            draft.lastFrequencyMHz = RadioHelpers.defaultFrequency(forBand: draft.defaultBand, mode: draft.defaultMode)
        }
        if !silent || draft != store.stationProfile {
            store.saveStationProfile(draft, silent: silent)
        }
    }
}
