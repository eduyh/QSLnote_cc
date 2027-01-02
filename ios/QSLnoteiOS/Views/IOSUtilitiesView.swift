import SwiftUI
import MapKit
import QSLnoteCore
import QSLnoteShared

struct IOSUtilitiesView: View {
    @Bindable var store: IOSLogbookStore
    @State private var cwService = CWDecoderAudioService()

    var body: some View {
        NavigationStack {
            List {
                Section("移動運用") {
                    NavigationLink {
                        IOSNearbyAwardsView(store: store)
                    } label: {
                        Label("近傍 POTA / SOTA 検索", systemImage: "leaf.fill")
                    }

                    NavigationLink {
                        IOSGridMapToolView(store: store)
                    } label: {
                        Label("GL / 距離・方位 & マップ", systemImage: "map.fill")
                    }
                }

                Section("無線リファレンス・計算") {
                    NavigationLink {
                        IOSBandPlanView(store: store)
                    } label: {
                        Label("日本バンドプラン & カスタム編集", systemImage: "waveform")
                    }

                    NavigationLink {
                        IOSAntennaCalcView()
                    } label: {
                        Label("波長・アンテナ長計算", systemImage: "antenna.radiowaves.left.and.right")
                    }
                }

                Section("交信サポート") {
                    NavigationLink {
                        IOSCheatSheetView(
                            partnerCallsign: "",
                            myCallsign: store.stationProfile.myCallsign,
                            band: store.stationProfile.defaultBand,
                            modeName: store.stationProfile.defaultMode,
                            powerWattsText: store.stationProfile.defaultPowerWatts.map { $0.rounded() == $0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? "10",
                            myQth: store.stationProfile.myQth,
                            myJccJcg: store.stationProfile.myJccJcg,
                            jarlUpdateService: store.jarlJCCUpdateService
                        )
                    } label: {
                        Label("通話表・モールス符号・エリア カンペ", systemImage: "book.pages")
                    }

                    NavigationLink {
                        IOSCWDecoderView(cwService: cwService)
                    } label: {
                        Label("ライブ CW デコーダー", systemImage: "waveform.badge.mic")
                    }
                }
            }
            .navigationTitle("便利ツール")
        }
    }
}

private struct IOSNearbyAwardsView: View {
    @Bindable var store: IOSLogbookStore
    @State private var programFilter: Int = 0 // 0=両方, 1=POTA, 2=SOTA
    @State private var radiusKm: Double = 30
    @State private var query: String = ""
    @State private var refLat: Double = 35.6812
    @State private var refLon: Double = 139.7671
    @State private var refLabel: String = "東京付近"
    @State private var isLocating: Bool = false
    @State private var locationService = CurrentLocationService()

    private var results: [NearbyAwardResult] {
        let filter: AwardProgram? = programFilter == 1 ? .pota : (programFilter == 2 ? .sota : nil)
        return AwardReferenceCatalog.findNearby(
            items: store.awardCatalogService.allItems,
            latitude: refLat,
            longitude: refLon,
            radiusKm: radiusKm,
            programFilter: filter,
            searchQuery: query,
            limit: 100
        )
    }

