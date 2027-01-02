import SwiftUI
import QSLnoteCore
import QSLnoteShared

struct IOSQSOEntryView: View {
    @Bindable var store: IOSLogbookStore

    @State private var editingID: UUID?
    @State private var isMyStationExpanded: Bool = false
    @State private var isAwardsExpanded: Bool = false
    @State private var isPresentingCheatSheet: Bool = false
    @State private var isPresentingCWDecoder: Bool = false
    @State private var isPresentingSavePreset: Bool = false
    @State private var newPresetName: String = ""

    // My station fields
    @State private var myCallsign: String = ""
    @State private var myGridSquare: String = ""
    @State private var myQth: String = ""
    @State private var myJccJcg: String = ""
    @State private var myRig: String = ""
    @State private var myAntenna: String = ""
    @State private var myPotaRef: String = ""
    @State private var mySotaRef: String = ""
    @State private var powerText: String = ""

    // Partner & QSO fields
    @State private var callsign: String = ""
    @State private var qsoDateTime: Date = Date()
    @State private var useUTC: Bool = false
    @State private var frequencyText: String = ""
    @State private var band: String = "70cm"
    @State private var mode: String = "FM"
    @State private var rstSent: String = "59"
    @State private var rstRcvd: String = "59"
    @State private var operatorName: String = ""
    @State private var qth: String = ""
    @State private var jccJcg: String = ""
    @State private var gridSquare: String = ""
    @State private var theirRig: String = ""

    // Awards / DX / contest
    @State private var theirPotaRef: String = ""
    @State private var sotaRef: String = ""
    @State private var satName: String = ""
    @State private var contestId: String = ""
    @State private var stxString: String = ""
    @State private var srxString: String = ""
    @State private var otherAward: String = ""
    @State private var country: String = ""
    @State private var dxcc: String = ""
    @State private var continent: String = ""
    @State private var ituZone: String = ""
    @State private var cqZone: String = ""
    @State private var iota: String = ""
    @State private var stateCode: String = ""
    @State private var qslVia: String = ""
    @State private var qslMessage: String = ""
    @State private var remarks: String = ""

    // QSL statuses
    @State private var paperQslMethod: PaperQSLMethod = .bureau
    @State private var paperQslStatus: QSLSendStatus = .queued
    @State private var paperQslRcvdStatus: QSLReceiveStatus = .pending
    @State private var eqslStatus: QSLSendStatus = .queued
    @State private var eqslRcvdStatus: QSLReceiveStatus = .pending
    @State private var lotwStatus: QSLSendStatus = .queued
    @State private var lotwRcvdStatus: QSLReceiveStatus = .pending
    @State private var customEqslStatus: QSLSendStatus = .none
    @State private var customEqslRcvdStatus: QSLReceiveStatus = .none

    // Services & state
    @State private var didInitialize: Bool = false
    @State private var isFetchingLocation: Bool = false
    @State private var isLookingUpCallsign: Bool = false
    @State private var currentLocationService = CurrentLocationService()
    @State private var locationLookupService = LocationLookupService()
    @State private var myLocationState = LocationAutoFillState()
    @State private var cwService = CWDecoderAudioService()
    @State private var formWarning: String?

    private var activeTimezone: DisplayTimezone {
        useUTC ? .utc : .jst
    }

    private var matchedPreviousQSOs: [QSORecord] {
        guard editingID == nil else { return [] }
        return store.previousQSOs(forCallsign: callsign)
    }

    private var recentQSOs: [QSORecord] {
        Array(store.qsos.prefix(5))
    }

