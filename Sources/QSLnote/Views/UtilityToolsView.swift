import SwiftUI
import AppKit
import MapKit
import CoreLocation
import QSLnoteCore
import QSLnoteShared

public struct UtilityToolsView: View {
    @Bindable var store: LogbookStore
    @ViewState private var selectedTab: Int = 0

    // Tab 0: Map GL Picker
    @ViewState private var mapLatitude: Double = 35.681236
    @ViewState private var mapLongitude: Double = 139.767125
    @ViewState private var mapSpanDelta: Double = 0.08
    @ViewState private var cameraMoveToken: UUID = UUID()
    @ViewState private var mapSearchQuery: String = ""
    @ViewState private var mapGLJumpText: String = ""
    @ViewState private var mapQTH: String = ""
    @ViewState private var mapJCCJCG: String = ""
    @ViewState private var mapIsLoading: Bool = false
    @ViewState private var mapGeocodingNote: String?
    @ViewState private var geocodeTask: Task<Void, Never>?
    @ViewState private var locationService = CurrentLocationService()
    @ViewState private var didInitializeMap: Bool = false

    // Tab 1: POTA / SOTA Nearby Finder
    private var awardService: AwardCatalogService { store.awardCatalogService }
    @ViewState private var awardLatitude: Double = 35.681236
    @ViewState private var awardLongitude: Double = 139.767125
    @ViewState private var awardOriginLabel: String = "初期位置"
    @ViewState private var awardGLJumpText: String = ""
    @ViewState private var awardProgramTag: Int = 0 // 0 = all, 1 = POTA, 2 = SOTA
    @ViewState private var awardRadiusKm: Double = 50 // 0 = unlimited
    @ViewState private var awardSearchQuery: String = ""
    @ViewState private var awardLocating: Bool = false
    @ViewState private var didInitializeAwardCenter: Bool = false

    // Tab 2: JCC/JCG lookup
    @ViewState private var jccQuery: String = ""

    // Tab 3: Distance / Azimuth / Wavelength
    @ViewState private var fromGL: String = "PM95vq"
    @ViewState private var toGL: String = "PM74rq"
    @ViewState private var calcFreqText: String = "433.000"

    // Tab 4: Callsign helper & phonetic cheat sheets
    @ViewState private var callsignQuery: String = ""
    @ViewState private var phoneticInputMode: Int = 0 // 0 = 欧文 (ITU), 1 = 和文 (カナ)
    @ViewState private var morseCheatSheetMode: Int = 0 // 0 = 欧文 (ITU), 1 = 和文 (五十音)
    @ViewState private var showMorseCheatSheetInDecoder: Bool = false
    @ViewState private var isPresentingBandPlanEditor: Bool = false

    // Tab 5: Microphone CW Decoder
    @ViewState private var cwService = CWDecoderAudioService()

    public init(store: LogbookStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Picker("ツール", selection: $selectedTab) {
                    Text("地図からGL取得").tag(0)
                    Text("POTA / SOTA 近傍").tag(1)
                    Text("JCC/JCG 逆引き").tag(2)
                    Text("距離方位・波長・時計").tag(3)
                    Text("通話表・コール補助").tag(4)
                    Text("モールスデコーダ").tag(5)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 920)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.bar)

            Divider()