    var body: some View {
        List {
            Section("公式データ") {
                HStack {
                    Button {
                        Task { await store.awardCatalogService.refreshAll() }
                    } label: {
                        if store.awardCatalogService.isBusy {
                            ProgressView()
                        } else {
                            Label("POTA / SOTA 最新CSV取得", systemImage: "arrow.clockwise")
                        }
                    }
                    .disabled(store.awardCatalogService.isBusy)
                }
                HStack {
                    Link("POTA公式サイト", destination: AwardExternalLinks.potaHomeURL)
                    Spacer()
                    Link("SOTA公式サイト", destination: AwardExternalLinks.sotaHomeURL)
                }
                .appFont(.caption)
            }

            Section("検索条件（基準: \(refLabel)）") {
                Button {
                    locateHere()
                } label: {
                    if isLocating {
                        ProgressView()
                    } else {
                        Label("現在地を基準にする", systemImage: "location.fill")
                    }
                }
                .disabled(isLocating)

                Picker("種別", selection: $programFilter) {
                    Text("すべて").tag(0)
                    Text("POTA").tag(1)
                    Text("SOTA").tag(2)
                }
                .pickerStyle(.segmented)

                VStack(alignment: .leading) {
                    Text("半径: \(Int(radiusKm)) km").appFont(.caption)
                    Slider(value: $radiusKm, in: 5...150, step: 5)
                }

                TextField("番号・名称で絞り込み", text: $query)
            }

            Section("結果 (\(results.count) 件)") {
                if !store.awardCatalogService.hasAnyData {
                    Text("上の「最新CSV取得」をタップすると近傍リストが検索できます。")
                        .appFont(.caption)
                        .foregroundStyle(.secondary)
                } else if results.isEmpty {
                    Text("条件に合う公園・山頂が見つかりませんでした。")
                        .appFont(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(results) { res in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(res.item.reference)
                                    .appFont(.callout, weight: .bold, design: .monospaced)
                                Text(res.item.program == .pota ? "POTA" : "SOTA")
                                    .appFont(.caption2, weight: .bold)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(res.item.program == .pota ? Color.green.opacity(0.18) : Color.orange.opacity(0.18), in: Capsule())
                                Spacer()
                                Text(String(format: "%.1f km (%@)", res.distanceKm, res.compassLabel))
                                    .appFont(.caption, design: .monospaced)
                                    .foregroundStyle(.secondary)
                            }
                            Text(res.item.name)
                                .appFont(.callout)
                            HStack(spacing: 12) {
                                Button("自局にセット") {
                                    store.pendingStationLocationForEntry = IOSPendingStationLocation(
                                        gridSquare: res.item.gridSquare,
                                        qth: res.item.name,
                                        jccJcg: "",
                                        potaRef: res.item.program == .pota ? res.item.reference : nil,
                                        sotaRef: res.item.program == .sota ? res.item.reference : nil
                                    )
                                    store.selectedTab = .qsoEntry
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                if let url = res.item.primaryWebURL {
                                    Link("詳細ページ", destination: url)
                                        .appFont(.caption)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
        .navigationTitle("近傍 POTA / SOTA")
        .iosKeyboardDismissible()
        .onAppear {
            store.awardCatalogService.loadFromDiskCacheIfNeeded()
            if let bounds = RadioHelpers.coordinates(forGridSquare: store.stationProfile.myGridSquare) {
                refLat = bounds.centerLat
                refLon = bounds.centerLon
                refLabel = store.stationProfile.myGridSquare.uppercased()
            }
        }
    }

    private func locateHere() {
        isLocating = true
        Task { @MainActor in
            defer { isLocating = false }
            do {
                let res = try await locationService.fetchCurrentLocation(overrides: store.jccJcgOverrides)
                refLat = res.latitude
                refLon = res.longitude
                refLabel = res.gridSquare.uppercased()
            } catch {
                store.errorMessage = error.localizedDescription
            }
        }
    }
}

private struct IOSGridMapToolView: View {
    @Bindable var store: IOSLogbookStore
    @State private var fromGL: String = ""
    @State private var toGL: String = ""
    @State private var position: MapCameraPosition = .automatic

    private var fromCoord: RadioHelpers.GridSquareBounds? { RadioHelpers.coordinates(forGridSquare: fromGL) }
    private var toCoord: RadioHelpers.GridSquareBounds? { RadioHelpers.coordinates(forGridSquare: toGL) }

    var body: some View {
        Form {
            Section("グリッドロケーター距離・方位計算") {
                TextField("自局GL (例: PM95VQ)", text: $fromGL)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .appFont(.body, design: .monospaced)
                TextField("相手GL (例: QN03)", text: $toGL)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .appFont(.body, design: .monospaced)

                if let f = fromCoord, let t = toCoord {
                    let path = RadioHelpers.geoPath(fromLat: f.centerLat, fromLon: f.centerLon, toLat: t.centerLat, toLon: t.centerLon)
                    LabeledContent("距離") {
                        Text(String(format: "%.1f km", path.distanceKm))
                            .appFont(.callout, weight: .bold, design: .monospaced)
                    }
                    LabeledContent("方位（ショートパス）") {
                        Text(String(format: "%.0f° (%@)", path.shortPathAzimuthDeg, path.compassLabel))
                            .appFont(.callout, weight: .bold, design: .monospaced)
                    }
                }
            }

            if fromCoord != nil || toCoord != nil {
                Section("マップ") {
                    Map(position: $position) {
                        if let f = fromCoord {
                            Marker(fromGL.uppercased(), coordinate: CLLocationCoordinate2D(latitude: f.centerLat, longitude: f.centerLon))
                                .tint(.blue)
                        }
                        if let t = toCoord {
                            Marker(toGL.uppercased(), coordinate: CLLocationCoordinate2D(latitude: t.centerLat, longitude: t.centerLon))
                                .tint(.red)
                        }
                    }
                    .frame(height: 280)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
        }
        .navigationTitle("GL / 距離・方位")
        .iosKeyboardDismissible()
        .onAppear {
            if fromGL.isEmpty {
                fromGL = store.stationProfile.myGridSquare.uppercased()
            }
        }
    }
}

private struct IOSBandPlanView: View {
    @Bindable var store: IOSLogbookStore
    @State private var freqCheckText: String = ""

    private var detectedBandInfo: RadioHelpers.JapanBandInfo? {
        guard let f = Double(freqCheckText.trimmingCharacters(in: .whitespaces)),
              let b = RadioHelpers.band(forFrequencyMHz: f, bands: store.effectiveBands) else { return nil }
        return RadioHelpers.japanBandInfo(forBand: b, frequencyMHz: f, bands: store.effectiveBands)
    }

    var body: some View {
        List {
            Section("周波数チェック") {
                TextField("周波数 (MHz) 例: 7.074", text: $freqCheckText)
                    .keyboardType(.decimalPad)
                    .appFont(.body, design: .monospaced)
                if let info = detectedBandInfo {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(info.edgeLabel)
                            .appFont(.callout, weight: .bold)
                        if let note = info.licenseNote, !note.isEmpty {
                            Text(note)
                                .appFont(.caption, weight: .bold)
                                .foregroundStyle(.orange)
                        }
                        Text(info.detailTooltip)
                            .appFont(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("バンド一覧 (\(store.effectiveBands.count))") {
                ForEach(store.effectiveBands) { def in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(def.menuLabel)
                            .appFont(.callout, weight: .bold)
                        Text(String(format: "%.3f – %.3f MHz", def.lowerMHz, def.upperMHz))
                            .appFont(.caption, design: .monospaced)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("バンドプラン")
        .iosKeyboardDismissible()
    }
}

private struct IOSAntennaCalcView: View {
    @State private var freqText: String = "7.100"
    @State private var velocityFactor: Double = 0.95

    private var freqMHz: Double? {
        Double(freqText.trimmingCharacters(in: .whitespaces)).flatMap { $0 > 0 ? $0 : nil }
    }

    var body: some View {
        Form {
            Section("入力") {
                TextField("周波数 (MHz)", text: $freqText)
                    .keyboardType(.decimalPad)
                    .appFont(.title3, weight: .bold, design: .monospaced)
                VStack(alignment: .leading) {
                    Text(String(format: "短縮率: %.2f", velocityFactor)).appFont(.caption)
                    Slider(value: $velocityFactor, in: 0.60...1.00, step: 0.01)
                }
            }

            if let f = freqMHz {
                Section("計算結果") {
                    if let wl = RadioHelpers.wavelengthMeters(frequencyMHz: f) {
                        LabeledContent("1波長 (λ)") {
                            Text(String(format: "%.3f m", wl)).appFont(.callout, weight: .bold, design: .monospaced)
                        }
                    }
                    if let dp = RadioHelpers.halfWaveDipoleMeters(frequencyMHz: f, velocityFactor: velocityFactor) {
                        LabeledContent("λ/2 ダイポール全長") {
                            Text(String(format: "%.3f m (片側 %.3f m)", dp, dp / 2)).appFont(.callout, weight: .bold, design: .monospaced)
                        }
                    }
                    if let qw = RadioHelpers.quarterWaveElementMeters(frequencyMHz: f, velocityFactor: velocityFactor) {
                        LabeledContent("λ/4 エレメント長") {
                            Text(String(format: "%.3f m", qw)).appFont(.callout, weight: .bold, design: .monospaced)
                        }
                    }
                }
            }
        }
        .navigationTitle("波長・アンテナ長計算")
        .iosKeyboardDismissible()
    }
}