    var body: some View {
        NavigationStack {
            Form {
                if let info = store.signingInfo, info.isExpiringSoon {
                    Section {
                        HStack(spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(info.daysRemaining <= 0
                                     ? "無料ビルドの署名期限が切れています"
                                     : "署名期限まであと \(info.daysRemaining) 日")
                                    .appFont(.callout, weight: .bold)
                                Text("お出かけ前に Mac の Xcode から上書き再ビルドしてください（ログは消えません）。")
                                    .appFont(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if editingID != nil {
                    Section {
                        HStack {
                            Label("過去の交信を編集中", systemImage: "pencil.circle.fill")
                                .foregroundStyle(.orange)
                                .appFont(.callout, weight: .bold)
                            Spacer()
                            Button("キャンセル") {
                                resetForNextQSO()
                            }
                            .controlSize(.small)
                        }
                    }
                }

                // My Station Section
                Section {
                    DisclosureGroup(isExpanded: $isMyStationExpanded) {
                        if !store.stationPresets.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(store.stationPresets) { preset in
                                        Button(preset.name) {
                                            applyPreset(preset)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                    }
                                }
                            }
                        }

                        HStack {
                            TextField("自局コールサイン", text: uppercasedBinding($myCallsign))
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .appFont(.body, weight: .bold, design: .monospaced)

                            Button {
                                fetchCurrentLocation()
                            } label: {
                                if isFetchingLocation {
                                    ProgressView()
                                } else {
                                    Label("現在地", systemImage: "location.fill")
                                }
                            }
                            .buttonStyle(.bordered)
                            .disabled(isFetchingLocation)
                        }

                        HStack {
                            TextField("自局GL (PM95VQ)", text: uppercasedBinding($myGridSquare))
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .appFont(.callout, design: .monospaced)
                                .onSubmit { resolveMyLocationFromGL() }
                            TextField("自局JCC/JCG", text: $myJccJcg)
                                .keyboardType(.asciiCapable)
                                .autocorrectionDisabled()
                                .appFont(.callout, design: .monospaced)
                                .onSubmit { resolveMyLocationFromJCC() }
                        }

                        TextField("自局QTH / 運用場所", text: $myQth)
                        HStack {
                            TextField("自局POTA", text: uppercasedBinding($myPotaRef))
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .appFont(.callout, design: .monospaced)
                            TextField("自局SOTA", text: uppercasedBinding($mySotaRef))
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .appFont(.callout, design: .monospaced)
                        }
                        HStack {
                            TextField("使用リグ", text: $myRig)
                            TextField("アンテナ", text: $myAntenna)
                        }
                        HStack {
                            TextField("出力 (W)", text: $powerText)
                                .keyboardType(.decimalPad)
                            Spacer()
                            Button("プリセット保存") {
                                newPresetName = myQth.isEmpty ? "移動運用" : myQth
                                isPresentingSavePreset = true
                            }
                            .controlSize(.small)
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(myCallsign.isEmpty ? "自局情報（未設定）" : "自局: \(myCallsign)")
                                    .appFont(.callout, weight: .bold, design: .monospaced)
                                Text([myGridSquare, myQth, myPotaRef, mySotaRef].filter { !$0.isEmpty }.joined(separator: " / "))
                                    .appFont(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                        }
                    }
                }

                // Partner Callsign & Core QSO Section
                Section("交信情報") {
                    HStack(spacing: 8) {
                        TextField("相手コールサイン", text: uppercasedBinding($callsign))
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .appFont(.title3, weight: .bold, design: .monospaced)

                        Button {
                            lookupPartnerCallsign()
                        } label: {
                            if isLookingUpCallsign {
                                ProgressView()
                            } else {
                                Text("照会")
                                    .appFont(.callout, weight: .bold)
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(callsign.trimmingCharacters(in: .whitespaces).isEmpty || isLookingUpCallsign)

                        if store.stationProfile.lookupSettings.showQRZWebButton,
                           let qrzURL = qrzWebURL(for: callsign) {
                            Link("QRZ", destination: qrzURL)
                                .buttonStyle(.bordered)
                                .appFont(.caption, weight: .bold)
                        }
                    }

                    if !matchedPreviousQSOs.isEmpty {
                        let bands = Array(Set(matchedPreviousQSOs.map(\.band))).sorted()
                        Text("既交信 \(matchedPreviousQSOs.count) 回 (\(bands.joined(separator: ", ")))")
                            .appFont(.caption, weight: .bold)
                            .foregroundStyle(.blue)
                    }

                    // Membership badges
                    let membership = store.callsignLookupService.membershipStatus(for: callsign)
                    if membership.lotwLastUpload != nil || membership.isEQSLAG {
                        HStack(spacing: 8) {
                            if let dt = membership.lotwLastUpload {
                                Text("LoTW (\(dt.prefix(7)))")
                                    .appFont(.caption2, weight: .bold)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Color.green.opacity(0.18), in: Capsule())
                                    .foregroundStyle(.green)
                            }
                            if membership.isEQSLAG {
                                Text("eQSL AG")
                                    .appFont(.caption2, weight: .bold)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Color.blue.opacity(0.18), in: Capsule())
                                    .foregroundStyle(.blue)
                            }
                        }
                    }

                    HStack {
                        DatePicker("日時", selection: $qsoDateTime)
                            .environment(\.timeZone, activeTimezone.timeZone)
                        Button("今") { qsoDateTime = Date() }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        Button(useUTC ? "UTC" : "JST") { useUTC.toggle() }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }

                    HStack {
                        TextField("周波数 (MHz)", text: $frequencyText)
                            .keyboardType(.decimalPad)
                            .appFont(.body, design: .monospaced)
                            .onChange(of: frequencyText) { _, val in
                                if let f = Double(val), let detected = RadioHelpers.band(forFrequencyMHz: f, bands: store.effectiveBands) {
                                    band = detected
                                }
                            }
                        Picker("バンド", selection: $band) {
                            ForEach(store.effectiveBands, id: \.name) { def in
                                Text(def.name).tag(def.name)
                            }
                        }
                        .labelsHidden()
                        Picker("モード", selection: $mode) {
                            ForEach(RadioHelpers.commonModes, id: \.self) { m in
                                Text(m).tag(m)
                            }
                        }
                        .labelsHidden()
                        .onChange(of: mode) { _, newMode in
                            if editingID == nil {
                                let def = RadioHelpers.defaultRST(forMode: newMode)
                                rstSent = def
                                rstRcvd = def
                            }
                        }
                    }

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("RST 送信").appFont(.caption2).foregroundStyle(.secondary)
                            TextField("59", text: $rstSent)
                                .keyboardType(.numbersAndPunctuation)
                                .appFont(.body, weight: .bold, design: .monospaced)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("RST 受信").appFont(.caption2).foregroundStyle(.secondary)
                            TextField("59", text: $rstRcvd)
                                .keyboardType(.numbersAndPunctuation)
                                .appFont(.body, weight: .bold, design: .monospaced)
                        }
                    }

                    HStack {
                        TextField("オペレーター名", text: $operatorName)
                        TextField("相手QTH", text: $qth)
                    }

                    HStack {
                        TextField("相手JCC/JCG", text: $jccJcg)
                            .keyboardType(.asciiCapable)
                            .appFont(.callout, design: .monospaced)
                        TextField("相手GL", text: uppercasedBinding($gridSquare))
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .appFont(.callout, design: .monospaced)
                    }

                    HStack {
                        TextField("相手POTA", text: uppercasedBinding($theirPotaRef))
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .appFont(.callout, design: .monospaced)
                        TextField("相手SOTA", text: uppercasedBinding($sotaRef))
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .appFont(.callout, design: .monospaced)
                    }

                    TextField("備考 / メモ", text: $remarks, axis: .vertical)
                        .lineLimit(1...3)
                }

                // QSL Section
                Section("QSL 予/送 ・ 未/受") {
                    qslRow(title: "紙QSL", send: $paperQslStatus, rcvd: $paperQslRcvdStatus)
                    Picker("紙送付方法", selection: $paperQslMethod) {
                        ForEach(PaperQSLMethod.allCases) { m in
                            Text(m.displayName).tag(m)
                        }
                    }
                    qslRow(title: "eQSL", send: $eqslStatus, rcvd: $eqslRcvdStatus)
                    qslRow(title: "LoTW", send: $lotwStatus, rcvd: $lotwRcvdStatus)
                    qslRow(title: "汎用電子", send: $customEqslStatus, rcvd: $customEqslRcvdStatus)
                }

                // Awards / Contest / DX Details
                Section {
                    DisclosureGroup("アワード・コンテスト・DX詳細", isExpanded: $isAwardsExpanded) {
                        TextField("相手リグ", text: $theirRig)
                        TextField("衛星 (SAT_NAME)", text: uppercasedBinding($satName))
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                        TextField("コンテスト名", text: $contestId)
                        HStack {
                            TextField("送信No (STX)", text: $stxString)
                            TextField("受信No (SRX)", text: $srxString)
                        }
                        TextField("その他アワード", text: $otherAward)
                        HStack {
                            TextField("国", text: $country)
                            TextField("DXCC", text: $dxcc)
                            TextField("大陸", text: uppercasedBinding($continent))
                        }
                        HStack {
                            TextField("ITU", text: $ituZone)
                            TextField("CQ", text: $cqZone)
                            TextField("IOTA", text: uppercasedBinding($iota))
                            TextField("STATE", text: uppercasedBinding($stateCode))
                        }
                        TextField("QSL Via", text: $qslVia)
                        TextField("QSL付記 (QSLMSG)", text: $qslMessage)
                    }
                }

                // Save Button
                Section {
                    if let warning = formWarning {
                        Text(warning)
                            .appFont(.caption)
                            .foregroundStyle(.orange)
                    }
                    Button {
                        saveQSO()
                    } label: {
                        HStack {
                            Spacer()
                            Image(systemName: editingID == nil ? "checkmark.circle.fill" : "square.and.arrow.down.fill")
                            Text(editingID == nil ? "交信を記録" : "変更を保存")
                                .appFont(.headline, weight: .bold)
                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(callsign.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                // Recent 5 QSOs
                if !recentQSOs.isEmpty {
                    Section("直近の交信（タップで再編集）") {
                        ForEach(recentQSOs) { qso in
                            Button {
                                loadQSO(qso)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(qso.callsign)
                                            .appFont(.callout, weight: .bold, design: .monospaced)
                                            .foregroundStyle(.primary)
                                        Text("\(RadioHelpers.formatCompactDateTime(qso.qsoDateTime, timezone: activeTimezone)) ・ \(qso.band) \(qso.displayMode) \(qso.rstSent)/\(qso.rstRcvd)")
                                            .appFont(.caption2, design: .monospaced)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if !qso.qth.isEmpty {
                                        Text(qso.qth)
                                            .appFont(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("ログ入力")
            .navigationBarTitleDisplayMode(.inline)
            .iosKeyboardDismissible()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 4) {
                        Button {
                            store.decreaseUITextSize()
                        } label: {
                            Image(systemName: "textformat.size.smaller")
                        }
                        .disabled(!store.uiTextSize.canDecrease)

                        Button {
                            store.increaseUITextSize()
                        } label: {
                            Image(systemName: "textformat.size.larger")
                        }
                        .disabled(!store.uiTextSize.canIncrease)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 10) {
                        Button("カンペ") {
                            isPresentingCheatSheet = true
                        }
                        Button("CW") {
                            isPresentingCWDecoder = true
                        }
                    }
                }
            }
            .sheet(isPresented: $isPresentingCheatSheet) {
                NavigationStack {
                    IOSCheatSheetView(
                        partnerCallsign: callsign,
                        myCallsign: myCallsign,
                        band: band,
                        modeName: mode,
                        rstSent: rstSent,
                        powerWattsText: powerText,
                        myQth: myQth,
                        myJccJcg: myJccJcg,
                        jarlUpdateService: store.jarlJCCUpdateService
                    )
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("閉じる") { isPresentingCheatSheet = false }
                            }
                        }
                }
                .appTextScaling(store.uiTextSize)
            }
            .sheet(isPresented: $isPresentingCWDecoder) {
                NavigationStack {
                    IOSCWDecoderView(cwService: cwService)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("閉じる") {
                                    cwService.stop()
                                    isPresentingCWDecoder = false
                                }
                            }
                        }
                }
                .appTextScaling(store.uiTextSize)
            }
            .alert("運用プリセットとして保存", isPresented: $isPresentingSavePreset) {
                TextField("プリセット名", text: $newPresetName)
                Button("キャンセル", role: .cancel) {}
                Button("保存") {
                    saveCurrentAsPreset()
                }
            }
            .onAppear {
                if !didInitialize {
                    didInitialize = true
                    loadStationDefaults()
                    applyDefaultQSLSettings()
                    let initial = store.resolvedInitialOperatingParams()
                    band = initial.band
                    mode = initial.mode
                    if let f = initial.frequencyMHz {
                        frequencyText = String(format: "%.3f", f)
                    }
                    let defRST = RadioHelpers.defaultRST(forMode: mode)
                    rstSent = defRST
                    rstRcvd = defRST
                }
                applyPendingLocationIfPresent()
            }
            .onChange(of: store.pendingStationLocationForEntry) { _, _ in
                applyPendingLocationIfPresent()
            }
        }
    }

    private func qslRow(title: String, send: Binding<QSLSendStatus>, rcvd: Binding<QSLReceiveStatus>) -> some View {
        HStack {
            Text(title)
                .appFont(.callout, weight: .bold)
                .frame(width: 72, alignment: .leading)
            Picker("\(title)送", selection: send) {
                ForEach(QSLSendStatus.allCases) { s in Text(s.shortLabel).tag(s) }
            }
            .pickerStyle(.segmented)
            Picker("\(title)受", selection: rcvd) {
                ForEach(QSLReceiveStatus.allCases) { s in Text(s.shortLabel).tag(s) }
            }
            .pickerStyle(.segmented)
        }
    }

    private func uppercasedBinding(_ source: Binding<String>) -> Binding<String> {
        Binding(
            get: { source.wrappedValue },
            set: { source.wrappedValue = $0.uppercased() }
        )
    }

    private func qrzWebURL(for raw: String) -> URL? {
        let base = RadioHelpers.baseCallsign(raw).trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard base.count >= 3 else { return nil }
        return URL(string: "https://www.qrz.com/db/\(base)")
    }

    private func loadStationDefaults() {
        let p = store.stationProfile
        myCallsign = p.myCallsign
        myGridSquare = p.myGridSquare
        myQth = p.myQth
        myJccJcg = p.myJccJcg
        myRig = p.defaultRig
        myAntenna = p.defaultAntenna
        myPotaRef = p.defaultPotaRef
        mySotaRef = p.defaultSotaRef
        powerText = p.defaultPowerWatts.map { $0.rounded() == $0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? ""
        useUTC = (p.displayTimezone == .utc)
    }

    private func applyDefaultQSLSettings() {
        let p = store.stationProfile
        paperQslMethod = p.defaultPaperQslMethod
        paperQslStatus = p.defaultPaperQslStatus
        paperQslRcvdStatus = p.defaultPaperQslRcvdStatus
        eqslStatus = p.defaultEqslStatus
        eqslRcvdStatus = p.defaultEqslRcvdStatus
        lotwStatus = p.defaultLotwStatus
        lotwRcvdStatus = p.defaultLotwRcvdStatus
        customEqslStatus = p.defaultCustomEqslStatus
        customEqslRcvdStatus = p.defaultCustomEqslRcvdStatus
        qslMessage = p.defaultQslMessage
    }

    private func applyPreset(_ preset: StationPreset) {
        if !preset.myCallsign.isEmpty { myCallsign = preset.myCallsign }
        myGridSquare = preset.myGridSquare
        myQth = preset.myQth
        myJccJcg = preset.myJccJcg
        myRig = preset.rig
        myAntenna = preset.antenna
        if let pwr = preset.powerWatts {
            powerText = pwr.rounded() == pwr ? "\(Int(pwr))" : String(format: "%.1f", pwr)
        }
        myPotaRef = preset.potaRef
        mySotaRef = preset.sotaRef
        if !preset.defaultBand.isEmpty { band = preset.defaultBand }
        if !preset.defaultMode.isEmpty { mode = preset.defaultMode }
        if !preset.qslMessage.isEmpty { qslMessage = preset.qslMessage }
        store.showStatus("プリセット「\(preset.name)」を適用しました。")
    }

    private func saveCurrentAsPreset() {
        let name = newPresetName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        let preset = StationPreset(
            name: name,
            myCallsign: myCallsign,
            myGridSquare: myGridSquare,
            myQth: myQth,
            myJccJcg: RadioHelpers.normalizeJCCJCG(myJccJcg),
            rig: myRig,
            antenna: myAntenna,
            powerWatts: Double(powerText.trimmingCharacters(in: .whitespaces)),
            potaRef: myPotaRef,
            sotaRef: mySotaRef,
            defaultBand: band,
            defaultMode: mode,
            qslMessage: qslMessage
        )
        var list = store.stationPresets
        list.append(preset)
        store.saveStationPresets(list)
        store.showStatus("プリセット「\(name)」を保存しました。")
    }

    private func applyPendingLocationIfPresent() {
        guard let pending = store.pendingStationLocationForEntry else { return }
        store.pendingStationLocationForEntry = nil
        if !pending.gridSquare.isEmpty { myGridSquare = pending.gridSquare }
        if !pending.qth.isEmpty { myQth = pending.qth }
        if !pending.jccJcg.isEmpty { myJccJcg = pending.jccJcg }
        if let pota = pending.potaRef { myPotaRef = pota }
        if let sota = pending.sotaRef { mySotaRef = sota }
        isMyStationExpanded = true
        store.showStatus("自局位置・リファレンスを反映しました。")
    }

    private func fetchCurrentLocation() {
        isFetchingLocation = true
        Task { @MainActor in
            defer { isFetchingLocation = false }
            do {
                let result = try await currentLocationService.fetchCurrentLocation(overrides: store.jccJcgOverrides)
                myGridSquare = result.gridSquare.uppercased()
                if !result.qth.isEmpty { myQth = result.qth }
                if let jcc = result.jccJcg { myJccJcg = jcc }
                store.showStatus("現在地を取得しました (\(result.gridSquare.uppercased()))")
            } catch {
                store.errorMessage = error.localizedDescription
            }
        }
    }

    private func resolveMyLocationFromGL() {
        let gl = myGridSquare.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let bounds = RadioHelpers.coordinates(forGridSquare: gl) else { return }
        Task { @MainActor in
            if let res = await locationLookupService.reverseLookupGridSquare(gl, bounds: bounds, overrides: store.jccJcgOverrides) {
                if let jcc = res.jccJcg, myJccJcg.isEmpty { myJccJcg = jcc }
                if !res.qth.isEmpty && myQth.isEmpty { myQth = res.qth }
            }
        }
    }

    private func resolveMyLocationFromJCC() {
        let norm = RadioHelpers.normalizeJCCJCG(myJccJcg)
        myJccJcg = norm
        guard let info = JCCJCGResolver.lookupByCode(norm, overrides: store.jccJcgOverrides) else { return }
        if myQth.isEmpty { myQth = info.fullDisplayName }
        Task { @MainActor in
            if myGridSquare.isEmpty,
               let gl = await locationLookupService.lookupGridSquare(primaryAddress: info.fullDisplayName, fallbackAddress: info.prefecture) {
                myGridSquare = gl
            }
        }
    }

    private func lookupPartnerCallsign() {
        IOSKeyboard.dismiss()
        let target = callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard target.count >= 3 else { return }
        isLookingUpCallsign = true
        let settings = store.stationProfile.lookupSettings
        Task { @MainActor in
            defer { isLookingUpCallsign = false }
            let result = await store.callsignLookupService.lookup(
                callsign: target,
                settings: settings,
                overrides: store.jccJcgOverrides
            )
            if let result {
                if operatorName.isEmpty && !result.name.isEmpty { operatorName = result.name }
                if qth.isEmpty && !result.qth.isEmpty { qth = result.qth }
                if jccJcg.isEmpty && !result.jccJcg.isEmpty { jccJcg = result.jccJcg }
                if gridSquare.isEmpty && !result.gridSquare.isEmpty { gridSquare = result.gridSquare.uppercased() }
                if country.isEmpty && !result.country.isEmpty { country = result.country }
                if dxcc.isEmpty && !result.dxcc.isEmpty { dxcc = result.dxcc }
                if continent.isEmpty && !result.continent.isEmpty { continent = result.continent }
                if ituZone.isEmpty && !result.ituZone.isEmpty { ituZone = result.ituZone }
                if cqZone.isEmpty && !result.cqZone.isEmpty { cqZone = result.cqZone }
                if iota.isEmpty && !result.iota.isEmpty { iota = result.iota }
                if stateCode.isEmpty && !result.state.isEmpty { stateCode = result.state }
                if qslVia.isEmpty && !result.qslVia.isEmpty { qslVia = result.qslVia }
            } else {
                store.showStatus(store.callsignLookupService.lastLookupError ?? "該当データなし")
            }
        }
    }

    private func loadQSO(_ qso: QSORecord) {
        editingID = qso.id
        callsign = qso.callsign
        qsoDateTime = qso.qsoDateTime
        frequencyText = qso.frequencyMHz.map { String(format: "%.3f", $0) } ?? ""
        band = qso.band
        mode = qso.displayMode
        rstSent = qso.rstSent
        rstRcvd = qso.rstRcvd
        powerText = qso.txPowerWatts.map { $0.rounded() == $0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? ""
        operatorName = qso.operatorName
        qth = qso.qth
        jccJcg = qso.jccJcg
        gridSquare = qso.gridSquare
        theirRig = qso.theirRig
        theirPotaRef = qso.theirPotaRef
        sotaRef = qso.sotaRef
        satName = qso.satName
        contestId = qso.contestId
        stxString = qso.stxString
        srxString = qso.srxString
        otherAward = qso.otherAward
        country = qso.country
        dxcc = qso.dxcc
        continent = qso.continent
        ituZone = qso.ituZone
        cqZone = qso.cqZone
        iota = qso.iota
        stateCode = qso.state
        qslVia = qso.qslVia
        qslMessage = qso.qslMessage
        remarks = qso.remarks
        myCallsign = qso.myCallsign
        myGridSquare = qso.myGridSquare
        myQth = qso.myQth
        myJccJcg = qso.myJccJcg
        myRig = qso.myRig
        myAntenna = qso.myAntenna
        myPotaRef = qso.myPotaRef
        mySotaRef = qso.mySotaRef
        paperQslMethod = qso.paperQslMethod
        paperQslStatus = qso.paperQslStatus
        paperQslRcvdStatus = qso.paperQslRcvdStatus
        eqslStatus = qso.eqslStatus
        eqslRcvdStatus = qso.eqslRcvdStatus
        lotwStatus = qso.lotwStatus
        lotwRcvdStatus = qso.lotwRcvdStatus
        customEqslStatus = qso.customEqslStatus
        customEqslRcvdStatus = qso.customEqslRcvdStatus
    }

    private func saveQSO() {
        IOSKeyboard.dismiss()
        let trimmedCall = callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !trimmedCall.isEmpty else {
            formWarning = "相手コールサインを入力してください。"
            return
        }
        formWarning = nil

        var record = editingID.flatMap { id in store.qsos.first(where: { $0.id == id }) } ?? QSORecord()
        record.callsign = trimmedCall
        record.qsoDateTime = editingID == nil ? Date() : qsoDateTime
        record.frequencyMHz = Double(frequencyText.trimmingCharacters(in: .whitespaces))
        record.band = band
        let rawMode = mode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if rawMode == "FT4" {
            record.mode = "MFSK"
            record.submode = "FT4"
        } else if rawMode == "JS8" {
            record.mode = "MFSK"
            record.submode = "JS8"
        } else if rawMode == "USB" || rawMode == "LSB" {
            record.mode = "SSB"
            record.submode = rawMode
        } else {
            record.mode = rawMode.isEmpty ? "SSB" : rawMode
            record.submode = ""
        }
        record.rstSent = RadioHelpers.normalizeRST(rstSent, forMode: rawMode)
        record.rstRcvd = RadioHelpers.normalizeRST(rstRcvd, forMode: rawMode)
        record.txPowerWatts = Double(powerText.trimmingCharacters(in: .whitespaces))
        record.operatorName = operatorName
        record.qth = qth
        record.jccJcg = RadioHelpers.normalizeJCCJCG(jccJcg)
        record.gridSquare = gridSquare.uppercased()
        record.theirRig = theirRig
        record.theirPotaRef = theirPotaRef.uppercased()
        record.sotaRef = sotaRef.uppercased()
        record.satName = satName.uppercased()
        record.contestId = contestId
        record.stxString = stxString
        record.srxString = srxString
        record.otherAward = otherAward
        record.country = country
        record.dxcc = dxcc
        record.continent = continent.uppercased()
        record.ituZone = ituZone
        record.cqZone = cqZone
        record.iota = iota.uppercased()
        record.state = stateCode.uppercased()
        record.qslVia = qslVia
        record.qslMessage = qslMessage
        record.remarks = remarks
        record.myCallsign = myCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        record.myGridSquare = myGridSquare.uppercased()
        record.myQth = myQth
        record.myJccJcg = RadioHelpers.normalizeJCCJCG(myJccJcg)
        record.myRig = myRig
        record.myAntenna = myAntenna
        record.myPotaRef = myPotaRef.uppercased()
        record.mySotaRef = mySotaRef.uppercased()
        record.paperQslMethod = paperQslMethod
        record.paperQslStatus = paperQslStatus
        record.paperQslRcvdStatus = paperQslRcvdStatus
        record.eqslStatus = eqslStatus
        record.eqslRcvdStatus = eqslRcvdStatus
        record.lotwStatus = lotwStatus
        record.lotwRcvdStatus = lotwRcvdStatus
        record.customEqslStatus = customEqslStatus
        record.customEqslRcvdStatus = customEqslRcvdStatus
        record.sourceApp = "QSLnote-iOS"

        let wasEditing = (editingID != nil)
        store.upsertQSO(record)
        store.showStatus(wasEditing ? "\(trimmedCall) を更新しました。" : "\(trimmedCall) を記録しました。")
        resetForNextQSO()
    }

    private func resetForNextQSO() {
        editingID = nil
        callsign = ""
        qsoDateTime = Date()
        let defRST = RadioHelpers.defaultRST(forMode: mode)
        rstSent = defRST
        rstRcvd = defRST
        operatorName = ""
        qth = ""
        jccJcg = ""
        gridSquare = ""
        theirRig = ""
        theirPotaRef = ""
        sotaRef = ""
        remarks = ""
        country = ""
        dxcc = ""
        continent = ""
        ituZone = ""
        cqZone = ""
        iota = ""
        stateCode = ""
        qslVia = ""
        applyDefaultQSLSettings()
    }
}