            switch selectedTab {
            case 0:
                mapGLPickerTab
            case 1:
                nearbyAwardsTab
            case 2:
                jccLookupTab
            case 3:
                calcAndClockTab
            case 4:
                callsignHelperTab
            default:
                cwDecoderTab
            }
        }
        .navigationTitle("便利ツール")
        .sheet(isPresented: $isPresentingBandPlanEditor) {
            BandPlanEditorSheet(store: store)
                .appTextScaling(store.uiTextSize)
        }
        .onDisappear {
            cwService.stop()
        }
        .onAppear {
            if !didInitializeMap {
                didInitializeMap = true
                let myGL = store.stationProfile.myGridSquare.trimmingCharacters(in: .whitespacesAndNewlines)
                if let bounds = RadioHelpers.coordinates(forGridSquare: myGL) {
                    fromGL = myGL.uppercased()
                    setMapPin(lat: bounds.centerLat, lon: bounds.centerLon, span: 0.08, moveCamera: true)
                } else {
                    setMapPin(lat: mapLatitude, lon: mapLongitude, span: 0.12, moveCamera: true)
                }
            }
        }
    }

    // MARK: - Tab 0: Interactive Map GL / QTH / JCC Picker

    private var mapGLPickerTab: some View {
        let currentGL = RadioHelpers.gridSquare(latitude: mapLatitude, longitude: mapLongitude).uppercased()
        let gridBounds = RadioHelpers.coordinates(forGridSquare: currentGL)

        return VStack(spacing: 0) {
            // Search & jump toolbar
            HStack(spacing: 8) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("地名・駅名・山頂を検索 (例: 高尾山 / 富士山)", text: $mapSearchQuery)
                        .textFieldStyle(.plain)
                        .onSubmit { performMapSearch() }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 6))

                Button("検索") { performMapSearch() }
                    .controlSize(.small)
                    .disabled(mapSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || mapIsLoading)

                Divider().frame(height: 18)

                TextField("GL移動 (例: PM95tq)", text: $mapGLJumpText)
                    .textFieldStyle(.roundedBorder)
                    .appFont(.callout, design: .monospaced)
                    .frame(width: 145)
                    .onSubmit { jumpToGL() }

                Button("移動") { jumpToGL() }
                    .controlSize(.small)
                    .disabled(mapGLJumpText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button {
                    moveToCurrentLocation()
                } label: {
                    Label("現在地", systemImage: "location.fill")
                }
                .controlSize(.small)
                .disabled(mapIsLoading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)

            Divider()

            HSplitView {
                GridLocatorMapView(
                    latitude: mapLatitude,
                    longitude: mapLongitude,
                    spanDelta: mapSpanDelta,
                    cameraMoveToken: cameraMoveToken,
                    gridBounds: gridBounds
                ) { lat, lon in
                    setMapPin(lat: lat, lon: lon, span: mapSpanDelta, moveCamera: false)
                }
                .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)

                // Right result inspector
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        GroupBox("選択地点の情報") {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("グリッドロケーター (6桁)")
                                            .appFont(.caption2)
                                            .foregroundStyle(.secondary)
                                        Text(currentGL)
                                            .appFont(.title, weight: .bold, design: .monospaced)
                                    }
                                    Spacer()
                                    Button {
                                        copyToPasteboard(currentGL, label: "GL (\(currentGL))")
                                    } label: {
                                        Label("コピー", systemImage: "doc.on.doc")
                                    }
                                    .controlSize(.small)
                                }

                                Divider()

                                LabeledContent("緯度 / 経度") {
                                    Text(String(format: "%.5f, %.5f", mapLatitude, mapLongitude))
                                        .appFont(.caption, design: .monospaced)
                                        .textSelection(.enabled)
                                }

                                LabeledContent("住所 / QTH") {
                                    if mapIsLoading {
                                        ProgressView().controlSize(.small)
                                    } else {
                                        Text(mapQTH.isEmpty ? "—" : mapQTH)
                                            .appFont(.callout)
                                            .multilineTextAlignment(.trailing)
                                            .textSelection(.enabled)
                                    }
                                }

                                LabeledContent("JCC / JCG") {
                                    Text(mapJCCJCG.isEmpty ? "—" : mapJCCJCG)
                                        .appFont(.callout, weight: .bold, design: .monospaced)
                                        .foregroundStyle(mapJCCJCG.isEmpty ? Color.secondary : Color.blue)
                                        .textSelection(.enabled)
                                }

                                if let note = mapGeocodingNote {
                                    Text(note)
                                        .appFont(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(6)
                        }

                        if let homeBounds = RadioHelpers.coordinates(forGridSquare: store.stationProfile.myGridSquare) {
                            let path = RadioHelpers.geoPath(
                                fromLat: homeBounds.centerLat,
                                fromLon: homeBounds.centerLon,
                                toLat: mapLatitude,
                                toLon: mapLongitude
                            )
                            GroupBox("自宅 (\(store.stationProfile.myGridSquare.uppercased())) からの距離・方位") {
                                VStack(alignment: .leading, spacing: 6) {
                                    LabeledContent("距離") {
                                        Text(String(format: "%.1f km", path.distanceKm))
                                            .appFont(.callout, weight: .bold, design: .monospaced)
                                    }
                                    LabeledContent("ショートパス") {
                                        Text(String(format: "%.0f°  %@", path.shortPathAzimuthDeg, path.compassLabel))
                                            .appFont(.caption, design: .monospaced)
                                    }
                                    LabeledContent("ロングパス") {
                                        Text(String(format: "%.0f°", path.longPathAzimuthDeg))
                                            .appFont(.caption, design: .monospaced)
                                    }
                                }
                                .padding(6)
                            }
                        }

                        VStack(spacing: 8) {
                            Button {
                                store.pendingStationLocationForEntry = PendingStationLocation(
                                    gridSquare: currentGL,
                                    qth: mapQTH,
                                    jccJcg: mapJCCJCG
                                )
                                store.selectedSection = .qsoEntry
                            } label: {
                                Label("ログ入力の「自局」へ反映", systemImage: "arrow.uturn.left.circle.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)

                            Button {
                                let text = [currentGL, mapQTH, mapJCCJCG].filter { !$0.isEmpty }.joined(separator: " / ")
                                copyToPasteboard(text, label: "GL / QTH / JCC")
                            } label: {
                                Label("GL / QTH / JCC をコピー", systemImage: "doc.on.doc")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)

                            Button {
                                awardLatitude = mapLatitude
                                awardLongitude = mapLongitude
                                awardOriginLabel = "地図ピン (\(currentGL))"
                                didInitializeAwardCenter = true
                                selectedTab = 1
                            } label: {
                                Label("この地点の近傍 POTA / SOTA を見る", systemImage: "mountain.2")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }

                        Text("※ 地図上の任意の場所をクリックするとピンが移動し、その地点の6桁GL・網掛け枠・住所・JCC/JCGを自動算出します。")
                            .appFont(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                }
                .frame(minWidth: 280, idealWidth: 320, maxWidth: 370, maxHeight: .infinity)
            }
        }
    }

    private func setMapPin(lat: Double, lon: Double, span: Double, moveCamera: Bool) {
        mapLatitude = lat
        mapLongitude = lon
        mapSpanDelta = span
        if moveCamera {
            cameraMoveToken = UUID()
        }
        reverseGeocodePin(lat: lat, lon: lon)
    }

    private func reverseGeocodePin(lat: Double, lon: Double) {
        geocodeTask?.cancel()
        mapIsLoading = true
        mapGeocodingNote = nil
        geocodeTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            do {
                let geocoder = CLGeocoder()
                let location = CLLocation(latitude: lat, longitude: lon)
                let placemarks = try await geocoder.reverseGeocodeLocation(
                    location,
                    preferredLocale: Locale(identifier: "ja_JP")
                )
                guard !Task.isCancelled else { return }
                if let pm = placemarks.first {
                    mapQTH = JCCJCGResolver.formatQTH(
                        prefecture: pm.administrativeArea,
                        locality: pm.locality,
                        subAdministrativeArea: pm.subAdministrativeArea,
                        subLocality: pm.subLocality
                    )
                    mapJCCJCG = JCCJCGResolver.resolve(
                        prefecture: pm.administrativeArea,
                        locality: pm.locality,
                        subAdministrativeArea: pm.subAdministrativeArea,
                        subLocality: pm.subLocality,
                        overrides: store.jccJcgOverrides
                    ) ?? ""
                } else {
                    mapQTH = ""
                    mapJCCJCG = ""
                }
            } catch {
                guard !Task.isCancelled else { return }
                mapQTH = ""
                mapJCCJCG = ""
                mapGeocodingNote = "住所・JCC/JCGの逆ジオコーディングに失敗しました（GLはオフライン計算済み）。"
            }
            mapIsLoading = false
        }
    }

    private struct MapSearchResult: Sendable {
        let latitude: Double
        let longitude: Double
        let name: String?
    }

    private nonisolated static func searchLocation(query: String) async throws -> MapSearchResult? {
        try await withCheckedThrowingContinuation { continuation in
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query
            MKLocalSearch(request: request).start { response, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let item = response?.mapItems.first else {
                    continuation.resume(returning: nil)
                    return
                }
                let coord = item.placemark.coordinate
                continuation.resume(returning: MapSearchResult(
                    latitude: coord.latitude,
                    longitude: coord.longitude,
                    name: item.name
                ))
            }
        }
    }

    private func performMapSearch() {
        let query = mapSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        mapIsLoading = true
        Task { @MainActor in
            do {
                if let result = try await Self.searchLocation(query: query) {
                    setMapPin(lat: result.latitude, lon: result.longitude, span: 0.06, moveCamera: true)
                    store.showStatus("「\(result.name ?? query)」へ移動しました。")
                } else {
                    mapIsLoading = false
                    store.errorMessage = "「\(query)」に一致する場所が見つかりませんでした。"
                }
            } catch {
                mapIsLoading = false
                store.errorMessage = "場所の検索に失敗しました: \(error.localizedDescription)"
            }
        }
    }

    private func jumpToGL() {
        let gl = mapGLJumpText.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard let bounds = RadioHelpers.coordinates(forGridSquare: gl) else {
            store.errorMessage = "グリッドロケーターの形式を確認してください（例: PM95 または PM95tq）。"
            return
        }
        let span = gl.count == 6 ? 0.09 : 1.8
        setMapPin(lat: bounds.centerLat, lon: bounds.centerLon, span: span, moveCamera: true)
        mapGLJumpText = gl
    }

    private func moveToCurrentLocation() {
        mapIsLoading = true
        Task { @MainActor in
            do {
                let res = try await locationService.fetchCurrentLocation(overrides: store.jccJcgOverrides)
                mapLatitude = res.latitude
                mapLongitude = res.longitude
                mapSpanDelta = 0.05
                cameraMoveToken = UUID()
                mapQTH = res.qth
                mapJCCJCG = res.jccJcg ?? ""
                mapIsLoading = false
                store.showStatus("現在地 (\(res.gridSquare.uppercased())) へ移動しました。")
            } catch {
                mapIsLoading = false
                store.errorMessage = error.localizedDescription
            }
        }
    }

    // MARK: - Tab 1: POTA / SOTA Nearby Finder & Quick Links

    private var nearbyAwardsTab: some View {
        let programFilter: AwardProgram? = {
            switch awardProgramTag {
            case 1: return .pota
            case 2: return .sota
            default: return nil
            }
        }()
        let radiusOpt: Double? = awardRadiusKm > 0 ? awardRadiusKm : nil
        let results = AwardReferenceCatalog.findNearby(
            items: awardService.allItems,
            latitude: awardLatitude,
            longitude: awardLongitude,
            radiusKm: radiusOpt,
            programFilter: programFilter,
            searchQuery: awardSearchQuery,
            limit: 200
        )
        let centerGL = RadioHelpers.gridSquare(latitude: awardLatitude, longitude: awardLongitude).uppercased()
        let myGL = store.stationProfile.myGridSquare.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let hasValidMyGL = RadioHelpers.coordinates(forGridSquare: myGL) != nil

        return VStack(spacing: 0) {
            // Quick-links bar to external POTA / SOTA websites
            HStack(spacing: 8) {
                Label("公式・マップサイト", systemImage: "safari")
                    .appFont(.caption, weight: .bold)
                    .foregroundStyle(.secondary)

                awardWebLinkButton("POTA 公式", url: AwardExternalLinks.potaHomeURL, icon: "leaf")
                awardWebLinkButton("POTA マップ", url: AwardExternalLinks.potaMapURL, icon: "map")
                Divider().frame(height: 16)
                awardWebLinkButton("SOTA 公式", url: AwardExternalLinks.sotaHomeURL, icon: "mountain.2")
                awardWebLinkButton("SOTL.AS マップ", url: AwardExternalLinks.sotlasMapURL, icon: "map.fill")
                awardWebLinkButton("SOTAdata", url: AwardExternalLinks.sotadataURL, icon: "tablecells")

                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.bar)

            Divider()

            // Center-point & filter controls
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text("基準点:")
                        .appFont(.caption, weight: .bold)
                        .foregroundStyle(.secondary)

                    Button {
                        moveAwardCenterToCurrentLocation()
                    } label: {
                        if awardLocating {
                            ProgressView().controlSize(.mini)
                        } else {
                            Label("現在地", systemImage: "location.fill")
                        }
                    }
                    .controlSize(.small)
                    .disabled(awardLocating)

                    Button("自局GL") {
                        if let bounds = RadioHelpers.coordinates(forGridSquare: myGL) {
                            awardLatitude = bounds.centerLat
                            awardLongitude = bounds.centerLon
                            awardOriginLabel = "自局GL (\(myGL))"
                        }
                    }
                    .controlSize(.small)
                    .disabled(!hasValidMyGL)

                    Button("地図ピン") {
                        let pinGL = RadioHelpers.gridSquare(latitude: mapLatitude, longitude: mapLongitude).uppercased()
                        awardLatitude = mapLatitude
                        awardLongitude = mapLongitude
                        awardOriginLabel = "地図ピン (\(pinGL))"
                    }
                    .controlSize(.small)

                    TextField("GL移動 (例: PM95tq)", text: $awardGLJumpText)
                        .textFieldStyle(.roundedBorder)
                        .appFont(.caption, design: .monospaced)
                        .frame(width: 130)
                        .onSubmit { jumpAwardCenterToGL() }

                    Button("移動") { jumpAwardCenterToGL() }
                        .controlSize(.small)
                        .disabled(awardGLJumpText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Spacer()

                    Text("\(awardOriginLabel) ・ \(centerGL) (\(String(format: "%.4f, %.4f", awardLatitude, awardLongitude)))")
                        .appFont(.caption2, design: .monospaced)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                HStack(spacing: 10) {
                    Picker("種別", selection: $awardProgramTag) {
                        Text("すべて").tag(0)
                        Text("POTA").tag(1)
                        Text("SOTA").tag(2)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 180)

                    Picker("半径", selection: $awardRadiusKm) {
                        Text("10 km").tag(10.0)
                        Text("25 km").tag(25.0)
                        Text("50 km").tag(50.0)
                        Text("100 km").tag(100.0)
                        Text("200 km").tag(200.0)
                        Text("無制限").tag(0.0)
                    }
                    .frame(width: 130)

                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("番号・名称・地域で検索 (例: JP-0001 / JA/TK / 高尾)", text: $awardSearchQuery)
                            .textFieldStyle(.plain)
                        if !awardSearchQuery.isEmpty {
                            Button { awardSearchQuery = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 6))

                    Text("\(results.count) 件表示")
                        .appFont(.caption, monospacedDigit: true)
                        .foregroundStyle(.secondary)
                }

                // Data cache / sync status bar
                HStack(spacing: 10) {
                    Text("POTA: \(awardService.potaItems.count)件 (\(formatOptionalDate(awardService.potaUpdatedAt)))")
                        .appFont(.caption2, monospacedDigit: true)
                        .foregroundStyle(.secondary)
                    Text("・").appFont(.caption2).foregroundStyle(.tertiary)
                    Text("SOTA: \(awardService.sotaItems.count)件 (\(formatOptionalDate(awardService.sotaUpdatedAt)))")
                        .appFont(.caption2, monospacedDigit: true)
                        .foregroundStyle(.secondary)

                    if awardService.isBusy {
                        ProgressView().controlSize(.mini)
                    }

                    if let msg = awardService.errorMessage {
                        Text(msg)
                            .appFont(.caption2)
                            .foregroundStyle(.red)
                            .lineLimit(1)
                            .help(msg)
                    } else if let msg = awardService.statusMessage {
                        Text(msg)
                            .appFont(.caption2)
                            .foregroundStyle(.green)
                            .lineLimit(1)
                    }

                    Spacer()

                    Button {
                        Task { await awardService.refreshAll() }
                    } label: {
                        Label("リスト取得・更新", systemImage: "arrow.clockwise")
                    }
                    .controlSize(.small)
                    .disabled(awardService.isBusy)

                    Menu("個別更新") {
                        Button("POTAのみ更新") {
                            Task { await awardService.refreshPOTA() }
                        }
                        Button("SOTAのみ更新") {
                            Task { await awardService.refreshSOTA() }
                        }
                    }
                    .menuStyle(.borderlessButton)
                    .frame(width: 82)
                    .disabled(awardService.isBusy)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            if !awardService.hasAnyData && !awardService.isBusy {
                VStack(spacing: 14) {
                    Spacer()
                    Image(systemName: "mountain.2.circle")
                        .appFont(size: 44)
                        .foregroundStyle(.secondary)
                    Text("POTA / SOTA の公式リストがまだローカルに保存されていません")
                        .appFont(.headline)
                    Text("下のボタンから公式CSVをダウンロードして ~/Library/Application Support/QSLnote/AwardCache/ にキャッシュすると、\nオフラインで近傍の公園・山頂を距離順に検索できます。上部のサイトリンクは取得前でも利用できます。")
                        .appFont(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button {
                        Task { await awardService.refreshAll() }
                    } label: {
                        Label("POTA / SOTA 公式リストを取得", systemImage: "arrow.down.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
            } else {
                Table(results) {
                    TableColumn("種別") { (row: NearbyAwardResult) in
                        Text(row.item.program.displayName)
                            .appFont(.caption2, weight: .bold)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                (row.item.program == .pota ? Color.green : Color.orange).opacity(0.16),
                                in: Capsule()
                            )
                            .foregroundStyle(row.item.program == .pota ? .green : .orange)
                    }
                    .width(56)

                    TableColumn("番号") { (row: NearbyAwardResult) in
                        Text(row.item.reference)
                            .appFont(.callout, weight: .bold, design: .monospaced)
                            .textSelection(.enabled)
                    }
                    .width(min: 92, ideal: 112)

                    TableColumn("名称 / 地域") { (row: NearbyAwardResult) in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(row.item.name)
                                .appFont(.callout)
                                .lineLimit(1)
                                .help(row.item.name)
                            if !row.item.region.isEmpty {
                                Text(row.item.region)
                                    .appFont(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .width(min: 180, ideal: 260)

                    TableColumn("標高 / Pt") { (row: NearbyAwardResult) in
                        if row.item.program == .sota {
                            HStack(spacing: 4) {
                                Text(row.item.altitudeMeters.map { "\($0)m" } ?? "—")
                                    .appFont(.caption, monospacedDigit: true)
                                if let pt = row.item.points {
                                    Text("\(pt)pt")
                                        .appFont(.caption2, weight: .bold)
                                        .foregroundStyle(.orange)
                                }
                                if let bonus = row.item.bonusPoints, bonus > 0 {
                                    Text("+\(bonus)")
                                        .appFont(.caption2, weight: .bold)
                                        .foregroundStyle(.blue)
                                        .help("冬季ボーナス +\(bonus)pt")
                                }
                            }
                        } else {
                            Text("—")
                                .appFont(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .width(min: 90, ideal: 112)

                    TableColumn("GL") { (row: NearbyAwardResult) in
                        Text(row.item.gridSquare)
                            .appFont(.caption, design: .monospaced)
                            .textSelection(.enabled)
                    }
                    .width(64)

                    TableColumn("距離 / 方位") { (row: NearbyAwardResult) in
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(String(format: "%.1f km", row.distanceKm))
                                .appFont(.callout, weight: .bold, design: .monospaced)
                            Text(String(format: "%.0f° %@", row.azimuthDeg, row.compassLabel))
                                .appFont(.caption2, design: .monospaced)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .width(min: 86, ideal: 100)

                    TableColumn("操作") { (row: NearbyAwardResult) in
                        HStack(spacing: 4) {
                            if let url = row.item.primaryWebURL {
                                Button {
                                    NSWorkspace.shared.open(url)
                                } label: {
                                    Image(systemName: "globe")
                                }
                                .buttonStyle(.borderless)
                                .help(row.item.program == .pota ? "POTA公式サイトで開く" : "SOTL.ASで開く")
                            }

                            if let secondaryURL = row.item.secondaryWebURL {
                                Button {
                                    NSWorkspace.shared.open(secondaryURL)
                                } label: {
                                    Image(systemName: "arrow.up.right.square")
                                }
                                .buttonStyle(.borderless)
                                .help("SOTAdataで開く")
                            }

                            Button {
                                setMapPin(lat: row.item.latitude, lon: row.item.longitude, span: 0.05, moveCamera: true)
                                selectedTab = 0
                            } label: {
                                Image(systemName: "map")
                            }
                            .buttonStyle(.borderless)
                            .help("地図タブで表示")

                            Button {
                                copyToPasteboard(row.item.reference, label: "\(row.item.program.displayName)番号 (\(row.item.reference))")
                            } label: {
                                Image(systemName: "doc.on.doc")
                            }
                            .buttonStyle(.borderless)
                            .help("番号をコピー")

                            Button("自局へ") {
                                store.pendingStationLocationForEntry = PendingStationLocation(
                                    gridSquare: row.item.gridSquare,
                                    qth: "",
                                    jccJcg: "",
                                    potaRef: row.item.program == .pota ? row.item.reference : "",
                                    sotaRef: row.item.program == .sota ? row.item.reference : ""
                                )
                                store.selectedSection = .qsoEntry
                            }
                            .controlSize(.mini)
                            .buttonStyle(.bordered)
                            .help("ログ入力画面の自局GL・\(row.item.program.displayName)欄へ反映")
                        }
                    }
                    .width(min: 165, ideal: 185)
                }
            }
        }
        .onAppear {
            if !didInitializeAwardCenter {
                didInitializeAwardCenter = true
                if let bounds = RadioHelpers.coordinates(forGridSquare: myGL) {
                    awardLatitude = bounds.centerLat
                    awardLongitude = bounds.centerLon
                    awardOriginLabel = "自局GL (\(myGL))"
                } else {
                    let pinGL = RadioHelpers.gridSquare(latitude: mapLatitude, longitude: mapLongitude).uppercased()
                    awardLatitude = mapLatitude
                    awardLongitude = mapLongitude
                    awardOriginLabel = "地図ピン (\(pinGL))"
                }
            }
            awardService.loadFromDiskCacheIfNeeded()
        }
    }

    private func awardWebLinkButton(_ title: String, url: URL, icon: String) -> some View {
        Button {
            NSWorkspace.shared.open(url)
        } label: {
            Label(title, systemImage: icon)
        }
        .controlSize(.small)
        .buttonStyle(.bordered)
        .help(url.absoluteString)
    }

    private func jumpAwardCenterToGL() {
        let gl = awardGLJumpText.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard let bounds = RadioHelpers.coordinates(forGridSquare: gl) else {
            store.errorMessage = "グリッドロケーターの形式を確認してください（例: PM95 または PM95tq）。"
            return
        }
        awardLatitude = bounds.centerLat
        awardLongitude = bounds.centerLon
        awardOriginLabel = "GL (\(gl))"
        awardGLJumpText = gl
    }

    private func moveAwardCenterToCurrentLocation() {
        awardLocating = true
        Task { @MainActor in
            defer { awardLocating = false }
            do {
                let res = try await locationService.fetchCurrentLocation(overrides: store.jccJcgOverrides)
                awardLatitude = res.latitude
                awardLongitude = res.longitude
                awardOriginLabel = "現在地 (\(res.gridSquare.uppercased()))"
                store.showStatus("POTA / SOTA 検索の基準点を現在地 (\(res.gridSquare.uppercased())) へ移動しました。")
            } catch {
                store.errorMessage = error.localizedDescription
            }
        }
    }

    private func formatOptionalDate(_ date: Date?) -> String {
        guard let date else { return "未取得" }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = store.stationProfile.displayTimezone.timeZone
        df.dateFormat = "yyyy-MM-dd"
        return df.string(from: date)
    }

    // MARK: - Tab 2: JCC / JCG Reverse & Forward Lookup

    private var jccLookupTab: some View {
        let results = JCCJCGResolver.search(jccQuery, overrides: store.jccJcgOverrides, limit: 150)

        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("コード (例: 100113 / 10002 / 180208) または地名 (例: 府中 / 港北 / ニセコ) で検索...", text: $jccQuery)
                        .textFieldStyle(.plain)
                    if !jccQuery.isEmpty {
                        Button { jccQuery = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 7))

                Text("\(results.count) 件表示")
                    .appFont(.caption, monospacedDigit: true)
                    .foregroundStyle(.secondary)
            }
            .padding(14)

            Divider()

            Table(results) {
                TableColumn("コード") { (item: JCCJCGLookupResult) in
                    Text(item.isDisabled ? "(無効)" : item.formattedCode)
                        .appFont(.callout, weight: .bold, design: .monospaced)
                        .foregroundStyle(item.isDisabled ? .orange : (item.kind == .jcc ? .blue : .green))
                }
                .width(min: 104, ideal: 118)

                TableColumn("区分") { (item: JCCJCGLookupResult) in
                    Text(item.category)
                        .appFont(size: 10, weight: .bold)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(
                            item.isOverride ? Color.blue.opacity(0.16) : Color.secondary.opacity(0.12),
                            in: RoundedRectangle(cornerRadius: 3)
                        )
                        .foregroundStyle(item.isOverride ? Color.blue : Color.secondary)
                }
                .width(min: 62, ideal: 76)

                TableColumn("都道府県") { (item: JCCJCGLookupResult) in
                    Text(item.prefecture.isEmpty ? "—" : item.prefecture)
                        .appFont(.callout)
                }
                .width(min: 72, ideal: 88)

                TableColumn("地域名") { (item: JCCJCGLookupResult) in
                    Text(item.areaName)
                        .appFont(.callout)
                }
                .width(min: 130, ideal: 180)

                TableColumn("所属区・町村") { (item: JCCJCGLookupResult) in
                    Text(item.subAreas.isEmpty ? "—" : item.subAreas.joined(separator: "、"))
                        .appFont(.caption)
                        .foregroundStyle(item.subAreas.isEmpty ? .tertiary : .secondary)
                        .lineLimit(1)
                        .help(item.subAreas.joined(separator: "、"))
                }
                .width(min: 140, ideal: 260)

                TableColumn("コピー") { (item: JCCJCGLookupResult) in
                    HStack(spacing: 4) {
                        Button("コード") {
                            copyToPasteboard(item.formattedCode, label: item.formattedCode)
                        }
                        .controlSize(.mini)
                        Button("地域名") {
                            copyToPasteboard(item.fullDisplayName, label: item.fullDisplayName)
                        }
                        .controlSize(.mini)
                    }
                }
                .width(min: 100, ideal: 112)
            }
        }
    }

    // MARK: - Tab 2: Distance/Azimuth, Wavelength & Live Clock

    private var calcAndClockTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Live JST / UTC Clock
                GroupBox("現在時刻（リアルタイム）") {
                    TimelineView(.periodic(from: .now, by: 1.0)) { context in
                        let now = context.date
                        HStack(spacing: 28) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("JST（日本標準時 +09:00）")
                                    .appFont(.caption)
                                    .foregroundStyle(.secondary)
                                Text(formatClock(now, timezone: .jst))
                                    .appFont(size: 26, weight: .bold, design: .monospaced)
                            }
                            Divider().frame(height: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("UTC（協定世界時）")
                                    .appFont(.caption)
                                    .foregroundStyle(.secondary)
                                Text(formatClock(now, timezone: .utc))
                                    .appFont(size: 26, weight: .bold, design: .monospaced)
                            }
                            Spacer()
                        }
                        .padding(6)
                    }
                }

                // GL Distance & Bearing
                GroupBox("グリッドロケーター距離・ビーム方位計算") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("自局 GL").appFont(.caption2).foregroundStyle(.secondary)
                                TextField("PM95vq", text: $fromGL)
                                    .textFieldStyle(.roundedBorder)
                                    .appFont(.callout, weight: .bold, design: .monospaced)
                                    .frame(width: 120)
                            }
                            Image(systemName: "arrow.right")
                                .foregroundStyle(.secondary)
                                .padding(.top, 14)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("相手 GL").appFont(.caption2).foregroundStyle(.secondary)
                                TextField("PM74rq", text: $toGL)
                                    .textFieldStyle(.roundedBorder)
                                    .appFont(.callout, weight: .bold, design: .monospaced)
                                    .frame(width: 120)
                            }
                            Spacer()
                        }

                        if let b1 = RadioHelpers.coordinates(forGridSquare: fromGL),
                           let b2 = RadioHelpers.coordinates(forGridSquare: toGL) {
                            let path = RadioHelpers.geoPath(
                                fromLat: b1.centerLat,
                                fromLon: b1.centerLon,
                                toLat: b2.centerLat,
                                toLon: b2.centerLon
                            )
                            HStack(spacing: 24) {
                                statBlock("距離", String(format: "%.1f km", path.distanceKm), sub: String(format: "%.1f miles", path.distanceKm * 0.621371))
                                statBlock("ショートパス方位", String(format: "%.0f°", path.shortPathAzimuthDeg), sub: path.compassLabel)
                                statBlock("ロングパス方位", String(format: "%.0f°", path.longPathAzimuthDeg), sub: "逆方向ビーム")
                            }
                        } else {
                            Text("4桁または6桁の有効なGLを入力してください（例: PM95, PM95vq）。")
                                .appFont(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                    .padding(6)
                }

                // Frequency <-> Wavelength & Antenna Length
                GroupBox("周波数 → 波長・アンテナ長計算（短縮率 0.95 基準）") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("周波数 (MHz)").appFont(.caption2).foregroundStyle(.secondary)
                                TextField("433.000", text: $calcFreqText)
                                    .textFieldStyle(.roundedBorder)
                                    .appFont(.callout, weight: .bold, design: .monospaced)
                                    .frame(width: 130)
                            }
                            ForEach([("7.100", "40m"), ("50.313", "6m"), ("145.000", "2m"), ("433.000", "70cm"), ("1294.000", "23cm")], id: \.0) { preset in
                                Button("\(preset.1)") { calcFreqText = preset.0 }
                                    .controlSize(.small)
                                    .padding(.top, 14)
                            }
                            Spacer()
                        }

                        if let freq = Double(calcFreqText.trimmingCharacters(in: .whitespaces)),
                           let lambda = RadioHelpers.wavelengthMeters(frequencyMHz: freq),
                           let dipole = RadioHelpers.halfWaveDipoleMeters(frequencyMHz: freq),
                           let quarter = RadioHelpers.quarterWaveElementMeters(frequencyMHz: freq) {
                            let bandName = RadioHelpers.band(forFrequencyMHz: freq, bands: store.effectiveBands)
                            let info = bandName.flatMap { RadioHelpers.japanBandInfo(forBand: $0, frequencyMHz: freq, bands: store.effectiveBands) }

                            HStack(spacing: 24) {
                                statBlock("バンド", bandName ?? "範囲外", sub: info?.licenseNote ?? (info != nil ? "4アマ運用可" : "—"))
                                statBlock("1波長 (λ)", formatLength(lambda), sub: info?.edgeLabel ?? "—")
                                statBlock("1/2λ ダイポール全長", formatLength(dipole), sub: "片側 \(formatLength(dipole / 2))")
                                statBlock("1/4λ GP/ホイップ", formatLength(quarter), sub: "短縮率 0.95")
                            }
                        } else {
                            Text("正の数値を入力してください。")
                                .appFont(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                    .padding(6)
                }

                // Compact Japan Band Plan Reference
                GroupBox {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(store.effectiveBands, id: \.name) { def in
                            HStack {
                                Text(def.menuLabel)
                                    .appFont(.caption, weight: .bold, design: .monospaced)
                                    .frame(width: 120, alignment: .leading)
                                Text(def.japanEdgeLabel)
                                    .appFont(.caption, design: .monospaced)
                                    .frame(width: 240, alignment: .leading)
                                if let note = def.japanLicenseNote, !note.isEmpty {
                                    Text("[\(note)]")
                                        .appFont(.caption2, weight: .bold)
                                        .foregroundStyle(note.contains("1アマ") || note.contains("3・4") ? .red : .orange)
                                } else {
                                    Text("全資格可")
                                        .appFont(.caption2)
                                        .foregroundStyle(.green)
                                }
                                Spacer()
                            }
                            .padding(.vertical, 1)
                        }
                        Divider()
                        Text("※ 内蔵バンドプランは参考値です。最新の総務省告示・JARL公開情報に合わせて「バンドプランを編集...」からいつでも更新できます。")
                            .appFont(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(6)
                } label: {
                    HStack {
                        Text(store.customBands.isEmpty ? "日本のバンドプラン一覧（内蔵参考値）" : "日本のバンドプラン一覧（カスタム適用中）")
                            .appFont(.caption, weight: .bold)
                        Spacer()
                        Button("バンドプランを編集...") {
                            isPresentingBandPlanEditor = true
                        }
                        .controlSize(.mini)
                    }
                }
            }
            .padding(16)
        }
    }

    // MARK: - Tab 3: Callsign Helper & Phonetic Cheat Sheets

    private var callsignHelperTab: some View {
        let cleaned = callsignQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let upper = cleaned.uppercased()
        let phonetics = RadioHelpers.phoneticSpelling(forCallsign: upper)
        let wabun = RadioHelpers.wabunPhoneticSpelling(for: cleaned)
        let areaInfo = RadioHelpers.japanCallAreaInfo(forCallsign: upper)
        let bureauKey = upper.isEmpty ? nil : RadioHelpers.jarlBureauSortKey(forCallsign: upper)

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                GroupBox("コールサイン / かな 変換") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 12) {
                            TextField(
                                phoneticInputMode == 0 ? "例: JH1*BC / JA3*EF/1 / W6T*ST" : "例: しぶやく / とうきょう / やまだ",
                                text: $callsignQuery
                            )
                            .textFieldStyle(.roundedBorder)
                            .appFont(.title3, weight: .bold, design: .monospaced)
                            .frame(maxWidth: 360)

                            Picker("方式", selection: $phoneticInputMode) {
                                Text("欧文 (ITU)").tag(0)
                                Text("和文 (カナ)").tag(1)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 190)

                            Button("コピー") {
                                let line = phoneticInputMode == 0
                                    ? phonetics.map(\.word).joined(separator: " ")
                                    : wabun.map(\.phrase).joined(separator: " ")
                                copyToPasteboard(line, label: "通話表変換結果")
                            }
                            .disabled(phoneticInputMode == 0 ? phonetics.isEmpty : wabun.isEmpty)

                            Spacer()
                        }
                    }
                    .padding(6)
                }

                if !cleaned.isEmpty {
                    if phoneticInputMode == 0 {
                        GroupBox("エリア・JARLビューロー判定") {
                            VStack(alignment: .leading, spacing: 8) {
                                LabeledContent("国内エリア判定") {
                                    Text(areaInfo ?? "海外局（DX）または特殊プリフィックス")
                                        .appFont(.callout, weight: .bold)
                                }
                                if let key = bureauKey {
                                    LabeledContent("ビューロー分類") {
                                        Text(key.isOverseas ? "海外局（DX — 国内末尾）" : "国内 \(key.areaRank == 10 ? 0 : key.areaRank) エリア / プレフィックス \(key.prefix)")
                                            .appFont(.callout, design: .monospaced)
                                    }
                                }
                                LabeledContent("ベースコールサイン") {
                                    Text(RadioHelpers.baseCallsign(upper))
                                        .appFont(.callout, weight: .bold, design: .monospaced)
                                }
                            }
                            .padding(6)
                        }

                        if !phonetics.isEmpty {
                            GroupBox("変換結果（欧文通話表 / ITU）") {
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                                    ForEach(Array(phonetics.enumerated()), id: \.offset) { _, pair in
                                        VStack(spacing: 2) {
                                            Text(pair.char)
                                                .appFont(.title2, weight: .bold, design: .monospaced)
                                                .foregroundStyle(Color.black)
                                            Text(pair.word)
                                                .appFont(.caption, weight: .bold)
                                                .foregroundStyle(Color.black)
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(Color.white, in: RoundedRectangle(cornerRadius: 7))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 7)
                                                .strokeBorder(Color.black.opacity(0.35), lineWidth: 0.7)
                                        )
                                    }
                                }
                                .padding(6)
                            }
                        }
                    } else if !wabun.isEmpty {
                        GroupBox("変換結果（和文通話表 / 濁点・半濁点分解）") {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 8)], spacing: 8) {
                                ForEach(Array(wabun.enumerated()), id: \.offset) { _, pair in
                                    VStack(spacing: 2) {
                                        Text(pair.char)
                                            .appFont(.title2, weight: .bold)
                                            .foregroundStyle(Color.black)
                                        Text(pair.phrase)
                                            .appFont(.caption, weight: .bold)
                                            .foregroundStyle(Color.black)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 7))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7)
                                            .strokeBorder(Color.black.opacity(0.35), lineWidth: 0.7)
                                    )
                                }
                            }
                            .padding(6)
                        }
                    }
                }

                // Full ITU Phonetic Cheat Sheet
                GroupBox("欧文通話表（ITU フォネティック カンペ）") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 108), spacing: 6)], spacing: 6) {
                        ForEach(RadioHelpers.ituPhoneticTable, id: \.char) { item in
                            HStack(spacing: 6) {
                                Text(item.char)
                                    .appFont(.callout, weight: .bold, design: .monospaced)
                                    .foregroundStyle(Color.black)
                                    .frame(width: 18, alignment: .leading)
                                Text(item.word)
                                    .appFont(.caption, weight: .medium)
                                    .foregroundStyle(Color.black)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 5))
                            .overlay(
                                RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(Color.black.opacity(0.35), lineWidth: 0.7)
                            )
                        }
                    }
                    .padding(6)
                }

                // Full Wabun Phonetic Cheat Sheet (Gojūon 5-column aligned rows)
                GroupBox("和文通話表（無線局運用規則 別表第5号・五十音順カンペ）") {
                    VStack(spacing: 4) {
                        ForEach(Array(RadioHelpers.wabunPhoneticGojuonRows.enumerated()), id: \.offset) { _, row in
                            HStack(spacing: 6) {
                                ForEach(0..<5, id: \.self) { colIdx in
                                    if let item = row.items[colIdx] {
                                        HStack(spacing: 5) {
                                            Text(item.char)
                                                .appFont(.callout, weight: .bold)
                                                .foregroundStyle(Color.black)
                                                .frame(width: 20, alignment: .leading)
                                            Text(item.phrase)
                                                .appFont(.caption, weight: .medium)
                                                .foregroundStyle(Color.black)
                                                .lineLimit(1)
                                            Spacer(minLength: 0)
                                        }
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 4)
                                        .frame(maxWidth: .infinity)
                                        .background(Color.white, in: RoundedRectangle(cornerRadius: 5))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 5)
                                                .strokeBorder(Color.black.opacity(0.35), lineWidth: 0.7)
                                        )
                                    } else {
                                        Color.clear
                                            .frame(maxWidth: .infinity, minHeight: 24)
                                    }
                                }
                            }
                        }
                    }
                    .padding(6)
                }

                // Call Areas & Portable Suffix Cheat Sheet
                GroupBox("コールエリア・ポータブル（/1〜/0）カンペ") {
                    VStack(alignment: .leading, spacing: 8) {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 340), spacing: 6)], spacing: 6) {
                            ForEach(RadioHelpers.japanCallAreas) { area in
                                HStack(alignment: .top, spacing: 8) {
                                    Text(area.portableSuffix)
                                        .appFont(.callout, weight: .bold, design: .monospaced)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.black, in: RoundedRectangle(cornerRadius: 4))
                                        .foregroundStyle(Color.white)
                                        .frame(width: 38)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text("\(area.areaDigit)エリア：\(area.regionName)")
                                            .appFont(.caption, weight: .bold)
                                            .foregroundStyle(Color.black)
                                        Text(area.prefectures)
                                            .appFont(.caption2)
                                            .foregroundStyle(Color.black.opacity(0.80))
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(6)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 6))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .strokeBorder(Color.black.opacity(0.35), lineWidth: 0.7)
                                )
                            }
                        }

                        Divider()

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 6)], spacing: 6) {
                            ForEach(RadioHelpers.portableSuffixNotes, id: \.suffix) { item in
                                HStack(spacing: 6) {
                                    Text(item.suffix)
                                        .appFont(.caption, weight: .bold, design: .monospaced)
                                        .foregroundStyle(Color.black)
                                        .frame(width: 48, alignment: .leading)
                                    Text(item.meaning)
                                        .appFont(.caption2)
                                        .foregroundStyle(Color.black.opacity(0.82))
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 5))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5)
                                        .strokeBorder(Color.black.opacity(0.35), lineWidth: 0.7)
                                )
                            }
                        }
                    }
                    .padding(6)
                }

                // Morse Code Cheat Sheet
                morseCheatSheetBox

                // JARL Contest Number Cheat Sheet
                GroupBox("JARL コンテストナンバー作成カンペ（別表・電力記号・移動送出）") {
                    JARLContestNumberCheatSheetContent(
                        myCallsign: store.stationProfile.myCallsign,
                        band: store.stationProfile.defaultBand,
                        modeName: store.stationProfile.defaultMode,
                        rstSent: store.stationProfile.defaultMode.uppercased().contains("CW") ? "599" : "59",
                        powerWattsText: store.stationProfile.defaultPowerWatts.map { $0.rounded() == $0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? "10",
                        myQth: store.stationProfile.myQth,
                        myJccJcg: store.stationProfile.myJccJcg,
                        jarlUpdateService: store.jarlJCCUpdateService,
                        onCopyText: { text, label in
                            copyToPasteboard(text, label: label)
                        },
                        onApplySTX: nil
                    )
                    .padding(6)
                }
            }
            .padding(16)
        }
    }

    // MARK: - Tab 4: Microphone CW (Morse) Decoder

    private var cwDecoderTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                GroupBox("マイク入力 モールス（CW）デコーダ") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            Button {
                                cwService.toggle()
                            } label: {
                                Label(
                                    cwService.isRunning ? "デコード停止" : "マイク入力を開始",
                                    systemImage: cwService.isRunning ? "stop.circle.fill" : "mic.fill"
                                )
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(cwService.isRunning ? .red : .accentColor)

                            Picker("符号", selection: $cwService.mode) {
                                ForEach(CWMorseMode.allCases) { m in
                                    Text(m.displayName).tag(m)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 210)

                            Button("テスト信号で試す") {
                                cwService.runSelfTest()
                            }
                            .controlSize(.small)

                            Spacer()

                            HStack(spacing: 6) {
                                Circle()
                                    .fill(cwService.isToneActive ? Color.green : Color.secondary.opacity(0.25))
                                    .frame(width: 10, height: 10)
                                Text("TONE")
                                    .appFont(.caption2, weight: .bold, design: .monospaced)
                                    .foregroundStyle(cwService.isToneActive ? .green : .secondary)
                            }
                        }

                        if let err = cwService.errorMessage {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.orange)
                                Text(err)
                                    .appFont(.caption)
                                    .foregroundStyle(.orange)
                            }
                        }

                        // Signal meter & stats
                        HStack(spacing: 14) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("信号レベル").appFont(.caption2).foregroundStyle(.secondary)
                                ProgressView(value: cwService.signalLevel, total: 1.0)
                                    .frame(width: 160)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("検出ピーク").appFont(.caption2).foregroundStyle(.secondary)
                                HStack(spacing: 4) {
                                    Text("\(Int(cwService.detectedPeakHz)) Hz")
                                        .appFont(.callout, weight: .bold, design: .monospaced)
                                    Button("合わせる") {
                                        cwService.alignToPeakFrequency()
                                    }
                                    .controlSize(.mini)
                                }
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("推定速度").appFont(.caption2).foregroundStyle(.secondary)
                                Text(String(format: "%.0f WPM", cwService.estimatedWPM))
                                    .appFont(.callout, weight: .bold, design: .monospaced)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("入力符号").appFont(.caption2).foregroundStyle(.secondary)
                                Text(cwService.currentSymbols.isEmpty ? "—" : cwService.currentSymbols)
                                    .appFont(.callout, weight: .bold, design: .monospaced)
                                    .foregroundStyle(Color.accentColor)
                            }
                            Spacer()
                        }

                        Divider()

                        // Tuning sliders
                        HStack(spacing: 20) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text("トーン周波数")
                                    Spacer()
                                    Text("\(Int(cwService.targetFrequencyHz)) Hz").appFont(.caption, monospacedDigit: true)
                                }
                                .appFont(.caption)
                                Slider(value: $cwService.targetFrequencyHz, in: 400...1100, step: 10)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text("検出感度")
                                    Spacer()
                                    Text("\(Int(cwService.sensitivity * 100))%").appFont(.caption, monospacedDigit: true)
                                }
                                .appFont(.caption)
                                Slider(value: $cwService.sensitivity, in: 0.1...1.0)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text("初期WPM")
                                    Spacer()
                                    Text("\(Int(cwService.initialWPM))").appFont(.caption, monospacedDigit: true)
                                }
                                .appFont(.caption)
                                Slider(value: $cwService.initialWPM, in: 8...35, step: 1)
                            }
                        }
                    }
                    .padding(8)
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 8) {
                        ScrollView {
                            Text(cwService.decodedText.isEmpty ? "（ここにデコードされた文字が表示されます。「テスト信号で試す」でも動作確認できます）" : cwService.decodedText)
                                .appFont(.title3, design: .monospaced)
                                .foregroundStyle(cwService.decodedText.isEmpty ? .tertiary : .primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                                .padding(8)
                        }
                        .frame(minHeight: 150)
                        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 0.8)
                        )
                    }
                    .padding(4)
                } label: {
                    HStack {
                        Text("デコード結果")
                            .appFont(.caption, weight: .bold)
                        Spacer()
                        Button("コピー") {
                            copyToPasteboard(cwService.decodedText, label: "CWデコード結果")
                        }
                        .controlSize(.mini)
                        .disabled(cwService.decodedText.isEmpty)
                        Button("クリア") {
                            cwService.clearText()
                        }
                        .controlSize(.mini)
                    }
                }

                Text("※ 無線機のスピーカー出力をマイクに近づけるか、オーディオインターフェース経由で入力してください。雑音の多い環境では検出ピーク周波数に合わせて感度を調整すると安定します。")
                    .appFont(.caption2)
                    .foregroundStyle(.secondary)

                DisclosureGroup("モールス符号カンペを表示", isExpanded: $showMorseCheatSheetInDecoder) {
                    morseCheatSheetContent
                        .padding(.top, 6)
                }
                .appFont(.caption, weight: .bold)
            }
            .padding(16)
        }
    }

    private var morseCheatSheetBox: some View {
        GroupBox {
            morseCheatSheetContent
                .padding(6)
        } label: {
            HStack {
                Text("モールス符号（CW）カンペ")
                    .appFont(.caption, weight: .bold)
                Spacer()
                Picker("モールス方式", selection: $morseCheatSheetMode) {
                    Text("欧文 (ITU)").tag(0)
                    Text("和文 (五十音順)").tag(1)
                }
                .pickerStyle(.segmented)
                .frame(width: 200)
                .controlSize(.mini)
            }
        }
    }

    @ViewBuilder
    private var morseCheatSheetContent: some View {
        if morseCheatSheetMode == 0 {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 6)], spacing: 6) {
                ForEach(CWDecoderEngine.internationalReferenceList, id: \.symbol) { item in
                    HStack(spacing: 6) {
                        Text(item.symbol)
                            .appFont(.callout, weight: .bold, design: .monospaced)
                            .foregroundStyle(Color.black)
                            .frame(width: item.symbol.count > 1 ? 34 : 18, alignment: .leading)
                        Text(CWDecoderEngine.formatMorseDisplay(item.code))
                            .appFont(.caption, weight: .semibold, design: .monospaced)
                            .foregroundStyle(Color.black)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5)
                            .strokeBorder(Color.black.opacity(0.35), lineWidth: 0.7)
                    )
                }
            }
        } else {
            VStack(spacing: 4) {
                ForEach(Array(CWDecoderEngine.wabunMorseGojuonRows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 6) {
                        ForEach(0..<5, id: \.self) { colIdx in
                            if let item = row.items[colIdx] {
                                HStack(spacing: 4) {
                                    Text(item.char)
                                        .appFont(.callout, weight: .bold)
                                        .foregroundStyle(Color.black)
                                        .frame(width: item.char.count > 1 ? 30 : 18, alignment: .leading)
                                    Text(CWDecoderEngine.formatMorseDisplay(item.code))
                                        .appFont(.caption2, weight: .semibold, design: .monospaced)
                                        .foregroundStyle(Color.black)
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 4)
                                .frame(maxWidth: .infinity)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 5))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5)
                                        .strokeBorder(Color.black.opacity(0.35), lineWidth: 0.7)
                                )
                            } else {
                                Color.clear
                                    .frame(maxWidth: .infinity, minHeight: 24)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func statBlock(_ label: String, _ value: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).appFont(.caption2).foregroundStyle(.secondary)
            Text(value).appFont(.title3, weight: .bold, design: .monospaced)
            Text(sub).appFont(.caption2).foregroundStyle(.secondary)
        }
    }

    private func formatLength(_ meters: Double) -> String {
        if meters < 1.0 {
            return String(format: "%.1f cm", meters * 100.0)
        }
        return String(format: "%.2f m", meters)
    }

    private func formatClock(_ date: Date, timezone: DisplayTimezone) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = timezone.timeZone
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return df.string(from: date)
    }

    private func copyToPasteboard(_ text: String, label: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        store.showStatus("\(label) をクリップボードにコピーしました。")
    }
}

