import SwiftUI
import AppKit
import MapKit
import QSLnoteCore

public struct SidebarGeoPathView: View {
    @Bindable var store: LogbookStore
    @ViewState private var isExpanded: Bool = true
    @ViewState private var showPartnerGLOnly: Bool = false
    @ViewState private var useSatelliteMap: Bool = false

    public init(store: LogbookStore) {
        self.store = store
    }

    public var body: some View {
        let ctx = store.currentSidebarGeoContext
        let theirBounds = RadioHelpers.coordinates(forGridSquare: ctx.theirGridSquare)
        let myBounds = RadioHelpers.coordinates(forGridSquare: ctx.myGridSquare)

        VStack(alignment: .leading, spacing: 6) {
            Divider()

            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "location.north.line")
                        .font(.caption2)
                        .foregroundStyle(Color.accentColor)
                    Text("距離・方位 / ミニマップ")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                if let tb = theirBounds {
                    let path = myBounds.map {
                        RadioHelpers.geoPath(fromLat: $0.centerLat, fromLon: $0.centerLon, toLat: tb.centerLat, toLon: tb.centerLon)
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 4) {
                            Text(ctx.callsign.isEmpty ? "相手局" : ctx.callsign)
                                .font(.system(.caption2, design: .monospaced).bold())
                                .lineLimit(1)
                            Spacer()
                            Text(ctx.theirGridSquare.uppercased())
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 3))
                                .foregroundStyle(Color.accentColor)
                        }

                        HStack(spacing: 6) {
                            Picker("表示", selection: $showPartnerGLOnly) {
                                Text("経路").tag(false)
                                Text("相手GL").tag(true)
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .controlSize(.mini)
                            .disabled(myBounds == nil)

                            Button {
                                useSatelliteMap.toggle()
                            } label: {
                                Image(systemName: useSatelliteMap ? "globe.asia.australia.fill" : "map")
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                            .help(useSatelliteMap ? "標準地図に切替" : "航空写真に切替")
                        }

                        MiniGeoPathMapView(
                            myBounds: myBounds,
                            theirBounds: tb,
                            showPartnerDetailOnly: showPartnerGLOnly || myBounds == nil,
                            useSatellite: useSatelliteMap
                        )
                        .frame(height: 118)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                        .overlay(
                            RoundedRectangle(cornerRadius: 7)
                                .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 0.6)
                        )

                        if let path {
                            HStack(spacing: 6) {
                                Text(String(format: "%.1f km", path.distanceKm))
                                    .font(.system(.caption, design: .monospaced).bold())
                                Spacer()
                                Text(String(format: "SP %.0f° %@", path.shortPathAzimuthDeg, shortCompass(path.compassLabel)))
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            HStack {
                                if !ctx.theirQth.isEmpty {
                                    Text(ctx.theirQth)
                                        .font(.system(size: 9))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text(String(format: "LP %.0f°", path.longPathAzimuthDeg))
                                    .font(.system(size: 9, design: .monospaced))
                                    .foregroundStyle(.tertiary)
                            }
                        } else {
                            Text("自局GLを設定すると距離・方位を表示します")
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                    }
                } else {
                    Text("相手GLを入力または選択すると、ミニマップと距離・方位を表示します。")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 2)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
    }

    private func shortCompass(_ full: String) -> String {
        if let start = full.firstIndex(of: "("), let end = full.firstIndex(of: ")") {
            return String(full[full.index(after: start)..<end])
        }
        return full
    }
}

private final class FittingMKMapView: MKMapView {
    private var pendingFit: (rect: MKMapRect, padding: NSEdgeInsets)?
    private var lastAppliedBoundsSize: CGSize = .zero

    func applyVisibleMapRect(_ rect: MKMapRect, edgePadding: NSEdgeInsets) {
        pendingFit = (rect, edgePadding)
        if bounds.width > edgePadding.left + edgePadding.right + 10,
           bounds.height > edgePadding.top + edgePadding.bottom + 10 {
            lastAppliedBoundsSize = bounds.size
            setVisibleMapRect(rect, edgePadding: edgePadding, animated: false)
        }
    }

    func clearPendingFit() {
        pendingFit = nil
    }

