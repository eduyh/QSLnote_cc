import SwiftUI
import QSLnoteCore
import QSLnoteShared

struct IOSSettingsView: View {
    @Bindable var store: IOSLogbookStore
    @State private var draft: StationProfile = StationProfile()
    @State private var powerText: String = ""
    @State private var backupURL: URL?

    // Keychain password inputs
    @State private var qrzPasswordInput: String = ""
    @State private var hamQTHPasswordInput: String = ""
    @State private var hasQRZPassword: Bool = false
    @State private var hasHamQTHPassword: Bool = false
    @State private var qrzTestMessage: String?
    @State private var hamQTHTestMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                if let info = store.signingInfo {
                    Section("アプリ署名（無料7日更新）") {
                        HStack {
                            Image(systemName: info.isExpiringSoon ? "exclamationmark.triangle.fill" : "checkmark.shield.fill")
                                .foregroundStyle(info.isExpiringSoon ? .orange : .green)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(info.daysRemaining <= 0
                                     ? "署名期限切れ"
                                     : "残り \(info.daysRemaining) 日（\(info.isEstimated ? "推定" : "実測")）")
                                    .appFont(.callout, weight: .bold)
                                Text("期限: \(RadioHelpers.formatDateOnly(info.expirationDate, timezone: draft.displayTimezone))")
                                    .appFont(.caption, design: .monospaced)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Text("7日ごとに Mac の Xcode からアプリを削除せず上書き再ビルド（⌘R）すると、ログを保持したまま延長できます。")
                            .appFont(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("表示文字サイズ") {
                    Picker("文字サイズ", selection: $store.uiTextSize) {
                        ForEach(UITextSize.allCases) { size in
                            Text(size.displayName).tag(size)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("自局プロフィール") {
                    TextField("自局コールサイン", text: uppercased($draft.myCallsign))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .appFont(.body, weight: .bold, design: .monospaced)
                    TextField("オペレーター名", text: $draft.operatorName)
                    TextField("常置場所 / QTH", text: $draft.myQth)
                    TextField("JCC / JCG", text: $draft.myJccJcg)
                    TextField("グリッドロケーター", text: uppercased($draft.myGridSquare))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    Picker("表示タイムゾーン", selection: $draft.displayTimezone) {
                        ForEach(DisplayTimezone.allCases) { tz in
                            Text(tz.displayName).tag(tz)
                        }
                    }
                }

                Section("デフォルト運用設備・QSL") {
                    Picker("バンド", selection: $draft.defaultBand) {
                        ForEach(store.effectiveBands, id: \.name) { def in
                            Text(def.menuLabel).tag(def.name)
                        }
                    }
                    Picker("モード", selection: $draft.defaultMode) {
                        ForEach(RadioHelpers.commonModes, id: \.self) { m in
                            Text(m).tag(m)
                        }
                    }
                    TextField("リグ", text: $draft.defaultRig)
                    TextField("アンテナ", text: $draft.defaultAntenna)
                    TextField("出力 (W)", text: $powerText)
                        .keyboardType(.decimalPad)
                    TextField("標準POTA", text: uppercased($draft.defaultPotaRef))
                    TextField("標準SOTA", text: uppercased($draft.defaultSotaRef))
                    TextField("QSLカード標準メッセージ", text: $draft.defaultQslMessage)
                }

                Section("管理") {
                    NavigationLink("運用プリセット管理 (\(store.stationPresets.count))") {
                        IOSPresetManagerView(store: store)
                    }
                    NavigationLink("JCC / JCG リスト・JARL更新") {
                        IOSJCCManagerView(store: store)
                    }
                }

                Section("コールサイン照会・自動補完") {
                    Toggle("QRZ.com Webボタンを表示", isOn: $draft.lookupSettings.showQRZWebButton)
                    Toggle("総務省 無線局免許検索 (JA)", isOn: $draft.lookupSettings.enableMICJapanLookup)
                    Toggle("移動局 (/1等) は総務省照会をスキップ", isOn: $draft.lookupSettings.skipMICForPortableCallsigns)
                    Toggle("LoTW ユーザーバッジ", isOn: $draft.lookupSettings.enableLoTWUserBadge)
                    Toggle("eQSL AG メンバーバッジ", isOn: $draft.lookupSettings.enableEQSLMemberBadge)
                    Toggle("cty.dat オフラインDXCC/Zone補完", isOn: $draft.lookupSettings.enableCTYAutoFill)

                    Toggle("QRZ XML API", isOn: $draft.lookupSettings.enableQRZLookup)
                    if draft.lookupSettings.enableQRZLookup {
                        TextField("QRZ ユーザー名", text: $draft.lookupSettings.qrzUsername)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField(hasQRZPassword ? "保存済み（変更する場合のみ入力）" : "QRZ パスワード", text: $qrzPasswordInput)
                        HStack {
                            Button("Keychain保存") {
                                savePassword(qrzPasswordInput, account: draft.lookupSettings.qrzUsername, service: .qrz)
                                qrzPasswordInput = ""
                                hasQRZPassword = KeychainCredentialStore.hasPassword(account: draft.lookupSettings.qrzUsername, service: .qrz)
                            }
                            .disabled(qrzPasswordInput.isEmpty || draft.lookupSettings.qrzUsername.isEmpty)
                            Spacer()
                            Button("接続テスト") {
                                testProvider(.qrz, username: draft.lookupSettings.qrzUsername)
                            }
                            .disabled(!hasQRZPassword)
                        }
                        if let msg = qrzTestMessage {
                            Text(msg).appFont(.caption).foregroundStyle(.secondary)
                        }
                    }

                    Toggle("HamQTH XML API", isOn: $draft.lookupSettings.enableHamQTHLookup)
                    if draft.lookupSettings.enableHamQTHLookup {
                        TextField("HamQTH ユーザー名", text: $draft.lookupSettings.hamQTHUsername)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField(hasHamQTHPassword ? "保存済み（変更する場合のみ入力）" : "HamQTH パスワード", text: $hamQTHPasswordInput)
                        HStack {
                            Button("Keychain保存") {
                                savePassword(hamQTHPasswordInput, account: draft.lookupSettings.hamQTHUsername, service: .hamQTH)
                                hamQTHPasswordInput = ""
                                hasHamQTHPassword = KeychainCredentialStore.hasPassword(account: draft.lookupSettings.hamQTHUsername, service: .hamQTH)
                            }
                            .disabled(hamQTHPasswordInput.isEmpty || draft.lookupSettings.hamQTHUsername.isEmpty)
                            Spacer()
                            Button("接続テスト") {
                                testProvider(.hamQTH, username: draft.lookupSettings.hamQTHUsername)
                            }
                            .disabled(!hasHamQTHPassword)
                        }
                        if let msg = hamQTHTestMessage {
                            Text(msg).appFont(.caption).foregroundStyle(.secondary)
                        }
                    }

                    Button {
                        Task { await store.callsignLookupService.refreshAllReferenceCaches() }
                    } label: {
                        if store.callsignLookupService.isUpdatingCaches {
                            ProgressView()
                        } else {
                            Label("LoTW / eQSL / cty.dat キャッシュ更新", systemImage: "arrow.clockwise")
                        }
                    }
                    .disabled(store.callsignLookupService.isUpdatingCaches)
                }

                Section("データベース管理") {
                    Button("整合性チェックを実行") {
                        store.runFullIntegrityCheck()
                    }
                    Button("SQLiteバックアップを作成") {
                        backupURL = store.prepareSQLiteBackupURL()
                    }
                    if let url = backupURL {
                        ShareLink(item: url) {
                            Label("バックアップを保存・共有", systemImage: "square.and.arrow.up")
                        }
                    }
                    Button("サンプル交信ログを追加") {
                        store.loadSampleData()
                    }
                }
            }
            .navigationTitle("自局設定")
            .iosKeyboardDismissible()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        draft.defaultPowerWatts = Double(powerText.trimmingCharacters(in: .whitespaces))
                        draft.myJccJcg = RadioHelpers.normalizeJCCJCG(draft.myJccJcg)
                        store.saveStationProfile(draft)
                    }
                }
            }
            .onAppear {
                draft = store.stationProfile
                powerText = draft.defaultPowerWatts.map { $0.rounded() == $0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? ""
                hasQRZPassword = KeychainCredentialStore.hasPassword(account: draft.lookupSettings.qrzUsername, service: .qrz)
                hasHamQTHPassword = KeychainCredentialStore.hasPassword(account: draft.lookupSettings.hamQTHUsername, service: .hamQTH)
            }
        }
    }

    private func uppercased(_ b: Binding<String>) -> Binding<String> {
        Binding(get: { b.wrappedValue }, set: { b.wrappedValue = $0.uppercased() })
    }

    private func savePassword(_ pw: String, account: String, service: KeychainCredentialAccount) {
        do {
            try KeychainCredentialStore.savePassword(pw, account: account, service: service)
            store.showStatus("パスワードを Keychain に保存しました。")
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }

    private func testProvider(_ provider: CallsignLookupProvider, username: String) {
        let service: KeychainCredentialAccount = (provider == .qrz) ? .qrz : .hamQTH
        guard let pw = KeychainCredentialStore.loadPassword(account: username, service: service) else {
            return
        }
        Task { @MainActor in
            let res = await store.callsignLookupService.testConnection(provider: provider, username: username, password: pw)
            switch res {
            case .success(let msg):
                if provider == .qrz { qrzTestMessage = "✓ \(msg)" } else { hamQTHTestMessage = "✓ \(msg)" }
            case .failure(let err):
                if provider == .qrz { qrzTestMessage = "✗ \(err.localizedDescription)" } else { hamQTHTestMessage = "✗ \(err.localizedDescription)" }
            }
        }
    }
}

private struct IOSPresetManagerView: View {
    @Bindable var store: IOSLogbookStore
    @State private var newName: String = ""

    var body: some View {
        List {
            Section("新規追加") {
                HStack {
                    TextField("プリセット名", text: $newName)
                    Button("追加") {
                        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !name.isEmpty else { return }
                        var list = store.stationPresets
                        list.append(StationPreset(
                            name: name,
                            myCallsign: store.stationProfile.myCallsign,
                            myGridSquare: store.stationProfile.myGridSquare,
                            myQth: store.stationProfile.myQth,
                            myJccJcg: store.stationProfile.myJccJcg,
                            rig: store.stationProfile.defaultRig,
                            antenna: store.stationProfile.defaultAntenna,
                            powerWatts: store.stationProfile.defaultPowerWatts,
                            defaultBand: store.stationProfile.defaultBand,
                            defaultMode: store.stationProfile.defaultMode
                        ))
                        store.saveStationPresets(list)
                        newName = ""
                    }
                    .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }

            Section("登録済み（長押しで並べ替え可）") {
                ForEach(store.stationPresets) { preset in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(preset.name).appFont(.callout, weight: .bold)
                        Text([preset.myCallsign, preset.myGridSquare, preset.myQth, preset.defaultBand, preset.defaultMode]
                            .filter { !$0.isEmpty }
                            .joined(separator: " / "))
                            .appFont(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .onMove { from, to in
                    var list = store.stationPresets
                    list.move(fromOffsets: from, toOffset: to)
                    store.saveStationPresets(list)
                }
                .onDelete { offsets in
                    var list = store.stationPresets
                    list.remove(atOffsets: offsets)
                    store.saveStationPresets(list)
                }
            }
        }
        .navigationTitle("運用プリセット")
        .iosKeyboardDismissible()
        .toolbar {
            EditButton()
        }
    }
}

private struct IOSJCCManagerView: View {
    @Bindable var store: IOSLogbookStore
    @State private var newAreaName: String = ""
    @State private var newCode: String = ""

    var body: some View {
        let counts = JCCJCGResolver.builtInCounts
        List {
            Section("JARL マスターデータ") {
                Text("市/特別区 \(counts.cities) ・ 政令区 \(counts.wards) ・ 郡 \(counts.guns) ・ 町村 \(counts.towns)")
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
                Button {
                    Task { await store.jarlJCCUpdateService.refreshFromJARL() }
                } label: {
                    if store.jarlJCCUpdateService.isUpdating {
                        ProgressView()
                    } else {
                        Label("JARL公式から最新リストを取得", systemImage: "arrow.clockwise")
                    }
                }
                .disabled(store.jarlJCCUpdateService.isUpdating)

                if store.jarlJCCUpdateService.isUsingDownloaded {
                    Button("内蔵データに戻す", role: .destructive) {
                        store.jarlJCCUpdateService.resetToBuiltIn()
                    }
                }
            }

            Section("カスタム上書き追加") {
                TextField("自治体名（例: ○○市）", text: $newAreaName)
                TextField("コード（例: JCC 1001）", text: $newCode)
                Button("追加") {
                    let area = newAreaName.trimmingCharacters(in: .whitespacesAndNewlines)
                    let code = RadioHelpers.normalizeJCCJCG(newCode)
                    guard !area.isEmpty, !code.isEmpty else { return }
                    var list = store.jccJcgOverrides
                    let kind: JCCJCGEntryKind = code.hasPrefix("JCG") ? .jcg : .jcc
                    list.append(JCCJCGOverride(areaName: area, kind: kind, code: code))
                    store.saveJCCJCGOverrides(list)
                    newAreaName = ""
                    newCode = ""
                }
            }

            if !store.jccJcgOverrides.isEmpty {
                Section("カスタム登録一覧") {
                    ForEach(store.jccJcgOverrides) { item in
                        HStack {
                            Text(item.code).appFont(.callout, weight: .bold, design: .monospaced)
                            Text(item.areaName).appFont(.callout)
                        }
                    }
                    .onDelete { offsets in
                        var list = store.jccJcgOverrides
                        list.remove(atOffsets: offsets)
                        store.saveJCCJCGOverrides(list)
                    }
                }
            }
        }
        .navigationTitle("JCC / JCG 管理")
        .iosKeyboardDismissible()
    }
}