// MARK: - MKMapView Wrapper for Clicking & Grid Square Overlay

private struct GridLocatorMapView: NSViewRepresentable {
    let latitude: Double
    let longitude: Double
    let spanDelta: Double
    let cameraMoveToken: UUID
    let gridBounds: RadioHelpers.GridSquareBounds?
    let onSelectCoordinate: (Double, Double) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSelectCoordinate: onSelectCoordinate)
    }

    func makeNSView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.delegate = context.coordinator
        mapView.showsZoomControls = true
        mapView.showsCompass = true
        mapView.showsScale = true
        mapView.mapType = .standard

        let click = NSClickGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleClick(_:)))
        click.numberOfClicksRequired = 1
        mapView.addGestureRecognizer(click)
        return mapView
    }

    func updateNSView(_ mapView: MKMapView, context: Context) {
        context.coordinator.onSelectCoordinate = onSelectCoordinate

        let coord = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)

        // Update pin annotation
        if let existingPin = mapView.annotations.compactMap({ $0 as? MKPointAnnotation }).first {
            existingPin.coordinate = coord
        } else {
            let pin = MKPointAnnotation()
            pin.coordinate = coord
            mapView.addAnnotation(pin)
        }

        // Update 6-char Maidenhead grid square polygon overlay
        let oldOverlays = mapView.overlays
        if !oldOverlays.isEmpty {
            mapView.removeOverlays(oldOverlays)
        }
        if let b = gridBounds {
            var corners = [
                CLLocationCoordinate2D(latitude: b.minLat, longitude: b.minLon),
                CLLocationCoordinate2D(latitude: b.minLat, longitude: b.maxLon),
                CLLocationCoordinate2D(latitude: b.maxLat, longitude: b.maxLon),
                CLLocationCoordinate2D(latitude: b.maxLat, longitude: b.minLon)
            ]
            let polygon = MKPolygon(coordinates: &corners, count: corners.count)
            mapView.addOverlay(polygon)
        }

        // Only move camera when explicitly requested via token change
        if context.coordinator.lastCameraToken != cameraMoveToken {
            context.coordinator.lastCameraToken = cameraMoveToken
            let region = MKCoordinateRegion(
                center: coord,
                span: MKCoordinateSpan(latitudeDelta: spanDelta, longitudeDelta: spanDelta)
            )
            mapView.setRegion(region, animated: true)
        }
    }

    @MainActor
    final class Coordinator: NSObject, MKMapViewDelegate {
        var onSelectCoordinate: (Double, Double) -> Void
        var lastCameraToken: UUID?

        init(onSelectCoordinate: @escaping (Double, Double) -> Void) {
            self.onSelectCoordinate = onSelectCoordinate
        }

        @objc func handleClick(_ recognizer: NSClickGestureRecognizer) {
            guard recognizer.state == .ended,
                  let mapView = recognizer.view as? MKMapView else { return }
            let pt = recognizer.location(in: mapView)
            let coord = mapView.convert(pt, toCoordinateFrom: mapView)
            onSelectCoordinate(coord.latitude, coord.longitude)
        }

        nonisolated func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let polygon = overlay as? MKPolygon {
                let renderer = MKPolygonRenderer(polygon: polygon)
                renderer.strokeColor = NSColor.systemBlue
                renderer.lineWidth = 2.0
                renderer.fillColor = NSColor.systemBlue.withAlphaComponent(0.14)
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}
