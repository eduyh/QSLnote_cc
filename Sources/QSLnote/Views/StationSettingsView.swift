import SwiftUI
import AppKit
import QSLnoteCore
import QSLnoteShared

public struct StationSettingsView: View {
    @Bindable var store: LogbookStore
    @ViewState private var draft: StationProfile = StationProfile()
    @ViewState private var powerText: String = ""
    @ViewState private var isPresentingJCCEditor: Bool = false
    @ViewState private var isPresentingPresetEditor: Bool = false
    @ViewState private var isPresentingBandPlanEditor: Bool = false

    // Callsign lookup credentials (stored securely in Keychain, never SQLite/JSON)
    @ViewState private var qrzPasswordInput: String = ""
    @ViewState private var hamQTHPasswordInput: String = ""
    @ViewState private var hasQRZPassword: Bool = false
    @ViewState private var hasHamQTHPassword: Bool = false
    @ViewState private var qrzTestMessage: String?
    @ViewState private var hamQTHTestMessage: String?
    @ViewState private var isTestingQRZ: Bool = false
    @ViewState private var isTestingHamQTH: Bool = false
    @ViewState private var wsjtxPortText: String = "2237"

    public init(store: LogbookStore) {
        self.store = store
    }

    public var body: some View {
        Form {
            Section("表示・視認性") {
                Picker("表示文字サイズ", selection: $store.uiTextSize) {
                    ForEach(UITextSize.allCases) { size in
                        Text(size.displayName).tag(size)
                    }
                }
                .pickerStyle(.segmented)
                Text("ツールバーの A− / A＋ または ⌘+ / ⌘-（標準に戻す: ⌘0）でも切り替えできます。QSLカード印刷の物理サイズには影響しません。")
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("自局プロフィール (新規QSO・QSLカードに反映)") {
                TextField("自局コールサイン", text: uppercasedBinding($draft.myCallsign))
                    .appFont(.body, weight: .bold, design: .monospaced)
                TextField("オペレーター名", text: $draft.operatorName)
                TextField("常置場所 / QTH", text: $draft.myQth)
                TextField("JCC / JCG (数字のみ可)", text: $draft.myJccJcg)
                TextField("グリッドロケーター", text: uppercasedBinding($draft.myGridSquare))
                    .appFont(.body, design: .monospaced)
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
                    .appFont(.body, design: .monospaced)
                TextField("デフォルトSOTA (山岳移動時)", text: uppercasedBinding($draft.defaultSotaRef))
                    .appFont(.body, design: .monospaced)
                TextField("QSLカード標準メッセージ", text: $draft.defaultQslMessage)
            }

            Section("JCC / JCG マスターリスト (現在地自動判定)") {
                let _ = store.jarlJCCUpdateService.datasetVersion
                let counts = JCCJCGResolver.builtInCounts
                LabeledContent(store.jarlJCCUpdateService.isUsingDownloaded ? "取得済JARLデータ" : "内蔵JARLデータ") {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("市/特別区 \(counts.cities) ・ 政令区 \(counts.wards) ・ 郡 \(counts.guns) ・ 町村 \(counts.towns)")
                            .appFont(.caption)
                            .foregroundStyle(.secondary)
                        if store.jarlJCCUpdateService.isUsingDownloaded, let dt = store.jarlJCCUpdateService.updatedAt {
                            Text("最終更新: \(RadioHelpers.formatDateTime(dt, timezone: draft.displayTimezone))")
                                .appFont(.caption2)
                                .foregroundStyle(.blue)
                        }
                    }
                }
                LabeledContent("カスタム上書き / 追加") {
                    Text("\(store.jccJcgOverrides.count) 件")
                        .appFont(.caption, monospacedDigit: true)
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
                    Text(err).appFont(.caption2).foregroundStyle(.red)
                } else if let msg = store.jarlJCCUpdateService.statusMessage {
                    Text(msg).appFont(.caption2).foregroundStyle(.green)
                }
            }

            Section("運用プリセット (固定局・移動運用)") {
                LabeledContent("登録済みプリセット") {
                    Text("\(store.stationPresets.count) 件")
                        .appFont(.caption, monospacedDigit: true)
                        .foregroundStyle(store.stationPresets.isEmpty ? Color.secondary : Color.blue)
                }
                Button("運用プリセットを管理...") {
                    isPresentingPresetEditor = true
                }
            }

            Section("バンドプラン（日本国内・更新対応）") {
                LabeledContent("現在のバンドプラン") {
                    Text(store.customBands.isEmpty ? "内蔵デフォルト (\(RadioHelpers.bands.count)バンド)" : "カスタム (\(store.customBands.count)バンド)")
                        .appFont(.caption)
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
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("表示設定") {
                Picker("ログ画面の標準タイムゾーン", selection: $draft.displayTimezone) {
                    ForEach(DisplayTimezone.allCases) { tz in
                        Text(tz.displayName).tag(tz)
                    }
                }
                Text("※ ADIFファイルの入出力は国際標準に従い常にUTCへ自動変換されます。")
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("コールサイン照会・自動補完") {
                Toggle("コールサイン入力確定時に自動でオンライン照会する", isOn: $draft.lookupSettings.autoLookupOnCallsignCommit)
                Toggle("ログ入力に「QRZを開く」ボタンを表示する", isOn: $draft.lookupSettings.showQRZWebButton)

                Picker("オンライン照会の優先順位", selection: priorityPresetBinding) {
                    Text("QRZ → HamQTH → 総務省API").tag(0)
                    Text("HamQTH → QRZ → 総務省API").tag(1)
                    Text("総務省API → QRZ → HamQTH").tag(2)
                }

                Divider()

                // QRZ.com XML API
                Toggle("QRZ.com XML API を有効にする（有料契約向け）", isOn: $draft.lookupSettings.enableQRZLookup)
                if draft.lookupSettings.enableQRZLookup || !draft.lookupSettings.qrzUsername.isEmpty || hasQRZPassword {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            TextField("QRZ ユーザー名 (コールサイン)", text: $draft.lookupSettings.qrzUsername)
                                .textFieldStyle(.roundedBorder)
                                .onChange(of: draft.lookupSettings.qrzUsername) { _, _ in
                                    refreshKeychainStatus()
                                }
                            SecureField(hasQRZPassword ? "保存済 (変更時のみ入力)" : "QRZ パスワード", text: $qrzPasswordInput)
                                .textFieldStyle(.roundedBorder)
                        }
                        HStack(spacing: 8) {
                            if hasQRZPassword {
                                Label("Keychain保存済", systemImage: "lock.fill")
                                    .appFont(.caption2, weight: .bold)
                                    .foregroundStyle(.green)
                            }
                            Button("Keychainに保存") {
                                saveKeychainPassword(qrzPasswordInput, account: draft.lookupSettings.qrzUsername, service: .qrz)
                            }
                            .controlSize(.small)
                            .disabled(draft.lookupSettings.qrzUsername.trimmingCharacters(in: .whitespaces).isEmpty || qrzPasswordInput.isEmpty)

                            if hasQRZPassword {
                                Button("削除", role: .destructive) {
                                    KeychainCredentialStore.deletePassword(account: draft.lookupSettings.qrzUsername, service: .qrz)
                                    hasQRZPassword = false
                                    qrzPasswordInput = ""
                                    store.callsignLookupService.clearSessionCache()
                                    qrzTestMessage = "Keychainから削除しました。"
                                }
                                .controlSize(.small)
                            }

                            Button("接続テスト") {
                                testLookupProvider(.qrz)
                            }
                            .controlSize(.small)
                            .disabled(isTestingQRZ || draft.lookupSettings.qrzUsername.trimmingCharacters(in: .whitespaces).isEmpty || (qrzPasswordInput.isEmpty && !hasQRZPassword))

                            if isTestingQRZ {
                                ProgressView().controlSize(.mini)
                            }
                            if let msg = qrzTestMessage {
                                Text(msg)
                                    .appFont(.caption2)
                                    .foregroundStyle(msg.contains("成功") ? .green : .orange)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .padding(.leading, 18)
                }

                Divider()

                // HamQTH XML API
                Toggle("HamQTH XML API を有効にする（無料アカウント）", isOn: $draft.lookupSettings.enableHamQTHLookup)
                if draft.lookupSettings.enableHamQTHLookup || !draft.lookupSettings.hamQTHUsername.isEmpty || hasHamQTHPassword {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            TextField("HamQTH ユーザー名 (コールサイン)", text: $draft.lookupSettings.hamQTHUsername)
                                .textFieldStyle(.roundedBorder)
                                .onChange(of: draft.lookupSettings.hamQTHUsername) { _, _ in
                                    refreshKeychainStatus()
                                }
                            SecureField(hasHamQTHPassword ? "保存済 (変更時のみ入力)" : "HamQTH パスワード", text: $hamQTHPasswordInput)
                                .textFieldStyle(.roundedBorder)
                        }
                        HStack(spacing: 8) {
                            if hasHamQTHPassword {
                                Label("Keychain保存済", systemImage: "lock.fill")
                                    .appFont(.caption2, weight: .bold)
                                    .foregroundStyle(.green)
                            }
                            Button("Keychainに保存") {
                                saveKeychainPassword(hamQTHPasswordInput, account: draft.lookupSettings.hamQTHUsername, service: .hamQTH)
                            }
                            .controlSize(.small)
                            .disabled(draft.lookupSettings.hamQTHUsername.trimmingCharacters(in: .whitespaces).isEmpty || hamQTHPasswordInput.isEmpty)

                            if hasHamQTHPassword {
                                Button("削除", role: .destructive) {
                                    KeychainCredentialStore.deletePassword(account: draft.lookupSettings.hamQTHUsername, service: .hamQTH)
                                    hasHamQTHPassword = false
                                    hamQTHPasswordInput = ""
                                    store.callsignLookupService.clearSessionCache()
                                    hamQTHTestMessage = "Keychainから削除しました。"
                                }
                                .controlSize(.small)
                            }

                            Button("接続テスト") {
                                testLookupProvider(.hamQTH)
                            }
                            .controlSize(.small)
                            .disabled(isTestingHamQTH || draft.lookupSettings.hamQTHUsername.trimmingCharacters(in: .whitespaces).isEmpty || (hamQTHPasswordInput.isEmpty && !hasHamQTHPassword))

                            if isTestingHamQTH {
                                ProgressView().controlSize(.mini)
                            }
                            if let msg = hamQTHTestMessage {
                                Text(msg)
                                    .appFont(.caption2)
                                    .foregroundStyle(msg.contains("成功") ? .green : .orange)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .padding(.leading, 18)
                }

                Divider()

                // MIC Japan Web-API
                Toggle("総務省 無線局等情報検索 Web-API を有効にする（国内局・無料）", isOn: $draft.lookupSettings.enableMICJapanLookup)
                if draft.lookupSettings.enableMICJapanLookup {
                    Toggle("移動運用 (/1, /P 等) は常置場所を自動入力せず参考表示のみにする", isOn: $draft.lookupSettings.skipMICForPortableCallsigns)
                        .appFont(.caption)
                        .padding(.leading, 18)
                }

                Divider()

                // Offline caches & badges
                Toggle("LoTW ユーザーバッジ表示（最終アップロード月）", isOn: $draft.lookupSettings.enableLoTWUserBadge)
                Toggle("eQSL AG バッジ表示", isOn: $draft.lookupSettings.enableEQSLMemberBadge)
                Toggle("バッジ結果に応じて電子QSL初期値を自動調整", isOn: $draft.lookupSettings.autoAdjustQSLStatusFromBadges)
                Toggle("cty.dat で DXCC / 大陸 / ゾーンを自動補完", isOn: $draft.lookupSettings.enableCTYAutoFill)

                let lookupSvc = store.callsignLookupService
                VStack(alignment: .leading, spacing: 6) {
                    Text("キャッシュ: LoTW \(lookupSvc.lotwCount)件 (\(formatCacheDate(lookupSvc.lotwUpdatedAt))) ・ eQSL \(lookupSvc.eqslCount)件 (\(formatCacheDate(lookupSvc.eqslUpdatedAt))) ・ cty.dat \(lookupSvc.ctyEntityCount)件 (\(lookupSvc.isUsingDownloadedCTY ? formatCacheDate(lookupSvc.ctyUpdatedAt) : "内蔵"))")
                        .appFont(.caption2, monospacedDigit: true)
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        Button {
                            Task { await lookupSvc.refreshAllReferenceCaches() }
                        } label: {
                            if lookupSvc.isUpdatingCaches {
                                HStack(spacing: 4) {
                                    ProgressView().controlSize(.mini)
                                    Text("更新中...")
                                }
                            } else {
                                Label("公式リスト一括更新", systemImage: "arrow.clockwise")
                            }
                        }
                        .controlSize(.small)
                        .disabled(lookupSvc.isUpdatingCaches)

                        Menu("個別更新") {
                            Button("LoTW のみ更新") { Task { await lookupSvc.refreshLoTWCache() } }
                            Button("eQSL のみ更新") { Task { await lookupSvc.refreshEQSLCache() } }
                            Button("cty.dat のみ更新") { Task { await lookupSvc.refreshCTYCache() } }
                        }
                        .menuStyle(.borderlessButton)
                        .frame(width: 82)
                        .disabled(lookupSvc.isUpdatingCaches)

                        if let err = lookupSvc.cacheErrorMessage {
                            Text(err).appFont(.caption2).foregroundStyle(.red).lineLimit(1)
                        } else if let msg = lookupSvc.cacheStatusMessage {
                            Text(msg).appFont(.caption2).foregroundStyle(.green).lineLimit(1)
                        }
                    }
                }

                Text("※ QRZ / HamQTH のパスワードは macOS Keychain に暗号化保存され、SQLite や Git には一切含まれません。")
                    .appFont(.caption2)
                    .foregroundStyle(.secondary)
            }

            Section("WSJT-X / JTDX リアルタイム連携 (UDP)") {
                Toggle("UDPログ自動受信を有効にする", isOn: $draft.wsjtxSettings.enabled)

                HStack(spacing: 12) {
                    Text("受信ポート (UDP)")
                    TextField("2237", text: $wsjtxPortText)
                        .appFont(.body, design: .monospaced)
                        .frame(width: 90)
                }

                Toggle("LAN内の他PCからの受信も許可 (0.0.0.0)", isOn: $draft.wsjtxSettings.bindAllInterfaces)
                Toggle("空欄の自局情報（QTH / JCC / リグ等）を自局設定から補完", isOn: $draft.wsjtxSettings.autoFillFromProfile)
                Toggle("受信QSOにデフォルトのQSL予定フラグを適用", isOn: $draft.wsjtxSettings.applyDefaultQSLFlags)

                LabeledContent("状態") {
                    VStack(alignment: .trailing, spacing: 2) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(store.wsjtxService.isListening ? Color.green : Color.secondary.opacity(0.4))
                                .frame(width: 8, height: 8)
                            Text(store.wsjtxService.isListening
                                 ? "UDP \(store.wsjtxService.listeningPort) 受信待機中"
                                 : "停止中")
                                .appFont(.caption, weight: .bold)
                        }
                        if let client = store.wsjtxService.lastClientName {
                            Text("接続元: \(client)")
                                .appFont(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        if let st = store.wsjtxService.latestStatus, st.dialFrequencyHz > 0 {
                            Text(String(format: "受信中: %.3f MHz / %@", st.frequencyMHz, st.mode))
                                .appFont(.caption2, design: .monospaced)
                                .foregroundStyle(.blue)
                        }
                        if store.wsjtxService.receivedQSOCount > 0 {
                            Text("自動記録: \(store.wsjtxService.receivedQSOCount) 件（最新: \(store.wsjtxService.lastLoggedSummary ?? "")）")
                                .appFont(.caption2)
                                .foregroundStyle(.green)
                        }
                        if let err = store.wsjtxService.lastError {
                            Text(err)
                                .appFont(.caption2)
                                .foregroundStyle(.red)
                        }
                    }
                }

                Text("WSJT-X の「設定 ＞ レポート ＞ UDPサーバ」に 127.0.0.1 / ポート 2237 を設定して保存すると、交信完了と同時に QSLnote へ自動記録されます（Type 5 / Type 12 ADIF 両対応・重複自動統合）。")
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Text("※ 入力内容はこの画面を離れると自動保存され、新規ログ入力にも即座に反映されます。")
                        .appFont(.caption)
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
                        .appFont(.caption, design: .monospaced)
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
                                .appFont(.caption)
                                .foregroundStyle(report.hasIssues ? .orange : .secondary)
                        }
                    }
                    LabeledContent("最終チェック") {
                        Text(RadioHelpers.formatDateTime(report.checkedAt, timezone: draft.displayTimezone))
                            .appFont(.caption, monospacedDigit: true)
                            .foregroundStyle(.secondary)
                    }
                }
                Text("自局設定・交信ログ・カード背景画像は ~/Library/Application Support/QSLnote/ に分離保存されるため、Gitリポジトリには含まれません。")
                    .appFont(.caption)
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
                .appTextScaling(store.uiTextSize)
        }
        .sheet(isPresented: $isPresentingPresetEditor) {
            StationPresetEditorSheet(store: store)
                .appTextScaling(store.uiTextSize)
        }
        .sheet(isPresented: $isPresentingBandPlanEditor) {
            BandPlanEditorSheet(store: store)
                .appTextScaling(store.uiTextSize)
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
            wsjtxPortText = "\(draft.wsjtxSettings.udpPort)"
            refreshKeychainStatus()
            store.callsignLookupService.loadLocalCachesIfNeeded()
        }
        .onDisappear {
            persistDraft(silent: true)
        }
    }

    private var priorityPresetBinding: Binding<Int> {
        Binding(
            get: {
                switch draft.lookupSettings.lookupPriority.first {
                case .hamQTH: return 1
                case .micJapan: return 2
                default: return 0
                }
            },
            set: { idx in
                switch idx {
                case 1: draft.lookupSettings.lookupPriority = [.hamQTH, .qrz, .micJapan]
                case 2: draft.lookupSettings.lookupPriority = [.micJapan, .qrz, .hamQTH]
                default: draft.lookupSettings.lookupPriority = [.qrz, .hamQTH, .micJapan]
                }
            }
        )
    }

    private func refreshKeychainStatus() {
        hasQRZPassword = KeychainCredentialStore.hasPassword(account: draft.lookupSettings.qrzUsername, service: .qrz)
        hasHamQTHPassword = KeychainCredentialStore.hasPassword(account: draft.lookupSettings.hamQTHUsername, service: .hamQTH)
    }

    private func saveKeychainPassword(_ password: String, account: String, service: KeychainCredentialAccount) {
        do {
            try KeychainCredentialStore.savePassword(password, account: account, service: service)
            store.callsignLookupService.clearSessionCache()
            if service == .qrz {
                qrzPasswordInput = ""
                hasQRZPassword = true
                qrzTestMessage = "Keychainに保存しました。"
            } else {
                hamQTHPasswordInput = ""
                hasHamQTHPassword = true
                hamQTHTestMessage = "Keychainに保存しました。"
            }
        } catch {
            if service == .qrz {
                qrzTestMessage = error.localizedDescription
            } else {
                hamQTHTestMessage = error.localizedDescription
            }
        }
    }

    private func testLookupProvider(_ provider: CallsignLookupProvider) {
        let user = (provider == .qrz ? draft.lookupSettings.qrzUsername : draft.lookupSettings.hamQTHUsername)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let typedPassword = provider == .qrz ? qrzPasswordInput : hamQTHPasswordInput
        let service: KeychainCredentialAccount = provider == .qrz ? .qrz : .hamQTH
        let password = !typedPassword.isEmpty ? typedPassword : (KeychainCredentialStore.loadPassword(account: user, service: service) ?? "")

        if provider == .qrz {
            isTestingQRZ = true
            qrzTestMessage = nil
        } else {
            isTestingHamQTH = true
            hamQTHTestMessage = nil
        }

        Task { @MainActor in
            let res = await store.callsignLookupService.testConnection(provider: provider, username: user, password: password)
            if provider == .qrz {
                isTestingQRZ = false
                switch res {
                case .success(let msg): qrzTestMessage = msg
                case .failure(let err): qrzTestMessage = err.localizedDescription
                }
            } else {
                isTestingHamQTH = false
                switch res {
                case .success(let msg): hamQTHTestMessage = msg
                case .failure(let err): hamQTHTestMessage = err.localizedDescription
                }
            }
        }
    }

    private func formatCacheDate(_ date: Date?) -> String {
        guard let date else { return "未取得" }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = draft.displayTimezone.timeZone
        df.dateFormat = "yyyy-MM-dd"
        return df.string(from: date)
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
        if let parsedPort = Int(wsjtxPortText.trimmingCharacters(in: .whitespaces)),
           (1024...65535).contains(parsedPort) {
            draft.wsjtxSettings.udpPort = parsedPort
        } else {
            draft.wsjtxSettings.udpPort = 2237
            wsjtxPortText = "2237"
        }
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