    override func layout() {
        super.layout()
        guard let fit = pendingFit,
              bounds.width > fit.padding.left + fit.padding.right + 10,
              bounds.height > fit.padding.top + fit.padding.bottom + 10 else {
            return
        }
        let dw = abs(bounds.width - lastAppliedBoundsSize.width)
        let dh = abs(bounds.height - lastAppliedBoundsSize.height)
        if dw > 1 || dh > 1 {
            lastAppliedBoundsSize = bounds.size
            setVisibleMapRect(fit.rect, edgePadding: fit.padding, animated: false)
        }
    }
}

private struct MiniGeoPathMapView: NSViewRepresentable {
    let myBounds: RadioHelpers.GridSquareBounds?
    let theirBounds: RadioHelpers.GridSquareBounds
    let showPartnerDetailOnly: Bool
    let useSatellite: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> FittingMKMapView {
        let mapView = FittingMKMapView()
        mapView.delegate = context.coordinator
        mapView.isScrollEnabled = false
        mapView.isZoomEnabled = false
        mapView.isRotateEnabled = false
        mapView.isPitchEnabled = false
        mapView.showsCompass = false
        mapView.showsZoomControls = false
        mapView.showsScale = false
        mapView.mapType = useSatellite ? .hybrid : .standard
        return mapView
    }

    func updateNSView(_ mapView: FittingMKMapView, context: Context) {
        let targetMapType: MKMapType = useSatellite ? .hybrid : .standard
        if mapView.mapType != targetMapType {
            mapView.mapType = targetMapType
        }

        let key = "\(myBounds?.centerLat ?? -999),\(myBounds?.centerLon ?? -999)|\(theirBounds.centerLat),\(theirBounds.centerLon)|\(theirBounds.maxLat - theirBounds.minLat)|\(showPartnerDetailOnly)"
        guard context.coordinator.lastKey != key else { return }
        context.coordinator.lastKey = key

        if !mapView.annotations.isEmpty {
            mapView.removeAnnotations(mapView.annotations)
        }
        if !mapView.overlays.isEmpty {
            mapView.removeOverlays(mapView.overlays)
        }

        let theirCoord = CLLocationCoordinate2D(latitude: theirBounds.centerLat, longitude: theirBounds.centerLon)
        let theirPin = MKPointAnnotation()
        theirPin.coordinate = theirCoord
        theirPin.title = "相手"
        mapView.addAnnotation(theirPin)

        if !showPartnerDetailOnly, let mb = myBounds {
            let myCoord = CLLocationCoordinate2D(latitude: mb.centerLat, longitude: mb.centerLon)
            let myPin = MKPointAnnotation()
            myPin.coordinate = myCoord
            myPin.title = "自局"
            mapView.addAnnotation(myPin)

            var coords = [myCoord, theirCoord]
            let geodesic = MKGeodesicPolyline(coordinates: &coords, count: 2)
            mapView.addOverlay(geodesic)

            let rect = geodesic.boundingMapRect
            if rect.size.width < 100 && rect.size.height < 100 {
                mapView.clearPendingFit()
                let region = MKCoordinateRegion(
                    center: theirCoord,
                    span: MKCoordinateSpan(latitudeDelta: 0.12, longitudeDelta: 0.12)
                )
                mapView.setRegion(region, animated: false)
            } else {
                mapView.applyVisibleMapRect(
                    rect,
                    edgePadding: NSEdgeInsets(top: 22, left: 18, bottom: 18, right: 18)
                )
            }
        } else {
            var corners = [
                CLLocationCoordinate2D(latitude: theirBounds.minLat, longitude: theirBounds.minLon),
                CLLocationCoordinate2D(latitude: theirBounds.minLat, longitude: theirBounds.maxLon),
                CLLocationCoordinate2D(latitude: theirBounds.maxLat, longitude: theirBounds.maxLon),
                CLLocationCoordinate2D(latitude: theirBounds.maxLat, longitude: theirBounds.minLon)
            ]
            let poly = MKPolygon(coordinates: &corners, count: 4)
            mapView.addOverlay(poly)

            let latSpan = max(0.002, (theirBounds.maxLat - theirBounds.minLat) * 1.15)
            let lonSpan = max(0.002, (theirBounds.maxLon - theirBounds.minLon) * 1.15)
            let region = MKCoordinateRegion(
                center: theirCoord,
                span: MKCoordinateSpan(latitudeDelta: latSpan, longitudeDelta: lonSpan)
            )
            mapView.setRegion(region, animated: false)
            mapView.applyVisibleMapRect(
                poly.boundingMapRect,
                edgePadding: NSEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
            )
        }
    }

    @MainActor
    final class Coordinator: NSObject, MKMapViewDelegate {
        var lastKey: String = ""

        nonisolated func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let poly = overlay as? MKGeodesicPolyline {
                let renderer = MKPolylineRenderer(polyline: poly)
                renderer.strokeColor = NSColor.systemBlue
                renderer.lineWidth = 2.0
                return renderer
            }
            if let polygon = overlay as? MKPolygon {
                let renderer = MKPolygonRenderer(polygon: polygon)
                renderer.strokeColor = NSColor.systemBlue
                renderer.lineWidth = 1.6
                renderer.fillColor = NSColor.systemBlue.withAlphaComponent(0.16)
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}
