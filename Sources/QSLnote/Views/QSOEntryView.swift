import SwiftUI
import AppKit
import QSLnoteCore
import QSLnoteShared

public struct QSOEntryView: View {
    public enum EntryField: Hashable, CaseIterable {
        // My station
        case myCallsign
        case myGridSquare
        case myQth
        case myJccJcg
        case myRig
        case myAntenna
        case txPower
        case myPotaRef
        case mySotaRef
        // Time
        case dateText
        case timeText
        // Core QSO
        case callsign
        case band
        case frequency
        case mode
        case rstSent
        case rstRcvd
        // Partner details
        case operatorName
        case jccJcg
        case gridSquare
        case qth
        // Awards, rig, memo, QSL msg
        case theirPotaRef
        case sotaRef
        case theirRig
        case remarks
        case qslMessage
        // Contest, DX & awards row
        case contestId
        case stxString
        case srxString
        case otherAward
        case dxcc
        case continent
        case ituZone
        case cqZone
        case iota
        case state
        case satName
        // QSL via
        case qslVia
    }

    @Bindable var store: LogbookStore
    @FocusState private var focusedField: EntryField?

    // Editing state
    @ViewState private var editingID: UUID?
    @ViewState private var editingCreatedAt: Date?

    // My station (kept across consecutive QSOs)
    @ViewState private var myCallsign: String = ""
    @ViewState private var myGridSquare: String = ""
    @ViewState private var myQth: String = ""
    @ViewState private var myJccJcg: String = ""
    @ViewState private var myRig: String = ""
    @ViewState private var myAntenna: String = ""
    @ViewState private var txPowerText: String = ""
    @ViewState private var myPotaRef: String = ""
    @ViewState private var mySotaRef: String = ""

    // Time handling
    @ViewState private var useUTC: Bool = false
    @ViewState private var isTimeAuto: Bool = true
    @ViewState private var hasAutoStamped: Bool = false
    @ViewState private var recordEndTime: Bool = true
    @ViewState private var dateText: String = ""
    @ViewState private var timeText: String = ""
    @ViewState private var isProgrammaticTimeUpdate: Bool = false

    // Core QSO
    @ViewState private var callsign: String = ""
    @ViewState private var frequencyText: String = "433.000"
    @ViewState private var band: String = "70cm"
    @ViewState private var mode: String = "FM"
    @ViewState private var rstSent: String = "59"
    @ViewState private var rstRcvd: String = "59"
    @ViewState private var rstSentEditedManually: Bool = false
    @ViewState private var rstRcvdEditedManually: Bool = false

    // Partner details
    @ViewState private var operatorName: String = ""
    @ViewState private var jccJcg: String = ""
    @ViewState private var gridSquare: String = ""
    @ViewState private var qth: String = ""

    // Location auto-fill state (bidirectional, first-entered-wins)
    @ViewState private var partnerLocationState = LocationAutoFillState()
    @ViewState private var partnerLocationLookupTask: Task<Void, Never>? = nil
    @ViewState private var isResolvingPartnerLocation: Bool = false
    @ViewState private var lastProgrammaticPartnerJCC: String? = nil
    @ViewState private var lastProgrammaticPartnerGL: String? = nil
    @ViewState private var lastProgrammaticPartnerQTH: String? = nil

    @ViewState private var myLocationState = LocationAutoFillState()
    @ViewState private var myLocationLookupTask: Task<Void, Never>? = nil
    @ViewState private var isResolvingMyLocation: Bool = false
    @ViewState private var lastProgrammaticMyJCC: String? = nil
    @ViewState private var lastProgrammaticMyGL: String? = nil
    @ViewState private var lastProgrammaticMyQTH: String? = nil

    @ViewState private var locationLookupService = LocationLookupService()

    // Awards, rig, memo, QSL msg
    @ViewState private var theirPotaRef: String = ""
    @ViewState private var sotaRef: String = ""
    @ViewState private var theirRig: String = ""
    @ViewState private var remarks: String = ""
    @ViewState private var qslMessage: String = ""

    // Contest, DX & awards
    @ViewState private var contestId: String = ""
    @ViewState private var stxString: String = ""
    @ViewState private var srxString: String = ""
    @ViewState private var otherAward: String = ""
    @ViewState private var dxcc: String = ""
    @ViewState private var continent: String = ""
    @ViewState private var ituZone: String = ""
    @ViewState private var cqZone: String = ""
    @ViewState private var iota: String = ""
    @ViewState private var state: String = ""
    @ViewState private var satName: String = ""

    // QSL flags (3-state: none / queued / sent + none / pending / received)
    @ViewState private var paperQslMethod: PaperQSLMethod = .bureau
    @ViewState private var paperQslStatus: QSLSendStatus = .queued
    @ViewState private var paperQslRcvdStatus: QSLReceiveStatus = .pending
    @ViewState private var eqslStatus: QSLSendStatus = .queued
    @ViewState private var eqslRcvdStatus: QSLReceiveStatus = .pending
    @ViewState private var lotwStatus: QSLSendStatus = .queued
    @ViewState private var lotwRcvdStatus: QSLReceiveStatus = .pending
    @ViewState private var customEqslStatus: QSLSendStatus = .none
    @ViewState private var customEqslRcvdStatus: QSLReceiveStatus = .none
    @ViewState private var qslVia: String = ""

    // Validation & initialization flag
    @ViewState private var didInitialize: Bool = false
    @ViewState private var formWarning: String?

    // Location lookup
    @ViewState private var isFetchingLocation: Bool = false
    @ViewState private var locationService = CurrentLocationService()

    // Recent table selection & station presets
    @ViewState private var recentSelection: Set<UUID> = []
    @ViewState private var isRecentQSOsCollapsed: Bool = false
    @ViewState private var customRecentHeight: CGFloat? = nil
    @ViewState private var dragStartRecentHeight: CGFloat? = nil
    @ViewState private var isHoveringSplitDivider: Bool = false
    @ViewState private var isPresentingPresetManager: Bool = false
    @ViewState private var isPresentingSavePresetPopover: Bool = false
    @ViewState private var newPresetName: String = ""
    @ViewState private var activePhoneticSheet: PhoneticCheatSheetMode? = nil
    @ViewState private var cwService = CWDecoderAudioService()

    // Callsign lookup state
    @ViewState private var isLookingUpCallsign: Bool = false
    @ViewState private var callsignLookupTask: Task<Void, Never>? = nil
    @ViewState private var lastLookupSummary: String? = nil
    @ViewState private var lastLookupCallsign: String = ""

    public init(store: LogbookStore) {
        self.store = store
    }

    private var activeTimezone: DisplayTimezone {
        useUTC ? .utc : .jst
    }

    private var matchedPreviousQSOs: [QSORecord] {
        guard editingID == nil else { return [] }
        return store.previousQSOs(forCallsign: callsign)
    }

    private var recentQSOLimit: Int {
        switch store.uiTextSize {
        case .standard: return 25
        case .large: return 10
        case .extraLarge: return 6
        }
    }

    private var defaultRecentPaneHeight: CGFloat {
        switch store.uiTextSize {
        case .standard: return 200
        case .large: return 140
        case .extraLarge: return 115
        }
    }

    private var recentQSOs: [QSORecord] {
        Array(store.qsos.prefix(recentQSOLimit))
    }

    private var entryCardsScrollView: some View {
        ScrollView(.vertical) {
            VStack(spacing: 10) {
                myStationCard
                qsoMainCard
                qslAndActionsCard
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 12)
        }
    }

    private func recentSplitDivider(currentHeight: CGFloat, maxHeight: CGFloat) -> some View {
        ZStack {
            Rectangle()
                .fill(Color(nsColor: .windowBackgroundColor))
            Divider()
            Capsule()
                .fill(isHoveringSplitDivider ? Color.accentColor.opacity(0.6) : Color.secondary.opacity(0.35))
                .frame(width: 36, height: 3)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 8)
        .contentShape(Rectangle())
        .onHover { hovering in
            if hovering && !isHoveringSplitDivider {
                isHoveringSplitDivider = true
                NSCursor.resizeUpDown.push()
            } else if !hovering && isHoveringSplitDivider {
                isHoveringSplitDivider = false
                NSCursor.pop()
            }
        }
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { value in
                    let base = dragStartRecentHeight ?? currentHeight
                    if dragStartRecentHeight == nil {
                        dragStartRecentHeight = currentHeight
                    }
                    customRecentHeight = min(maxHeight, max(88, base - value.translation.height))
                }
                .onEnded { _ in
                    dragStartRecentHeight = nil
                }
        )
        .help("上下にドラッグして入力欄と直近ログの高さを調整")
    }

    public var body: some View {
        let scale = store.uiTextSize.scaleFactor
        HSplitView {
            GeometryReader { geo in
                let maxRecent = max(110, geo.size.height - 340)
                let currentRecent = min(maxRecent, max(88, customRecentHeight ?? defaultRecentPaneHeight))

                VStack(spacing: 0) {
                    Divider()

                    entryCardsScrollView
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .clipped()

                    if isRecentQSOsCollapsed {
                        Divider()
                        recentQSOsHeaderBar
                    } else {
                        recentSplitDivider(currentHeight: currentRecent, maxHeight: maxRecent)
                        recentQSOsSection
                            .frame(maxWidth: .infinity)
                            .frame(height: currentRecent)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
            }
            .frame(minWidth: 880, idealWidth: 960, maxWidth: .infinity, maxHeight: .infinity)

            if let sheetMode = activePhoneticSheet {
                PhoneticCheatSheetPanel(
                    mode: sheetMode,
                    partnerCallsign: callsign,
                    myCallsign: myCallsign,
                    cwService: cwService,
                    band: band,
                    modeName: mode,
                    rstSent: rstSent,
                    powerWattsText: txPowerText,
                    myQth: myQth,
                    myJccJcg: myJccJcg,
                    jarlUpdateService: store.jarlJCCUpdateService,
                    onSelectMode: { activePhoneticSheet = $0 },
                    onClose: {
                        cwService.stop()
                        activePhoneticSheet = nil
                    },
                    onCopyText: { text, label in
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(text, forType: .string)
                        store.showStatus("\(label) をクリップボードにコピーしました。")
                    },
                    onApplySTX: { stx in
                        stxString = stx
                        store.showStatus("送信No (STX) に \(stx) を反映しました。")
                    }
                )
                .frame(
                    minWidth: ((sheetMode == .contest ? 320 : (sheetMode == .cw ? 310 : (sheetMode == .japanese ? 300 : 240))) * scale).rounded(),
                    idealWidth: ((sheetMode == .contest ? 380 : (sheetMode == .cw ? 360 : (sheetMode == .japanese ? 345 : 265))) * scale).rounded(),
                    maxWidth: (480 * scale).rounded(),
                    maxHeight: .infinity
                )
                .clipped()
            }
        }
        .navigationTitle("ログ入力")
        .background(Color(nsColor: .windowBackgroundColor))
        .onChange(of: store.uiTextSize) { _, _ in
            customRecentHeight = nil
        }
        .onDisappear {
            if isHoveringSplitDivider {
                isHoveringSplitDivider = false
                NSCursor.pop()
            }
            cwService.stop()
        }
        .sheet(isPresented: $isPresentingPresetManager) {
            StationPresetEditorSheet(store: store)
                .appTextScaling(store.uiTextSize)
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
                } else {
                    frequencyText = ""
                }
                let defRST = RadioHelpers.defaultRST(forMode: initial.mode)
                rstSent = defRST
                rstRcvd = defRST
                rstSentEditedManually = false
                rstRcvdEditedManually = false
                useUTC = (store.stationProfile.displayTimezone == .utc)
                stampNow(force: true)
                hasAutoStamped = false
            }
            if let editTarget = store.editingQSOInEntryForm {
                store.editingQSOInEntryForm = nil
                loadQSOForEditing(editTarget)
            }
            if let pendingLoc = store.pendingStationLocationForEntry {
                store.pendingStationLocationForEntry = nil
                applyPendingStationLocation(pendingLoc)
            }
            syncEntryGeoContext()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                focusedField = .callsign
            }
        }
        .onChange(of: callsign) { oldVal, newVal in
            syncEntryGeoContext()
            handleCallsignChangedForOfflineHelpers(oldVal: oldVal, newVal: newVal)
        }
        .onChange(of: focusedField) { oldField, newField in
            if oldField == .callsign && newField != .callsign {
                let settings = store.stationProfile.lookupSettings
                let trimmed = callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                if settings.autoLookupOnCallsignCommit,
                   settings.hasAnyOnlineProviderEnabled,
                   trimmed.count >= 3,
                   trimmed != lastLookupCallsign {
                    performCallsignLookup()
                }
            }
        }
        .onChange(of: myGridSquare) { _, _ in syncEntryGeoContext() }
        .onChange(of: gridSquare) { _, _ in syncEntryGeoContext() }
        .onChange(of: qth) { _, _ in syncEntryGeoContext() }
        .onChange(of: store.pendingStationLocationForEntry) { _, loc in
            if let loc {
                store.pendingStationLocationForEntry = nil
                applyPendingStationLocation(loc)
            }
        }
        .onChange(of: store.entryFormResetTrigger) { _, _ in
            resetPartnerFields(keepStationAndFreq: true)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                focusedField = .callsign
            }
        }
        .onChange(of: store.editingQSOInEntryForm) { _, target in
            if let target {
                store.editingQSOInEntryForm = nil
                loadQSOForEditing(target)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    focusedField = .callsign
                }
            }
        }
        .onChange(of: store.stationProfile) { oldProfile, newProfile in
            guard editingID == nil else { return }
            let profileChanged =
                oldProfile.myCallsign != newProfile.myCallsign ||
                oldProfile.myGridSquare != newProfile.myGridSquare ||
                oldProfile.myQth != newProfile.myQth ||
                oldProfile.myJccJcg != newProfile.myJccJcg ||
                oldProfile.defaultRig != newProfile.defaultRig ||
                oldProfile.defaultAntenna != newProfile.defaultAntenna ||
                oldProfile.defaultPowerWatts != newProfile.defaultPowerWatts ||
                oldProfile.defaultPotaRef != newProfile.defaultPotaRef ||
                oldProfile.defaultSotaRef != newProfile.defaultSotaRef ||
                oldProfile.defaultQslMessage != newProfile.defaultQslMessage ||
                oldProfile.displayTimezone != newProfile.displayTimezone ||
                oldProfile.defaultPaperQslMethod != newProfile.defaultPaperQslMethod ||
                oldProfile.defaultPaperQslStatus != newProfile.defaultPaperQslStatus ||
                oldProfile.defaultPaperQslRcvdStatus != newProfile.defaultPaperQslRcvdStatus ||
                oldProfile.defaultEqslStatus != newProfile.defaultEqslStatus ||
                oldProfile.defaultEqslRcvdStatus != newProfile.defaultEqslRcvdStatus ||
                oldProfile.defaultLotwStatus != newProfile.defaultLotwStatus ||
                oldProfile.defaultLotwRcvdStatus != newProfile.defaultLotwRcvdStatus ||
                oldProfile.defaultCustomEqslStatus != newProfile.defaultCustomEqslStatus ||
                oldProfile.defaultCustomEqslRcvdStatus != newProfile.defaultCustomEqslRcvdStatus
            if profileChanged {
                loadStationDefaults()
                if callsign.isEmpty {
                    applyDefaultQSLSettings()
                }
                if oldProfile.displayTimezone != newProfile.displayTimezone {
                    let current = parseDateTimeFields() ?? Date()
                    useUTC = (newProfile.displayTimezone == .utc)
                    setDateTimeFields(from: current, timezone: activeTimezone)
                }
            }
        }
        .onChange(of: focusedField) { oldField, newField in
            if oldField == .myJccJcg && newField != .myJccJcg {
                let normalized = RadioHelpers.normalizeJCCJCG(myJccJcg)
                if normalized != myJccJcg {
                    lastProgrammaticMyJCC = normalized
                    myJccJcg = normalized
                }
            }
            if oldField == .jccJcg && newField != .jccJcg {
                let normalized = RadioHelpers.normalizeJCCJCG(jccJcg)
                if normalized != jccJcg {
                    lastProgrammaticPartnerJCC = normalized
                    jccJcg = normalized
                }
            }
            if oldField == .rstSent && newField != .rstSent {
                let normalized = RadioHelpers.normalizeRST(rstSent, forMode: mode)
                if normalized != rstSent { rstSent = normalized }
            }
            if oldField == .rstRcvd && newField != .rstRcvd {
                let normalized = RadioHelpers.normalizeRST(rstRcvd, forMode: mode)
                if normalized != rstRcvd { rstRcvd = normalized }
            }
        }
    }

    // MARK: - Section 1: My Station Info (compact 2 rows)

    private var myStationCard: some View {
        GroupBox {
            VStack(spacing: 7) {
                HStack(alignment: .bottom, spacing: 8) {
                    fieldBox("自局コール", width: 116) {
                        TextField("JA1*YZ", text: uppercasedBinding($myCallsign))
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, weight: .bold, design: .monospaced)
                            .focused($focusedField, equals: .myCallsign)
                    }
                    Button {
                        fetchCurrentLocation()
                    } label: {
                        HStack(spacing: 4) {
                            if isFetchingLocation {
                                ProgressView()
                                    .controlSize(.small)
                            } else {
                                Image(systemName: "location.fill")
                                    .appFont(.caption2)
                            }
                            Text("現在地")
                                .appFont(.caption)
                        }
                        .frame(minHeight: 18)
                    }
                    .controlSize(.small)
                    .buttonStyle(.bordered)
                    .disabled(isFetchingLocation)
                    .help("現在地から自局GL・運用場所 / QTH・自局JCC/JCGを自動取得")
                    .focusable(false)

                    VStack(alignment: .leading, spacing: 2) {
                        locationFieldHeader(
                            "自局GL",
                            isTentative: myLocationState.glAutoFilled && !myGridSquare.isEmpty,
                            tentativeHelp: "自局JCC/JCGから仮入力されました（代表地点）。自由に編集できます。",
                            isResolving: isResolvingMyLocation && myLocationState.key == .jcc
                        )
                        TextField("PM95tq", text: uppercasedBinding($myGridSquare))
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .myGridSquare)
                            .onChange(of: myGridSquare) { _, newValue in
                                handleMyGLChanged(newValue)
                            }
                    }
                    .frame(width: 96, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        locationFieldHeader(
                            "運用場所 / QTH",
                            isTentative: myLocationState.qthAutoFilled && !myQth.isEmpty,
                            tentativeHelp: myLocationState.key == .gridSquare
                                ? "自局GLから仮入力されました。自由に編集できます。"
                                : "自局JCC/JCGから仮入力されました。自由に編集できます。",
                            isResolving: isResolvingMyLocation && myLocationState.key == .gridSquare
                        )
                        TextField("東京都渋谷区", text: $myQth)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout)
                            .focused($focusedField, equals: .myQth)
                            .onChange(of: myQth) { _, newValue in
                                handleMyQTHChanged(newValue)
                            }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    jccFieldBox(
                        "自局JCC/JCG",
                        text: myJccJcg,
                        width: 175,
                        isTentative: myLocationState.jccAutoFilled && !myJccJcg.isEmpty,
                        tentativeHelp: "自局GLから仮入力されました（中心座標から推定）。自由に編集できます。",
                        isResolving: isResolvingMyLocation && myLocationState.key == .gridSquare
                    ) {
                        TextField("数字のみ可 (例: 100113)", text: $myJccJcg)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout)
                            .focused($focusedField, equals: .myJccJcg)
                            .onChange(of: myJccJcg) { _, newValue in
                                handleMyJCCChanged(newValue)
                            }
                    }
                }

                HStack(spacing: 10) {
                    fieldBox("リグ") {
                        TextField("IC-7300", text: $myRig)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout)
                            .focused($focusedField, equals: .myRig)
                    }
                    fieldBox("アンテナ") {
                        TextField("7MHz DP", text: $myAntenna)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout)
                            .focused($focusedField, equals: .myAntenna)
                    }
                    fieldBox("出力 (W)", width: 78) {
                        TextField("50", text: $txPowerText)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .txPower)
                    }
                    fieldBox("自局POTA", width: 112) {
                        TextField("JP-0001", text: uppercasedBinding($myPotaRef))
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .myPotaRef)
                    }
                    fieldBox("自局SOTA", width: 112) {
                        TextField("JA/TK-001", text: uppercasedBinding($mySotaRef))
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .mySotaRef)
                    }
                }
            }
            .padding(4)
        } label: {
            HStack {
                Label("自局情報", systemImage: "antenna.radiowaves.left.and.right")
                    .appFont(.caption, weight: .bold)
                Spacer()
                Menu {
                    if store.stationPresets.isEmpty {
                        Text("プリセット未登録")
                    } else {
                        ForEach(store.stationPresets) { preset in
                            Button("\(preset.name) (\(preset.defaultBand) \(preset.defaultMode))") {
                                applyStationPreset(preset)
                            }
                        }
                    }
                    Divider()
                    Button("現在の設定をプリセット保存...") {
                        newPresetName = ""
                        isPresentingSavePresetPopover = true
                    }
                    Button("プリセットを管理...") {
                        isPresentingPresetManager = true
                    }
                } label: {
                    Label("プリセット", systemImage: "bookmark")
                        .appFont(.caption2)
                }
                .menuStyle(.borderlessButton)
                .controlSize(.mini)
                .fixedSize()
                .focusable(false)
                .popover(isPresented: $isPresentingSavePresetPopover, arrowEdge: .bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("現在の自局情報をプリセット保存")
                            .appFont(.caption, weight: .bold)
                        TextField("例: 430FM 移動ハンディ", text: $newPresetName)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 210)
                        HStack {
                            Spacer()
                            Button("キャンセル") {
                                isPresentingSavePresetPopover = false
                            }
                            .controlSize(.small)
                            Button("保存") {
                                saveCurrentAsPreset()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .disabled(newPresetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                    .padding(12)
                }

                Button("現在の自局情報をデフォルト保存") {
                    saveCurrentStationToProfile()
                }
                .controlSize(.mini)
                .buttonStyle(.bordered)
                .focusable(false)
            }
        }
    }

    // MARK: - Section 2: Time + Core QSO + Partner Details + Awards/Memo

    private var qsoMainCard: some View {
        GroupBox {
            VStack(spacing: 9) {
                // Time & previous QSO bar
                HStack(spacing: 6) {
                    Text("時間")
                        .appFont(.caption, weight: .bold)
                        .foregroundStyle(.secondary)
                        .fixedSize()

                    TextField("yyyy-MM-dd", text: $dateText)
                        .textFieldStyle(.roundedBorder)
                        .appFont(.callout, design: .monospaced)
                        .frame(width: 96)
                        .focused($focusedField, equals: .dateText)
                        .onChange(of: dateText) { _, _ in
                            if !isProgrammaticTimeUpdate { isTimeAuto = false }
                        }

                    TextField("HH:mm", text: $timeText)
                        .textFieldStyle(.roundedBorder)
                        .appFont(.callout, design: .monospaced)
                        .frame(width: 56)
                        .focused($focusedField, equals: .timeText)
                        .onChange(of: timeText) { _, _ in
                            if !isProgrammaticTimeUpdate { isTimeAuto = false }
                        }

                    Button(activeTimezone.shortLabel) {
                        switchTimezone()
                    }
                    .controlSize(.small)
                    .buttonStyle(.bordered)
                    .fixedSize()
                    .help("JST / UTC 切替")
                    .focusable(false)

                    Toggle("自動入力", isOn: $isTimeAuto)
                        .appFont(.caption)
                        .toggleStyle(.checkbox)
                        .fixedSize()
                        .help("入力開始で時刻を自動入力")
                        .focusable(false)

                    Button {
                        stampNow(force: true)
                        hasAutoStamped = true
                    } label: {
                        Label("現在時刻", systemImage: "clock.arrow.circlepath")
                    }
                    .controlSize(.small)
                    .fixedSize()
                    .focusable(false)

                    Toggle("終了時刻", isOn: $recordEndTime)
                        .appFont(.caption)
                        .toggleStyle(.checkbox)
                        .fixedSize()
                        .help("登録時に終了時刻も記録")
                        .focusable(false)

                    Spacer(minLength: 4)

                    if editingID != nil {
                        Text("編集中モード")
                            .appFont(.caption, weight: .bold)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.orange.opacity(0.2), in: Capsule())
                            .foregroundStyle(.orange)
                            .fixedSize()
                    }

                    if let info = RadioHelpers.japanBandInfo(
                        forBand: band,
                        frequencyMHz: Double(frequencyText.trimmingCharacters(in: .whitespaces)),
                        bands: store.effectiveBands
                    ) {
                        HStack(spacing: 6) {
                            Text(info.edgeLabel)
                                .appFont(.caption2, weight: .semibold, design: .monospaced)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            if let note = info.licenseNote {
                                let isStrict = note.contains("1アマのみ") || note.contains("3・4アマ不可")
                                let badgeColor = isStrict ? Color.red : Color.orange
                                Text("[\(note)]")
                                    .appFont(.caption2, weight: .bold)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(badgeColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 3))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 3)
                                            .strokeBorder(badgeColor.opacity(0.45), lineWidth: 0.7)
                                    )
                                    .foregroundStyle(badgeColor)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 5))
                        .overlay(
                            RoundedRectangle(cornerRadius: 5)
                                .strokeBorder(Color.primary.opacity(0.75), lineWidth: 1)
                        )
                        .fixedSize(horizontal: true, vertical: false)
                        .help(info.detailTooltip)
                    }

                    HStack(spacing: 4) {
                        phoneticToggleButton(.english)
                        phoneticToggleButton(.japanese)
                        phoneticToggleButton(.cw)
                        phoneticToggleButton(.contest)
                    }
                    .fixedSize()
                }

                Divider()

                // Row 1: Core QSO fields (high visual weight)
                HStack(alignment: .bottom, spacing: 7) {
                    fieldBox("相手コールサイン *", width: 152) {
                        TextField("例: JH1*BC", text: uppercasedBinding($callsign))
                            .textFieldStyle(.roundedBorder)
                            .appFont(.title3, weight: .bold, design: .monospaced)
                            .focused($focusedField, equals: .callsign)
                            .onChange(of: callsign) { oldVal, newVal in
                                if oldVal.isEmpty && !newVal.isEmpty {
                                    autoStampIfNeeded()
                                }
                            }
                    }

                    callsignLookupActionsSlot

                    callsignHistorySlot
                        .frame(width: 102, alignment: .leading)

                    fieldBox("バンド", width: 100) {
                        HStack(spacing: 2) {
                            TextField("70cm", text: $band)
                                .textFieldStyle(.roundedBorder)
                                .appFont(.callout, design: .monospaced)
                                .focused($focusedField, equals: .band)
                            Menu {
                                ForEach(store.effectiveBands, id: \.name) { def in
                                    Button(def.menuLabel) {
                                        band = def.name
                                        let curFreq = Double(frequencyText.trimmingCharacters(in: .whitespaces))
                                        let curBand = curFreq.flatMap { RadioHelpers.band(forFrequencyMHz: $0, bands: store.effectiveBands) }
                                        if curFreq == nil || curBand?.lowercased() != def.name.lowercased() {
                                            if let defFreq = RadioHelpers.defaultFrequency(forBand: def.name, mode: mode) ?? RadioHelpers.defaultFrequency(forBand: def.name, bands: store.effectiveBands) {
                                                frequencyText = String(format: "%.3f", defFreq)
                                            }
                                        }
                                    }
                                }
                            } label: {
                                Image(systemName: "chevron.down")
                                    .appFont(.caption2)
                            }
                            .menuStyle(.borderlessButton)
                            .frame(width: 18)
                            .focusable(false)
                        }
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text("周波数 (MHz)")
                                .appFont(.caption2)
                                .foregroundStyle(.secondary)
                            Text(RadioHelpers.formattedStepLabel(forBand: band, mode: mode))
                                .appFont(size: 9, weight: .semibold, design: .monospaced)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 0.5)
                                .background(.quaternary, in: RoundedRectangle(cornerRadius: 3))
                                .foregroundStyle(.secondary)
                        }
                        HStack(spacing: 2) {
                            TextField("433.000", text: $frequencyText)
                                .textFieldStyle(.roundedBorder)
                                .appFont(.callout, design: .monospaced)
                                .focused($focusedField, equals: .frequency)
                                .onChange(of: frequencyText) { oldVal, newVal in
                                    if oldVal.isEmpty && !newVal.isEmpty {
                                        autoStampIfNeeded()
                                    }
                                    if let f = Double(newVal.trimmingCharacters(in: .whitespaces)),
                                       let detected = RadioHelpers.band(forFrequencyMHz: f, bands: store.effectiveBands) {
                                        band = detected
                                    }
                                }
                            Stepper("", onIncrement: {
                                stepFrequency(delta: 1)
                            }, onDecrement: {
                                stepFrequency(delta: -1)
                            })
                            .labelsHidden()
                            .controlSize(.small)
                            .focusable(false)
                            .help("標準ステップ (\(RadioHelpers.formattedStepLabel(forBand: band, mode: mode))) で増減")
                        }
                    }
                    .frame(width: 134)

                    fieldBox("モード", width: 104) {
                        HStack(spacing: 2) {
                            TextField("FM", text: uppercasedBinding($mode))
                                .textFieldStyle(.roundedBorder)
                                .appFont(.callout, design: .monospaced)
                                .focused($focusedField, equals: .mode)
                                .onChange(of: mode) { _, newMode in
                                    let def = RadioHelpers.defaultRST(forMode: newMode)
                                    if !rstSentEditedManually { rstSent = def }
                                    if !rstRcvdEditedManually { rstRcvd = def }
                                }
                            Menu {
                                ForEach(RadioHelpers.commonModes, id: \.self) { m in
                                    Button(m) {
                                        selectModePreset(m)
                                    }
                                }
                            } label: {
                                Image(systemName: "chevron.down")
                                    .appFont(.caption2)
                            }
                            .menuStyle(.borderlessButton)
                            .frame(width: 18)
                            .focusable(false)
                        }
                    }

                    fieldBox(RadioHelpers.isDigitalSNRMode(mode) ? "相手RST (dB)" : "相手RST (送)", width: 86) {
                        TextField(RadioHelpers.isDigitalSNRMode(mode) ? "-10 / +05" : "59", text: $rstSent)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .rstSent)
                            .onChange(of: rstSent) { _, _ in
                                if focusedField == .rstSent { rstSentEditedManually = true }
                            }
                    }

                    fieldBox(RadioHelpers.isDigitalSNRMode(mode) ? "自局RST (dB)" : "自局RST (受)", width: 86) {
                        TextField(RadioHelpers.isDigitalSNRMode(mode) ? "-10 / +05" : "59", text: $rstRcvd)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .rstRcvd)
                            .onChange(of: rstRcvd) { _, _ in
                                if focusedField == .rstRcvd { rstRcvdEditedManually = true }
                            }
                    }

                    Spacer(minLength: 0)
                }

                // Row 2: Partner details
                HStack(spacing: 8) {
                    fieldBox("相手の名前", width: 155) {
                        TextField("例: 太郎 / Ken", text: $operatorName)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout)
                            .focused($focusedField, equals: .operatorName)
                    }
                    jccFieldBox(
                        "相手JCC/JCG",
                        text: jccJcg,
                        width: 225,
                        isTentative: partnerLocationState.jccAutoFilled && !jccJcg.isEmpty,
                        tentativeHelp: "相手GLから仮入力されました（中心座標から推定）。自由に編集できます。",
                        isResolving: isResolvingPartnerLocation && partnerLocationState.key == .gridSquare,
                        onApplyArea: { area in
                            partnerLocationState.userEditedQTH()
                            setPartnerLocationField(qth: area)
                            store.showStatus("JCC/JCGから相手QTH「\(area)」を反映しました。")
                        }
                    ) {
                        TextField("数字のみ可 (例: 1101)", text: $jccJcg)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout)
                            .focused($focusedField, equals: .jccJcg)
                            .onChange(of: jccJcg) { _, newValue in
                                handlePartnerJCCChanged(newValue)
                            }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        locationFieldHeader(
                            "相手GL",
                            isTentative: partnerLocationState.glAutoFilled && !gridSquare.isEmpty,
                            tentativeHelp: "相手JCC/JCGから仮入力されました（代表地点）。自由に編集できます。",
                            isResolving: isResolvingPartnerLocation && partnerLocationState.key == .jcc
                        )
                        TextField("PM95tl", text: uppercasedBinding($gridSquare))
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .gridSquare)
                            .onChange(of: gridSquare) { _, newValue in
                                handlePartnerGLChanged(newValue)
                            }
                    }
                    .frame(width: 112, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        locationFieldHeader(
                            "相手QTH",
                            isTentative: partnerLocationState.qthAutoFilled && !qth.isEmpty,
                            tentativeHelp: partnerLocationState.key == .gridSquare
                                ? "相手GLから仮入力されました。自由に編集できます。"
                                : "相手JCC/JCGから仮入力されました。自由に編集できます。",
                            isResolving: isResolvingPartnerLocation && partnerLocationState.key == .gridSquare
                        )
                        TextField("神奈川県横浜市", text: $qth)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout)
                            .focused($focusedField, equals: .qth)
                            .onChange(of: qth) { _, newValue in
                                handlePartnerQTHChanged(newValue)
                            }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                // Row 3: Moving awards, partner rig, memo, QSL card message
                HStack(spacing: 8) {
                    fieldBox("相手POTA", width: 110) {
                        TextField("JP-1234", text: uppercasedBinding($theirPotaRef))
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .theirPotaRef)
                    }
                    fieldBox("相手SOTA", width: 104) {
                        TextField("JA/KN-005", text: uppercasedBinding($sotaRef))
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .sotaRef)
                    }
                    fieldBox("相手リグ", width: 122) {
                        TextField("FT-991A", text: $theirRig)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout)
                            .focused($focusedField, equals: .theirRig)
                    }
                    fieldBox("メモ (COMMENT)") {
                        TextField("交信内容・信号状態など", text: $remarks)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout)
                            .focused($focusedField, equals: .remarks)
                    }
                    fieldBox("QSLカード付記欄 (QSLMSG)") {
                        TextField("TNX FB QSO! 73", text: $qslMessage)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout)
                            .focused($focusedField, equals: .qslMessage)
                    }
                }

                // Row 4: Contest, DX, Zones, IOTA, STATE, Satellite
                HStack(spacing: 5) {
                    fieldBox("コンテスト") {
                        TextField("ALL JA", text: $contestId)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout)
                            .focused($focusedField, equals: .contestId)
                    }
                    .frame(minWidth: 84)

                    fieldBox("送信No", width: 54) {
                        TextField("001", text: $stxString)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .stxString)
                    }
                    fieldBox("受信No", width: 54) {
                        TextField("002", text: $srxString)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .srxString)
                    }
                    fieldBox("その他アワード") {
                        TextField("藩・城・道の駅・WWFF等", text: $otherAward)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout)
                            .focused($focusedField, equals: .otherAward)
                    }
                    .frame(minWidth: 94)

                    fieldBox("DXCC", width: 50) {
                        TextField("339", text: $dxcc)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .dxcc)
                    }
                    fieldBox("大陸", width: 64) {
                        HStack(spacing: 1) {
                            TextField("AS", text: uppercasedBinding($continent))
                                .textFieldStyle(.roundedBorder)
                                .appFont(.callout, design: .monospaced)
                                .focused($focusedField, equals: .continent)
                            Menu {
                                ForEach(RadioHelpers.continents, id: \.self) { cont in
                                    Button(cont) { continent = cont }
                                }
                            } label: {
                                Image(systemName: "chevron.down")
                                    .appFont(.caption2)
                            }
                            .menuStyle(.borderlessButton)
                            .frame(width: 16)
                            .focusable(false)
                        }
                    }
                    fieldBox("ITUzone", width: 52) {
                        TextField("45", text: $ituZone)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .ituZone)
                    }
                    fieldBox("CQzone", width: 52) {
                        TextField("25", text: $cqZone)
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .cqZone)
                    }
                    fieldBox("IOTA", width: 70) {
                        TextField("AS-007", text: uppercasedBinding($iota))
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .iota)
                    }
                    fieldBox("STATE", width: 60) {
                        TextField("CA", text: uppercasedBinding($state))
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .state)
                    }
                    fieldBox("衛星", width: 64) {
                        TextField("RS-44", text: uppercasedBinding($satName))
                            .textFieldStyle(.roundedBorder)
                            .appFont(.callout, design: .monospaced)
                            .focused($focusedField, equals: .satName)
                    }
                }

                if let warning = formWarning {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text(warning)
                            .appFont(.caption)
                            .foregroundStyle(.orange)
                        Spacer()
                    }
                }
                callsignLookupBadgeStrip
            }
            .padding(6)
        } label: {
            Label("交信情報 (TABキーで全項目を移動 / ⌘↩で登録)", systemImage: "square.and.pencil")
                .appFont(.caption, weight: .bold)
        }
    }

    // MARK: - Section 3: QSL Card Options & Action Buttons

    private var qslAndActionsCard: some View {
        GroupBox {
            HStack(spacing: 6) {
                Picker("紙送付", selection: Binding(
                    get: { paperQslMethod },
                    set: { newMethod in
                        paperQslMethod = newMethod
                        if newMethod == .none {
                            if paperQslStatus == .queued { paperQslStatus = .none }
                            if paperQslRcvdStatus == .pending { paperQslRcvdStatus = .none }
                        } else {
                            if paperQslStatus == .none { paperQslStatus = .queued }
                            if paperQslRcvdStatus == .none { paperQslRcvdStatus = .pending }
                        }
                    }
                )) {
                    ForEach(PaperQSLMethod.allCases) { m in
                        Text(m.displayName).tag(m)
                    }
                }
                .labelsHidden()
                .frame(width: 112)
                .focusable(false)

                QSLCompactControl(
                    title: "紙",
                    status: paperQslStatus,
                    rcvdStatus: paperQslRcvdStatus,
                    compact: true,
                    onStatusChange: { next in
                        paperQslStatus = next
                        if next == .none {
                            paperQslMethod = .none
                            if paperQslRcvdStatus == .pending { paperQslRcvdStatus = .none }
                        } else if paperQslMethod == .none {
                            let fallback = store.stationProfile.defaultPaperQslMethod == .none ? .bureau : store.stationProfile.defaultPaperQslMethod
                            paperQslMethod = fallback
                            if paperQslRcvdStatus == .none { paperQslRcvdStatus = .pending }
                        }
                    },
                    onRcvdStatusChange: { paperQslRcvdStatus = $0 }
                )
                .fixedSize()
                Divider().frame(height: 16)
                QSLCompactControl(
                    title: "eQSL",
                    status: eqslStatus,
                    rcvdStatus: eqslRcvdStatus,
                    compact: true,
                    onStatusChange: { eqslStatus = $0 },
                    onRcvdStatusChange: { eqslRcvdStatus = $0 }
                )
                .fixedSize()
                Divider().frame(height: 16)
                QSLCompactControl(
                    title: "LoTW",
                    status: lotwStatus,
                    rcvdStatus: lotwRcvdStatus,
                    compact: true,
                    onStatusChange: { lotwStatus = $0 },
                    onRcvdStatusChange: { lotwRcvdStatus = $0 }
                )
                .fixedSize()
                Divider().frame(height: 16)
                QSLCompactControl(
                    title: "汎用",
                    status: customEqslStatus,
                    rcvdStatus: customEqslRcvdStatus,
                    compact: true,
                    onStatusChange: { customEqslStatus = $0 },
                    onRcvdStatusChange: { customEqslRcvdStatus = $0 }
                )
                .fixedSize()

                TextField("QSL Via", text: $qslVia)
                    .textFieldStyle(.roundedBorder)
                    .appFont(.caption)
                    .frame(width: 84)
                    .focused($focusedField, equals: .qslVia)

                Spacer(minLength: 4)

                if editingID != nil {
                    Button("新規に戻る") {
                        resetPartnerFields(keepStationAndFreq: true)
                        focusedField = .callsign
                    }
                    .controlSize(.regular)
                    .fixedSize()
                    .focusable(false)
                }

                Button("クリア") {
                    resetPartnerFields(keepStationAndFreq: true)
                    focusedField = .callsign
                }
                .keyboardShortcut(.escape, modifiers: [])
                .controlSize(.regular)
                .fixedSize()
                .focusable(false)

                Button(editingID == nil ? "登録して次へ (⌘↩)" : "更新を保存 (⌘↩)") {
                    submitEntry()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)
                .controlSize(.regular)
                .fixedSize()
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
        } label: {
            Label("QSLカードについて", systemImage: "rectangle.and.pencil.and.ellipsis")
                .appFont(.caption, weight: .bold)
        }
    }

    // MARK: - Section 4: Recent QSOs Table

    private var recentQSOsHeaderBar: some View {
        HStack {
            Label("直近の交信ログ (最新 \(recentQSOs.count) / 全 \(store.qsos.count) 件)", systemImage: "clock")
                .appFont(.caption, weight: .bold)
                .foregroundStyle(.secondary)
            if !isRecentQSOsCollapsed {
                Text("※ 行をクリックすると上のフォームで再編集できます")
                    .appFont(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            Button {
                isRecentQSOsCollapsed.toggle()
            } label: {
                Label(
                    isRecentQSOsCollapsed ? "直近ログを表示" : "たたむ",
                    systemImage: isRecentQSOsCollapsed ? "chevron.up" : "chevron.down"
                )
            }
            .controlSize(.small)
            .buttonStyle(.borderless)
            .focusable(false)
            .help(isRecentQSOsCollapsed ? "直近の交信ログ一覧を展開" : "直近の交信ログ一覧を折りたたんで入力欄を広くする")

            Button("全件一覧・検索へ →") {
                store.selectedSection = .logbook
            }
            .controlSize(.small)
            .buttonStyle(.link)
            .focusable(false)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(.bar)
    }

    private var recentQSOsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            recentQSOsHeaderBar

            Divider()

            if recentQSOs.isEmpty {
                VStack(spacing: 8) {
                    Text("まだ交信ログがありません。上の「相手コールサイン」に入力して ⌘↩ で登録できます。")
                        .appFont(.callout)
                        .foregroundStyle(.secondary)
                    Button("サンプルデータを読み込む") {
                        store.loadSampleData()
                    }
                    .controlSize(.small)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Table(recentQSOs, selection: $recentSelection) {
                    Group {
                        TableColumn("日時 (\(store.stationProfile.displayTimezone.shortLabel))") { (qso: QSORecord) in
                            Text(RadioHelpers.formatCompactDateTime(qso.qsoDateTime, timezone: store.stationProfile.displayTimezone))
                                .appFont(.caption2, design: .monospaced)
                                .lineLimit(1)
                                .contentShape(Rectangle())
                                .onTapGesture { loadQSOForEditing(qso) }
                        }
                        .width(min: 90, ideal: 98)

                        TableColumn("コール") { (qso: QSORecord) in
                            Text(qso.callsign)
                                .appFont(.caption, weight: .bold, design: .monospaced)
                                .lineLimit(1)
                                .contentShape(Rectangle())
                                .onTapGesture { loadQSOForEditing(qso) }
                        }
                        .width(min: 74, ideal: 86)

                        TableColumn("回数") { (qso: QSORecord) in
                            let info = store.historyInfo(for: qso.id)
                            Text("\(info.ordinal)回")
                                .appFont(size: 10, weight: info.ordinal > 1 ? .bold : .regular)
                                .padding(.horizontal, info.ordinal > 1 ? 4 : 0)
                                .padding(.vertical, 1)
                                .background(info.ordinal > 1 ? Color.blue.opacity(0.16) : Color.clear, in: RoundedRectangle(cornerRadius: 3))
                                .foregroundStyle(info.ordinal > 1 ? Color.blue : Color.secondary)
                                .contentShape(Rectangle())
                                .onTapGesture { loadQSOForEditing(qso) }
                        }
                        .width(min: 36, ideal: 40)

                        TableColumn("過去バンド") { (qso: QSORecord) in
                            let info = store.historyInfo(for: qso.id)
                            Text(info.pastBands.isEmpty ? "—" : info.pastBands.joined(separator: ","))
                                .appFont(.caption2, design: .monospaced)
                                .foregroundStyle(info.pastBands.isEmpty ? .tertiary : .secondary)
                                .lineLimit(1)
                                .help(info.pastBands.isEmpty ? "初回交信" : "過去の交信バンド: \(info.pastBands.joined(separator: ", "))")
                                .contentShape(Rectangle())
                                .onTapGesture { loadQSOForEditing(qso) }
                        }
                        .width(min: 60, ideal: 78)

                        TableColumn("バンド/周波数") { (qso: QSORecord) in
                            Text(qso.frequencyMHz != nil ? "\(qso.band) \(qso.formattedFrequency)" : qso.band)
                                .appFont(.caption2, design: .monospaced)
                                .lineLimit(1)
                                .contentShape(Rectangle())
                                .onTapGesture { loadQSOForEditing(qso) }
                        }
                        .width(min: 78, ideal: 90)

                        TableColumn("モード") { (qso: QSORecord) in
                            Text(qso.displayMode)
                                .appFont(.caption2, weight: .bold)
                                .lineLimit(1)
                                .contentShape(Rectangle())
                                .onTapGesture { loadQSOForEditing(qso) }
                        }
                        .width(min: 38, ideal: 46)
                    }

                    Group {
                        TableColumn("RST") { (qso: QSORecord) in
                            Text("\(qso.rstSent)/\(qso.rstRcvd)")
                                .appFont(.caption2, design: .monospaced)
                                .lineLimit(1)
                                .contentShape(Rectangle())
                                .onTapGesture { loadQSOForEditing(qso) }
                        }
                        .width(min: 48, ideal: 54)

                        TableColumn("名前") { (qso: QSORecord) in
                            Text(qso.operatorName.isEmpty ? "—" : qso.operatorName)
                                .appFont(.caption2)
                                .foregroundStyle(qso.operatorName.isEmpty ? .tertiary : .primary)
                                .lineLimit(1)
                                .contentShape(Rectangle())
                                .onTapGesture { loadQSOForEditing(qso) }
                        }
                        .width(min: 54, ideal: 70)

                        TableColumn("QTH / JCC") { (qso: QSORecord) in
                            let text = [qso.qth, qso.jccJcg].filter { !$0.isEmpty }.joined(separator: " ")
                            Text(text.isEmpty ? "—" : text)
                                .appFont(.caption2)
                                .foregroundStyle(text.isEmpty ? .tertiary : .primary)
                                .lineLimit(1)
                                .contentShape(Rectangle())
                                .onTapGesture { loadQSOForEditing(qso) }
                        }
                        .width(min: 92, ideal: 128)

                        TableColumn("紙") { (qso: QSORecord) in
                            QSLCompactControl(
                                status: qso.paperQslStatus,
                                rcvdStatus: qso.paperQslRcvdStatus,
                                compact: true,
                                onStatusChange: { store.setPaperQSLStatus(id: qso.id, status: $0) },
                                onRcvdStatusChange: { store.setPaperQSLRcvdStatus(id: qso.id, status: $0) }
                            )
                        }
                        .width(min: 54, ideal: 58)

                        TableColumn("eQSL") { (qso: QSORecord) in
                            QSLCompactControl(
                                status: qso.eqslStatus,
                                rcvdStatus: qso.eqslRcvdStatus,
                                compact: true,
                                onStatusChange: { store.setEQSLStatus(id: qso.id, status: $0) },
                                onRcvdStatusChange: { store.setEQSLRcvdStatus(id: qso.id, status: $0) }
                            )
                        }
                        .width(min: 54, ideal: 58)

                        TableColumn("LoTW") { (qso: QSORecord) in
                            QSLCompactControl(
                                status: qso.lotwStatus,
                                rcvdStatus: qso.lotwRcvdStatus,
                                compact: true,
                                onStatusChange: { store.setLoTWStatus(id: qso.id, status: $0) },
                                onRcvdStatusChange: { store.setLoTWRcvdStatus(id: qso.id, status: $0) }
                            )
                        }
                        .width(min: 54, ideal: 58)
                    }
                }
                .controlSize(.small)
                .contextMenu(forSelectionType: UUID.self) { ids in
                    if ids.count == 1, let id = ids.first,
                       let target = store.qsos.first(where: { $0.id == id }) {
                        Button("フォームで編集") {
                            loadQSOForEditing(target)
                        }
                        Divider()
                    }
                    if !ids.isEmpty {
                        Button(ids.count == 1 ? "削除" : "\(ids.count)件を削除", role: .destructive) {
                            if let editID = editingID, ids.contains(editID) {
                                resetPartnerFields(keepStationAndFreq: true)
                            }
                            store.deleteQSOs(ids: ids)
                            recentSelection.subtract(ids)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Actions & Helpers

    @ViewBuilder
    private var callsignHistorySlot: some View {
        let trimmed = callsign.trimmingCharacters(in: .whitespacesAndNewlines)
        if let editID = editingID {
            let info = store.historyInfo(for: editID)
            VStack(alignment: .leading, spacing: 2) {
                Text(info.pastBands.isEmpty ? "交信回数" : "過去:\(info.pastBands.joined(separator: ","))")
                    .appFont(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .help(info.pastBands.isEmpty ? "初回交信" : "過去の交信バンド: \(info.pastBands.joined(separator: ", "))")
                Text("\(info.ordinal)回目")
                    .appFont(.caption, weight: .bold)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(Color.orange.opacity(0.16), in: RoundedRectangle(cornerRadius: 5))
                    .foregroundStyle(.orange)
                    .frame(height: 28)
            }
        } else if let latest = matchedPreviousQSOs.first {
            let pastBands = RadioHelpers.orderedUniqueBands(from: matchedPreviousQSOs)
            VStack(alignment: .leading, spacing: 2) {
                Text(pastBands.isEmpty ? "交信回数" : "過去:\(pastBands.joined(separator: ","))")
                    .appFont(.caption2, design: .monospaced)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .help(pastBands.isEmpty ? "過去交信あり" : "過去の交信バンド: \(pastBands.joined(separator: ", "))")
                HStack(spacing: 4) {
                    Text("\(matchedPreviousQSOs.count + 1)回目")
                        .appFont(.caption, weight: .bold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .background(Color.blue.opacity(0.16), in: RoundedRectangle(cornerRadius: 5))
                        .foregroundStyle(.blue)
                        .lineLimit(1)
                    Button("補完") {
                        applyPartnerInfo(from: latest)
                    }
                    .controlSize(.small)
                    .buttonStyle(.bordered)
                    .focusable(false)
                }
                .frame(height: 28)
            }
        } else if trimmed.count >= 3 {
            VStack(alignment: .leading, spacing: 2) {
                Text("交信回数")
                    .appFont(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text("1回目")
                    .appFont(.caption, weight: .bold)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(Color.green.opacity(0.14), in: RoundedRectangle(cornerRadius: 5))
                    .foregroundStyle(.green)
                    .frame(height: 28)
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text("交信回数")
                    .appFont(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text("—")
                    .appFont(.caption)
                    .foregroundStyle(.tertiary)
                    .frame(height: 28)
            }
        }
    }

    private func fieldBox<Content: View>(_ label: String, width: CGFloat? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .appFont(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            content()
        }
        .frame(width: width)
        .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
    }

    private func locationFieldHeader(
        _ label: String,
        isTentative: Bool,
        tentativeHelp: String,
        isResolving: Bool
    ) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .appFont(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            if isResolving {
                ProgressView()
                    .controlSize(.mini)
                    .scaleEffect(0.65)
                    .frame(width: 10, height: 10)
            }
            if isTentative {
                Text("仮入力")
                    .appFont(size: 9, weight: .bold)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 0.5)
                    .background(Color.orange.opacity(0.18), in: RoundedRectangle(cornerRadius: 3))
                    .foregroundStyle(.orange)
                    .help(tentativeHelp)
            }
        }
    }

    private func jccFieldBox<Content: View>(
        _ label: String,
        text: String,
        width: CGFloat? = nil,
        isTentative: Bool = false,
        tentativeHelp: String = "",
        isResolving: Bool = false,
        onApplyArea: ((String) -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let detected = RadioHelpers.detectJCCJCGKind(text)
        let resolved = JCCJCGResolver.lookupByCode(text, overrides: store.jccJcgOverrides)
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(label)
                    .appFont(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if isResolving {
                    ProgressView()
                        .controlSize(.mini)
                        .scaleEffect(0.65)
                        .frame(width: 10, height: 10)
                }
                if isTentative {
                    Text("仮入力")
                        .appFont(size: 9, weight: .bold)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 0.5)
                        .background(Color.orange.opacity(0.18), in: RoundedRectangle(cornerRadius: 3))
                        .foregroundStyle(.orange)
                        .help(tentativeHelp)
                }
                if let detected {
                    Text(detected)
                        .appFont(size: 9, weight: .bold)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 0.5)
                        .background(detected == "JCC" ? Color.blue.opacity(0.18) : Color.green.opacity(0.18), in: RoundedRectangle(cornerRadius: 3))
                        .foregroundStyle(detected == "JCC" ? Color.blue : Color.green)
                }
                if let resolved, let onApplyArea {
                    Button {
                        onApplyArea(resolved.fullDisplayName)
                    } label: {
                        Text(resolved.areaName)
                            .appFont(size: 9, weight: .semibold)
                            .lineLimit(1)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 0.5)
                            .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 3))
                            .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)
                    .focusable(false)
                    .help("クリックで相手QTHに「\(resolved.fullDisplayName)」を反映")
                } else if let resolved {
                    Text(resolved.areaName)
                        .appFont(size: 9)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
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

    private func applyDefaultQSLSettings() {
        let p = store.stationProfile
        paperQslStatus = p.defaultPaperQslStatus
        paperQslRcvdStatus = p.defaultPaperQslStatus == .none ? .none : p.defaultPaperQslRcvdStatus
        paperQslMethod = p.defaultPaperQslStatus == .none ? .none : p.defaultPaperQslMethod
        eqslStatus = p.defaultEqslStatus
        eqslRcvdStatus = p.defaultEqslRcvdStatus
        lotwStatus = p.defaultLotwStatus
        lotwRcvdStatus = p.defaultLotwRcvdStatus
        customEqslStatus = p.defaultCustomEqslStatus
        customEqslRcvdStatus = p.defaultCustomEqslRcvdStatus
    }

    private func loadStationDefaults() {
        let p = store.stationProfile
        myCallsign = p.myCallsign
        cancelAndResetMyLocationState()
        setMyLocationField(jcc: p.myJccJcg, gl: p.myGridSquare, qth: p.myQth)
        myRig = p.defaultRig
        myAntenna = p.defaultAntenna
        txPowerText = p.defaultPowerWatts.map { $0.rounded() == $0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? ""
        myPotaRef = p.defaultPotaRef
        mySotaRef = p.defaultSotaRef
        qslMessage = p.defaultQslMessage
    }

    private func saveCurrentStationToProfile() {
        var profile = store.stationProfile
        profile.myCallsign = myCallsign.trimmingCharacters(in: .whitespaces).uppercased()
        profile.myGridSquare = myGridSquare.trimmingCharacters(in: .whitespaces).uppercased()
        profile.myQth = myQth
        let normMyJcc = RadioHelpers.normalizeJCCJCG(myJccJcg)
        if normMyJcc != myJccJcg {
            lastProgrammaticMyJCC = normMyJcc
            myJccJcg = normMyJcc
        }
        profile.myJccJcg = normMyJcc
        profile.defaultRig = myRig
        profile.defaultAntenna = myAntenna
        profile.defaultPowerWatts = Double(txPowerText.trimmingCharacters(in: .whitespaces))
        profile.defaultPotaRef = myPotaRef.trimmingCharacters(in: .whitespaces).uppercased()
        profile.defaultSotaRef = mySotaRef.trimmingCharacters(in: .whitespaces).uppercased()
        profile.defaultQslMessage = qslMessage
        store.saveStationProfile(profile)
    }

    private func applyStationPreset(_ preset: StationPreset) {
        if !preset.myCallsign.isEmpty { myCallsign = preset.myCallsign }
        cancelAndResetMyLocationState()
        setMyLocationField(
            jcc: preset.myJccJcg,
            gl: preset.myGridSquare.isEmpty ? myGridSquare : preset.myGridSquare,
            qth: preset.myQth
        )
        myRig = preset.rig
        myAntenna = preset.antenna
        txPowerText = preset.powerWatts.map { $0.rounded() == $0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? ""
        myPotaRef = preset.potaRef
        mySotaRef = preset.sotaRef
        if !preset.qslMessage.isEmpty { qslMessage = preset.qslMessage }

        if !preset.defaultBand.isEmpty {
            band = preset.defaultBand
        }
        if !preset.defaultMode.isEmpty {
            mode = preset.defaultMode
            let defRST = RadioHelpers.defaultRST(forMode: preset.defaultMode)
            if !rstSentEditedManually { rstSent = defRST }
            if !rstRcvdEditedManually { rstRcvd = defRST }
        }
        if let defFreq = RadioHelpers.defaultFrequency(forBand: band, mode: mode) {
            frequencyText = String(format: "%.3f", defFreq)
        }
        store.recordLastOperatingParams(band: band, frequencyMHz: Double(frequencyText), mode: mode)
        store.showStatus("プリセット「\(preset.name)」を適用しました。")
    }

    private func saveCurrentAsPreset() {
        let trimmed = newPresetName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let preset = StationPreset(
            name: trimmed,
            myCallsign: myCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
            myGridSquare: myGridSquare.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
            myQth: myQth.trimmingCharacters(in: .whitespacesAndNewlines),
            myJccJcg: RadioHelpers.normalizeJCCJCG(myJccJcg),
            rig: myRig.trimmingCharacters(in: .whitespacesAndNewlines),
            antenna: myAntenna.trimmingCharacters(in: .whitespacesAndNewlines),
            powerWatts: Double(txPowerText.trimmingCharacters(in: .whitespaces)),
            potaRef: myPotaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
            sotaRef: mySotaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
            defaultBand: band.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            defaultMode: mode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
            qslMessage: qslMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        store.upsertStationPreset(preset)
        isPresentingSavePresetPopover = false
        newPresetName = ""
    }

    private func syncEntryGeoContext() {
        store.entryGeoContext = ActiveGeoContext(
            callsign: callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
            myGridSquare: myGridSquare.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
            theirGridSquare: gridSquare.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
            theirQth: qth.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    private func applyPendingStationLocation(_ loc: PendingStationLocation) {
        cancelAndResetMyLocationState()
        setMyLocationField(
            jcc: loc.jccJcg.isEmpty ? nil : loc.jccJcg,
            gl: loc.gridSquare.isEmpty ? nil : loc.gridSquare.uppercased(),
            qth: loc.qth.isEmpty ? nil : loc.qth
        )
        if !loc.potaRef.isEmpty {
            myPotaRef = loc.potaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        }
        if !loc.sotaRef.isEmpty {
            mySotaRef = loc.sotaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        }
        let summary = [loc.gridSquare, loc.qth, loc.jccJcg, loc.potaRef, loc.sotaRef].filter { !$0.isEmpty }.joined(separator: " / ")
        store.showStatus("便利ツールから自局位置を反映しました (\(summary))。")
    }

    private func fetchCurrentLocation() {
        guard !isFetchingLocation else { return }
        isFetchingLocation = true
        Task { @MainActor in
            defer { isFetchingLocation = false }
            do {
                let result = try await locationService.fetchCurrentLocation(overrides: store.jccJcgOverrides)
                cancelAndResetMyLocationState()
                setMyLocationField(
                    jcc: result.jccJcg,
                    gl: result.gridSquare.uppercased(),
                    qth: result.qth.isEmpty ? nil : result.qth
                )

                if result.geocodingFailed {
                    store.showStatus("現在地から GL (\(myGridSquare)) を取得しました（住所・JCC/JCGの変換はオフラインまたは失敗のためスキップ）。")
                } else {
                    var summaryParts = ["GL: \(myGridSquare)"]
                    if !result.qth.isEmpty { summaryParts.append(result.qth) }
                    if let jcc = result.jccJcg { summaryParts.append(jcc) }
                    store.showStatus("現在地を反映しました (\(summaryParts.joined(separator: " / ")))。")
                }
            } catch {
                store.errorMessage = error.localizedDescription
            }
        }
    }

    private func stepFrequency(delta: Int) {
        autoStampIfNeeded()
        let cur = Double(frequencyText.trimmingCharacters(in: .whitespaces))
        let next = RadioHelpers.steppedFrequency(from: cur, band: band, mode: mode, deltaSteps: delta)
        frequencyText = String(format: "%.3f", next)
        if let detected = RadioHelpers.band(forFrequencyMHz: next) {
            band = detected
        }
    }

    private func selectModePreset(_ newMode: String) {
        let oldMode = mode
        let curFreq = Double(frequencyText.trimmingCharacters(in: .whitespaces))
        let oldDefault = RadioHelpers.defaultFrequency(forBand: band, mode: oldMode)
        mode = newMode
        let isEmptyOrOldDefault = (curFreq == nil) || (oldDefault.map { abs(curFreq! - $0) < 0.0005 } ?? false)
        if isEmptyOrOldDefault, let newDefault = RadioHelpers.defaultFrequency(forBand: band, mode: newMode) {
            frequencyText = String(format: "%.3f", newDefault)
        }
    }

    private func autoStampIfNeeded() {
        guard editingID == nil, isTimeAuto, !hasAutoStamped else { return }
        stampNow(force: true)
        hasAutoStamped = true
    }

    private func stampNow(force: Bool) {
        guard force || isTimeAuto else { return }
        let now = Date()
        setDateTimeFields(from: now, timezone: activeTimezone)
    }

    private func setDateTimeFields(from date: Date, timezone: DisplayTimezone) {
        isProgrammaticTimeUpdate = true
        dateText = RadioHelpers.formatDateOnly(date, timezone: timezone)
        timeText = RadioHelpers.formatTimeOnly(date, timezone: timezone)
        DispatchQueue.main.async {
            isProgrammaticTimeUpdate = false
        }
    }

    private func parseDateTimeFields() -> Date? {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = activeTimezone.timeZone
        let dClean = dateText.trimmingCharacters(in: .whitespacesAndNewlines)
        let tClean = timeText.trimmingCharacters(in: .whitespacesAndNewlines)
        for fmt in ["yyyy-MM-dd HH:mm", "yyyy/MM/dd HH:mm", "yyyyMMdd HHmm", "yyyy-MM-dd HHmm"] {
            df.dateFormat = fmt
            if let parsed = df.date(from: "\(dClean) \(tClean)") {
                return parsed
            }
        }
        return nil
    }

    private func switchTimezone() {
        let current = parseDateTimeFields() ?? Date()
        useUTC.toggle()
        setDateTimeFields(from: current, timezone: activeTimezone)
    }

    private func applyPartnerInfo(from prev: QSORecord) {
        if operatorName.isEmpty { operatorName = prev.operatorName }
        let nextJCC: String? = (jccJcg.isEmpty || partnerLocationState.jccAutoFilled) && !prev.jccJcg.isEmpty ? prev.jccJcg : nil
        let nextGL: String? = (gridSquare.isEmpty || partnerLocationState.glAutoFilled) && !prev.gridSquare.isEmpty ? prev.gridSquare.uppercased() : nil
        let nextQTH: String? = (qth.isEmpty || partnerLocationState.qthAutoFilled) && !prev.qth.isEmpty ? prev.qth : nil
        cancelAndResetPartnerLocationState()
        setPartnerLocationField(jcc: nextJCC, gl: nextGL, qth: nextQTH)
        if theirRig.isEmpty { theirRig = prev.theirRig }
        if theirPotaRef.isEmpty { theirPotaRef = prev.theirPotaRef }
        if otherAward.isEmpty { otherAward = prev.otherAward }
        if dxcc.isEmpty { dxcc = prev.dxcc }
        if continent.isEmpty { continent = prev.continent }
        if ituZone.isEmpty { ituZone = prev.ituZone }
        if cqZone.isEmpty { cqZone = prev.cqZone }
        if iota.isEmpty { iota = prev.iota }
        if state.isEmpty { state = prev.state }
        if qslVia.isEmpty { qslVia = prev.qslVia }
        store.showStatus("\(prev.callsign) の過去交信から相手情報を補完しました。")
    }

    private func loadQSOForEditing(_ qso: QSORecord) {
        editingID = qso.id
        editingCreatedAt = qso.createdAt
        myCallsign = qso.myCallsign.isEmpty ? store.stationProfile.myCallsign : qso.myCallsign
        cancelAndResetMyLocationState()
        setMyLocationField(jcc: qso.myJccJcg, gl: qso.myGridSquare, qth: qso.myQth)
        myRig = qso.myRig
        myAntenna = qso.myAntenna
        txPowerText = qso.txPowerWatts.map { $0.rounded() == $0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? ""
        myPotaRef = qso.myPotaRef
        mySotaRef = qso.mySotaRef

        isTimeAuto = false
        hasAutoStamped = true
        setDateTimeFields(from: qso.qsoDateTime, timezone: activeTimezone)

        callsign = qso.callsign
        frequencyText = qso.frequencyMHz.map { String(format: "%.3f", $0) } ?? ""
        band = qso.band
        mode = qso.displayMode
        rstSent = qso.rstSent
        rstRcvd = qso.rstRcvd
        rstSentEditedManually = true
        rstRcvdEditedManually = true

        operatorName = qso.operatorName
        cancelAndResetPartnerLocationState()
        setPartnerLocationField(jcc: qso.jccJcg, gl: qso.gridSquare, qth: qso.qth)
        theirPotaRef = qso.theirPotaRef
        sotaRef = qso.sotaRef
        contestId = qso.contestId
        stxString = qso.stxString
        srxString = qso.srxString
        otherAward = qso.otherAward
        dxcc = qso.dxcc
        continent = qso.continent
        ituZone = qso.ituZone
        cqZone = qso.cqZone
        iota = qso.iota
        state = qso.state
        satName = qso.satName
        theirRig = qso.theirRig
        remarks = qso.remarks
        qslMessage = qso.qslMessage
        qslVia = qso.qslVia

        paperQslMethod = qso.paperQslMethod
        paperQslStatus = qso.paperQslStatus
        paperQslRcvdStatus = qso.paperQslRcvdStatus
        eqslStatus = qso.eqslStatus
        eqslRcvdStatus = qso.eqslRcvdStatus
        lotwStatus = qso.lotwStatus
        lotwRcvdStatus = qso.lotwRcvdStatus
        customEqslStatus = qso.customEqslStatus
        customEqslRcvdStatus = qso.customEqslRcvdStatus
        formWarning = nil
    }

    private func resetPartnerFields(keepStationAndFreq: Bool) {
        editingID = nil
        editingCreatedAt = nil
        callsign = ""
        operatorName = ""
        cancelAndResetPartnerLocationState()
        setPartnerLocationField(jcc: "", gl: "", qth: "")
        theirPotaRef = ""
        sotaRef = ""
        theirRig = ""
        stxString = ""
        srxString = ""
        otherAward = ""
        dxcc = ""
        continent = ""
        ituZone = ""
        cqZone = ""
        iota = ""
        state = ""
        remarks = ""
        qslVia = ""
        qslMessage = store.stationProfile.defaultQslMessage
        callsignLookupTask?.cancel()
        callsignLookupTask = nil
        isLookingUpCallsign = false
        lastLookupSummary = nil
        lastLookupCallsign = ""

        let defRST = RadioHelpers.defaultRST(forMode: mode)
        rstSent = defRST
        rstRcvd = defRST
        rstSentEditedManually = false
        rstRcvdEditedManually = false

        applyDefaultQSLSettings()

        hasAutoStamped = false
        isTimeAuto = true
        stampNow(force: true)
        formWarning = nil

        if !keepStationAndFreq {
            loadStationDefaults()
            let initial = store.resolvedInitialOperatingParams()
            band = initial.band
            mode = initial.mode
            frequencyText = initial.frequencyMHz.map { String(format: "%.3f", $0) } ?? ""
            let resetRST = RadioHelpers.defaultRST(forMode: initial.mode)
            rstSent = resetRST
            rstRcvd = resetRST
            contestId = ""
            satName = ""
        }
    }

    private func submitEntry() {
        let trimmedCall = callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !trimmedCall.isEmpty else {
            formWarning = "相手コールサインを入力してください。"
            focusedField = .callsign
            return
        }
        guard let qsoDate = parseDateTimeFields() else {
            formWarning = "日時フォーマットを確認してください（例: 2026-12-30 00:05）。"
            focusedField = .dateText
            return
        }
        formWarning = nil

        let rawMode = mode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let outMode: String
        let outSubmode: String
        if rawMode == "FT4" {
            outMode = "MFSK"; outSubmode = "FT4"
        } else if rawMode == "JS8" {
            outMode = "MFSK"; outSubmode = "JS8"
        } else if rawMode == "USB" || rawMode == "LSB" {
            outMode = "SSB"; outSubmode = rawMode
        } else {
            outMode = rawMode.isEmpty ? "SSB" : rawMode; outSubmode = ""
        }

        let now = Date()
        let existingRecord = editingID.flatMap { id in store.qsos.first(where: { $0.id == id }) }

        let normalizedJcc = RadioHelpers.normalizeJCCJCG(jccJcg)
        let normalizedMyJcc = RadioHelpers.normalizeJCCJCG(myJccJcg)
        jccJcg = normalizedJcc
        myJccJcg = normalizedMyJcc

        let normalizedRstSent = RadioHelpers.normalizeRST(rstSent, forMode: rawMode)
        let normalizedRstRcvd = RadioHelpers.normalizeRST(rstRcvd, forMode: rawMode)
        rstSent = normalizedRstSent
        rstRcvd = normalizedRstRcvd

        let parsedFreq = Double(frequencyText.trimmingCharacters(in: .whitespaces))
        let cleanBand = band.trimmingCharacters(in: .whitespaces).lowercased()

        let record = QSORecord(
            id: editingID ?? UUID(),
            callsign: trimmedCall,
            qsoDateTime: qsoDate,
            qsoEndDateTime: recordEndTime ? (existingRecord?.qsoEndDateTime ?? max(qsoDate, now)) : existingRecord?.qsoEndDateTime,
            frequencyMHz: parsedFreq,
            band: cleanBand,
            mode: outMode,
            submode: outSubmode,
            rstSent: normalizedRstSent,
            rstRcvd: normalizedRstRcvd,
            txPowerWatts: Double(txPowerText.trimmingCharacters(in: .whitespaces)),
            operatorName: operatorName,
            qth: qth,
            gridSquare: gridSquare,
            jccJcg: normalizedJcc,
            myRig: myRig,
            myAntenna: myAntenna,
            myQth: myQth,
            myJccJcg: normalizedMyJcc,
            myGridSquare: myGridSquare,
            myCallsign: myCallsign,
            myPotaRef: myPotaRef,
            theirPotaRef: theirPotaRef,
            theirRig: theirRig,
            sotaRef: sotaRef,
            mySotaRef: mySotaRef,
            contestId: contestId,
            stxString: stxString,
            srxString: srxString,
            dxcc: dxcc,
            country: existingRecord?.country ?? "",
            continent: continent,
            ituZone: ituZone,
            cqZone: cqZone,
            iota: iota,
            state: state,
            satName: satName,
            otherAward: otherAward,
            qslVia: qslVia,
            qslMessage: qslMessage,
            remarks: remarks,
            sourceApp: existingRecord?.sourceApp ?? "QSLnote",
            paperQslQueued: paperQslStatus == .queued,
            paperQslSent: paperQslStatus == .sent,
            paperQslSentDate: paperQslStatus == .sent ? (existingRecord?.paperQslSentDate ?? now) : nil,
            paperQslRcvdPending: paperQslRcvdStatus == .pending,
            paperQslRcvd: paperQslRcvdStatus == .received,
            paperQslRcvdDate: paperQslRcvdStatus == .received ? (existingRecord?.paperQslRcvdDate ?? now) : nil,
            paperQslMethod: paperQslStatus == .none ? .none : paperQslMethod,
            eqslQueued: eqslStatus == .queued,
            eqslSent: eqslStatus == .sent,
            eqslSentDate: eqslStatus == .sent ? (existingRecord?.eqslSentDate ?? now) : nil,
            eqslRcvdPending: eqslRcvdStatus == .pending,
            eqslRcvd: eqslRcvdStatus == .received,
            eqslRcvdDate: eqslRcvdStatus == .received ? (existingRecord?.eqslRcvdDate ?? now) : nil,
            lotwQueued: lotwStatus == .queued,
            lotwSent: lotwStatus == .sent,
            lotwSentDate: lotwStatus == .sent ? (existingRecord?.lotwSentDate ?? now) : nil,
            lotwRcvdPending: lotwRcvdStatus == .pending,
            lotwRcvd: lotwRcvdStatus == .received,
            lotwRcvdDate: lotwRcvdStatus == .received ? (existingRecord?.lotwRcvdDate ?? now) : nil,
            customEqslQueued: customEqslStatus == .queued,
            customEqslSent: customEqslStatus == .sent,
            customEqslSentDate: customEqslStatus == .sent ? (existingRecord?.customEqslSentDate ?? now) : nil,
            customEqslRcvdPending: customEqslRcvdStatus == .pending,
            customEqslRcvd: customEqslRcvdStatus == .received,
            customEqslRcvdDate: customEqslRcvdStatus == .received ? (existingRecord?.customEqslRcvdDate ?? now) : nil,
            extraAdifFields: existingRecord?.extraAdifFields ?? [:],
            createdAt: editingCreatedAt ?? now,
            updatedAt: now
        )

        let wasEditing = editingID != nil
        store.upsertQSO(record)
        store.recordLastOperatingParams(band: cleanBand, frequencyMHz: parsedFreq, mode: rawMode.isEmpty ? "SSB" : rawMode)
        store.showStatus(wasEditing ? "\(record.callsign) の交信を更新しました。" : "\(record.callsign) との交信を登録しました。")
        resetPartnerFields(keepStationAndFreq: true)
        focusedField = .callsign
    }

    private func phoneticToggleButton(_ target: PhoneticCheatSheetMode) -> some View {
        let isActive = (activePhoneticSheet == target)
        return Button {
            if isActive {
                if target == .cw {
                    cwService.stop()
                }
                activePhoneticSheet = nil
            } else {
                activePhoneticSheet = target
            }
        } label: {
            HStack(spacing: 3) {
                if target == .cw && cwService.isRunning {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 6, height: 6)
                }
                Text(target.rawValue)
                    .appFont(.caption2, weight: .bold)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                isActive ? Color.accentColor : Color(nsColor: .controlBackgroundColor),
                in: RoundedRectangle(cornerRadius: 5)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5)
                    .strokeBorder(
                        isActive ? Color.accentColor : Color.primary.opacity(0.45),
                        lineWidth: 0.8
                    )
            )
            .foregroundStyle(isActive ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help({
            switch target {
            case .english: return "右サイドに欧文フォネティックのカンペを表示/非表示"
            case .japanese: return "右サイドに和文通話表のカンペを表示/非表示"
            case .cw: return "右サイドにマイク入力CW（モールス）デコーダを表示/非表示"
            case .contest: return "右サイドにJARLコンテストナンバー作成カンペ（別表・電力区分）を表示/非表示"
            }
        }())
    }

    // MARK: - Callsign Lookup & Offline DXCC / Membership Badges

    @ViewBuilder
    private var callsignLookupActionsSlot: some View {
        let settings = store.stationProfile.lookupSettings
        let trimmed = callsign.trimmingCharacters(in: .whitespacesAndNewlines)
        let canQuery = trimmed.count >= 3 && settings.hasAnyOnlineProviderEnabled
        VStack(alignment: .leading, spacing: 2) {
            Text("照会")
                .appFont(.caption2)
                .foregroundStyle(.secondary)
            HStack(spacing: 3) {
                Button {
                    performCallsignLookup()
                } label: {
                    if isLookingUpCallsign {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "magnifyingglass")
                    }
                }
                .controlSize(.small)
                .buttonStyle(.bordered)
                .disabled(!canQuery || isLookingUpCallsign)
                .focusable(false)
                .help(settings.hasAnyOnlineProviderEnabled ? "有効な照会先 (QRZ / HamQTH / 総務省API) から相手情報を補完" : "自局設定でオンライン照会を有効にしてください")

                if settings.showQRZWebButton {
                    Button("QRZ") {
                        if let url = CallsignLookupExternalLinks.qrzWebURL(for: callsign) {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .controlSize(.small)
                    .buttonStyle(.bordered)
                    .disabled(trimmed.count < 3)
                    .focusable(false)
                    .help("QRZ.com のコールサインページをブラウザで開く（無料アカウントで閲覧可）")
                }
            }
            .frame(height: 28)
        }
    }

    @ViewBuilder
    private var callsignLookupBadgeStrip: some View {
        let settings = store.stationProfile.lookupSettings
        let trimmed = callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let membership = trimmed.count >= 3 ? store.callsignLookupService.membershipStatus(for: trimmed) : (lotwLastUpload: nil, isEQSLAG: false)
        let showLoTW = settings.enableLoTWUserBadge && membership.lotwLastUpload != nil
        let showEQSL = settings.enableEQSLMemberBadge && membership.isEQSLAG
        let showSummary = (lastLookupSummary != nil && !(lastLookupSummary ?? "").isEmpty)

        if showLoTW || showEQSL || showSummary {
            HStack(spacing: 6) {
                if showLoTW, let date = membership.lotwLastUpload {
                    let ym = String(date.prefix(7))
                    Text("LoTW (\(ym))")
                        .appFont(size: 10, weight: .bold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Color.green.opacity(0.16), in: Capsule())
                        .foregroundStyle(.green)
                        .help("LoTW 最終アップロード日: \(date)")
                }
                if showEQSL {
                    Text("eQSL AG")
                        .appFont(size: 10, weight: .bold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Color.blue.opacity(0.16), in: Capsule())
                        .foregroundStyle(.blue)
                        .help("eQSL Authenticity Guaranteed 登録局")
                }
                if let summary = lastLookupSummary, !summary.isEmpty {
                    Text(summary)
                        .appFont(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .help(summary)
                }
                Spacer()
            }
        }
    }

    private func handleCallsignChangedForOfflineHelpers(oldVal: String, newVal: String) {
        let trimmed = newVal.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard editingID == nil else { return }
        if trimmed != lastLookupCallsign {
            lastLookupSummary = nil
        }
        guard trimmed.count >= 3 else { return }
        let settings = store.stationProfile.lookupSettings

        if settings.enableCTYAutoFill, let cty = store.callsignLookupService.offlineCTYResult(for: trimmed) {
            if dxcc.isEmpty && !cty.dxcc.isEmpty { dxcc = cty.dxcc }
            if continent.isEmpty && !cty.continent.isEmpty { continent = cty.continent }
            if cqZone.isEmpty && !cty.cqZone.isEmpty { cqZone = cty.cqZone }
            if ituZone.isEmpty && !cty.ituZone.isEmpty { ituZone = cty.ituZone }
        }

        if settings.autoAdjustQSLStatusFromBadges {
            let member = store.callsignLookupService.membershipStatus(for: trimmed)
            if store.callsignLookupService.hasLoTWCache && member.lotwLastUpload == nil && lotwStatus == .queued {
                lotwStatus = .none
            }
            if store.callsignLookupService.hasEQSLCache && !member.isEQSLAG && eqslStatus == .queued {
                eqslStatus = .none
            }
        }
    }

    private func performCallsignLookup() {
        let targetCall = callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard targetCall.count >= 3 else { return }
        let settings = store.stationProfile.lookupSettings
        callsignLookupTask?.cancel()
        isLookingUpCallsign = true
        lastLookupSummary = nil
        lastLookupCallsign = targetCall

        callsignLookupTask = Task { @MainActor in
            let result = await store.callsignLookupService.lookup(
                callsign: targetCall,
                settings: settings,
                overrides: store.jccJcgOverrides
            )
            guard !Task.isCancelled else { return }
            isLookingUpCallsign = false
            let currentCall = callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard currentCall == targetCall else { return }

            if let result, !result.isEmpty {
                applyCallsignLookupResult(result, forCallsign: targetCall, settings: settings)
            } else if let err = store.callsignLookupService.lastLookupError {
                lastLookupSummary = "照会エラー: \(err)"
            } else {
                lastLookupSummary = "該当情報が見つかりませんでした。"
            }
        }
    }

    private func applyCallsignLookupResult(
        _ result: CallsignLookupResult,
        forCallsign targetCall: String,
        settings: CallsignLookupSettings
    ) {
        if operatorName.isEmpty && !result.name.isEmpty { operatorName = result.name }
        if dxcc.isEmpty && !result.dxcc.isEmpty { dxcc = result.dxcc }
        if continent.isEmpty && !result.continent.isEmpty { continent = result.continent }
        if cqZone.isEmpty && !result.cqZone.isEmpty { cqZone = result.cqZone }
        if ituZone.isEmpty && !result.ituZone.isEmpty { ituZone = result.ituZone }
        if iota.isEmpty && !result.iota.isEmpty { iota = result.iota }
        if state.isEmpty && !result.state.isEmpty { state = result.state }
        if qslVia.isEmpty && !result.qslVia.isEmpty { qslVia = result.qslVia }

        let onlyMICOrOffline = result.sources.allSatisfy { $0 == "総務省API" || $0 == "cty.dat" || $0 == "内蔵DXCC" }
        let skipPortableMIC = onlyMICOrOffline
            && result.sources.contains("総務省API")
            && CallsignLookupParsers.isPortableCallsign(targetCall)
            && settings.skipMICForPortableCallsigns

        var appliedLocation = false
        if !skipPortableMIC {
            let nextJCC: String? = (jccJcg.isEmpty || partnerLocationState.jccAutoFilled) && !result.jccJcg.isEmpty ? result.jccJcg : nil
            let nextGL: String? = (gridSquare.isEmpty || partnerLocationState.glAutoFilled) && !result.gridSquare.isEmpty ? result.gridSquare.uppercased() : nil
            let nextQTH: String? = (qth.isEmpty || partnerLocationState.qthAutoFilled) && !result.qth.isEmpty ? result.qth : nil
            if nextJCC != nil || nextGL != nil || nextQTH != nil {
                setPartnerLocationField(jcc: nextJCC, gl: nextGL, qth: nextQTH)
                appliedLocation = true
                if let jcc = nextJCC, gridSquare.isEmpty {
                    let update = partnerLocationState.userEditedJCC(
                        jcc,
                        currentGL: gridSquare,
                        currentQTH: qth,
                        overrides: store.jccJcgOverrides
                    )
                    schedulePartnerLookup(update.lookupRequest)
                }
            }
        }

        let srcLabel = result.sources.joined(separator: " / ")
        if skipPortableMIC && !result.qth.isEmpty {
            let ref = [result.qth, result.jccJcg].filter { !$0.isEmpty }.joined(separator: " ")
            lastLookupSummary = "\(srcLabel)（移動局のため常置場所は参考表示）: \(ref)"
        } else if appliedLocation || !result.name.isEmpty {
            lastLookupSummary = "\(srcLabel) から空欄を補完しました。"
        } else if !result.licenseNote.isEmpty {
            lastLookupSummary = "\(srcLabel): \(result.licenseNote)"
        } else {
            lastLookupSummary = "\(srcLabel) 照会済"
        }
    }

    // MARK: - Bidirectional Location Auto-Fill Helpers

    private func setPartnerLocationField(jcc: String? = nil, gl: String? = nil, qth: String? = nil) {
        if let jcc, jcc != self.jccJcg {
            lastProgrammaticPartnerJCC = jcc
            self.jccJcg = jcc
        }
        if let gl {
            let up = gl.uppercased()
            if up != self.gridSquare {
                lastProgrammaticPartnerGL = up
                self.gridSquare = up
            }
        }
        if let qth, qth != self.qth {
            lastProgrammaticPartnerQTH = qth
            self.qth = qth
        }
    }

    private func setMyLocationField(jcc: String? = nil, gl: String? = nil, qth: String? = nil) {
        if let jcc, jcc != self.myJccJcg {
            lastProgrammaticMyJCC = jcc
            self.myJccJcg = jcc
        }
        if let gl {
            let up = gl.uppercased()
            if up != self.myGridSquare {
                lastProgrammaticMyGL = up
                self.myGridSquare = up
            }
        }
        if let qth, qth != self.myQth {
            lastProgrammaticMyQTH = qth
            self.myQth = qth
        }
    }

    private func cancelAndResetPartnerLocationState() {
        partnerLocationLookupTask?.cancel()
        partnerLocationLookupTask = nil
        isResolvingPartnerLocation = false
        partnerLocationState.reset()
    }

    private func cancelAndResetMyLocationState() {
        myLocationLookupTask?.cancel()
        myLocationLookupTask = nil
        isResolvingMyLocation = false
        myLocationState.reset()
    }

    private func handlePartnerJCCChanged(_ newValue: String) {
        if lastProgrammaticPartnerJCC == newValue {
            lastProgrammaticPartnerJCC = nil
            return
        }
        let update = partnerLocationState.userEditedJCC(
            newValue,
            currentGL: gridSquare,
            currentQTH: qth,
            overrides: store.jccJcgOverrides
        )
        setPartnerLocationField(gl: update.gridSquare, qth: update.qth)
        schedulePartnerLookup(update.lookupRequest)
    }

    private func handlePartnerGLChanged(_ newValue: String) {
        if lastProgrammaticPartnerGL == newValue {
            lastProgrammaticPartnerGL = nil
            return
        }
        let update = partnerLocationState.userEditedGridSquare(
            newValue,
            currentJCC: jccJcg,
            currentQTH: qth
        )
        setPartnerLocationField(jcc: update.jccJcg, qth: update.qth)
        schedulePartnerLookup(update.lookupRequest)
    }

    private func handlePartnerQTHChanged(_ newValue: String) {
        if lastProgrammaticPartnerQTH == newValue {
            lastProgrammaticPartnerQTH = nil
            return
        }
        partnerLocationState.userEditedQTH()
    }

    private func schedulePartnerLookup(_ request: LocationLookupRequest) {
        partnerLocationLookupTask?.cancel()
        partnerLocationLookupTask = nil

        switch request {
        case .none:
            isResolvingPartnerLocation = false
        case .gridSquareFromJCC(let gen, _, let primaryAddress, let fallbackAddress):
            isResolvingPartnerLocation = true
            partnerLocationLookupTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(400))
                guard !Task.isCancelled else { return }
                let resolvedGL = await locationLookupService.lookupGridSquare(
                    primaryAddress: primaryAddress,
                    fallbackAddress: fallbackAddress
                )
                guard !Task.isCancelled else { return }
                if partnerLocationState.generation == gen {
                    isResolvingPartnerLocation = false
                }
                if let resolvedGL,
                   let nextGL = partnerLocationState.applyGridSquareLookupResult(
                       generation: gen,
                       resolvedGL: resolvedGL,
                       currentGL: gridSquare
                   ) {
                    setPartnerLocationField(gl: nextGL)
                }
            }
        case .jccAndQTHFromGridSquare(let gen, let gl, let bounds):
            isResolvingPartnerLocation = true
            let overrides = store.jccJcgOverrides
            partnerLocationLookupTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                guard !Task.isCancelled else { return }
                let resolved = await locationLookupService.reverseLookupGridSquare(
                    gl,
                    bounds: bounds,
                    overrides: overrides
                )
                guard !Task.isCancelled else { return }
                if partnerLocationState.generation == gen {
                    isResolvingPartnerLocation = false
                }
                guard let resolved else { return }
                let applied = partnerLocationState.applyReverseGLLookupResult(
                    generation: gen,
                    resolvedJCC: resolved.jccJcg,
                    resolvedQTH: resolved.qth,
                    currentJCC: jccJcg,
                    currentQTH: qth
                )
                if applied.didChange {
                    setPartnerLocationField(jcc: applied.jcc, qth: applied.qth)
                }
            }
        }
    }

    private func handleMyJCCChanged(_ newValue: String) {
        if lastProgrammaticMyJCC == newValue {
            lastProgrammaticMyJCC = nil
            return
        }
        let update = myLocationState.userEditedJCC(
            newValue,
            currentGL: myGridSquare,
            currentQTH: myQth,
            overrides: store.jccJcgOverrides
        )
        setMyLocationField(gl: update.gridSquare, qth: update.qth)
        scheduleMyLookup(update.lookupRequest)
    }

    private func handleMyGLChanged(_ newValue: String) {
        if lastProgrammaticMyGL == newValue {
            lastProgrammaticMyGL = nil
            return
        }
        let update = myLocationState.userEditedGridSquare(
            newValue,
            currentJCC: myJccJcg,
            currentQTH: myQth
        )
        setMyLocationField(jcc: update.jccJcg, qth: update.qth)
        scheduleMyLookup(update.lookupRequest)
    }

    private func handleMyQTHChanged(_ newValue: String) {
        if lastProgrammaticMyQTH == newValue {
            lastProgrammaticMyQTH = nil
            return
        }
        myLocationState.userEditedQTH()
    }

    private func scheduleMyLookup(_ request: LocationLookupRequest) {
        myLocationLookupTask?.cancel()
        myLocationLookupTask = nil

        switch request {
        case .none:
            isResolvingMyLocation = false
        case .gridSquareFromJCC(let gen, _, let primaryAddress, let fallbackAddress):
            isResolvingMyLocation = true
            myLocationLookupTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(400))
                guard !Task.isCancelled else { return }
                let resolvedGL = await locationLookupService.lookupGridSquare(
                    primaryAddress: primaryAddress,
                    fallbackAddress: fallbackAddress
                )
                guard !Task.isCancelled else { return }
                if myLocationState.generation == gen {
                    isResolvingMyLocation = false
                }
                if let resolvedGL,
                   let nextGL = myLocationState.applyGridSquareLookupResult(
                       generation: gen,
                       resolvedGL: resolvedGL,
                       currentGL: myGridSquare
                   ) {
                    setMyLocationField(gl: nextGL)
                }
            }
        case .jccAndQTHFromGridSquare(let gen, let gl, let bounds):
            isResolvingMyLocation = true
            let overrides = store.jccJcgOverrides
            myLocationLookupTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                guard !Task.isCancelled else { return }
                let resolved = await locationLookupService.reverseLookupGridSquare(
                    gl,
                    bounds: bounds,
                    overrides: overrides
                )
                guard !Task.isCancelled else { return }
                if myLocationState.generation == gen {
                    isResolvingMyLocation = false
                }
                guard let resolved else { return }
                let applied = myLocationState.applyReverseGLLookupResult(
                    generation: gen,
                    resolvedJCC: resolved.jccJcg,
                    resolvedQTH: resolved.qth,
                    currentJCC: myJccJcg,
                    currentQTH: myQth
                )
                if applied.didChange {
                    setMyLocationField(jcc: applied.jcc, qth: applied.qth)
                }
            }
        }
    }
}
