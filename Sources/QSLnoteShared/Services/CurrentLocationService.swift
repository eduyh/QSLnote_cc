import Foundation
import CoreLocation
import QSLnoteCore

public struct CurrentLocationResult: Sendable {
    public let latitude: Double
    public let longitude: Double
    public let gridSquare: String
    public let qth: String
    public let jccJcg: String?
    public let geocodingFailed: Bool

    public init(
        latitude: Double,
        longitude: Double,
        gridSquare: String,
        qth: String,
        jccJcg: String?,
        geocodingFailed: Bool
    ) {
        self.latitude = latitude
        self.longitude = longitude
        self.gridSquare = gridSquare
        self.qth = qth
        self.jccJcg = jccJcg
        self.geocodingFailed = geocodingFailed
    }
}

public enum CurrentLocationError: LocalizedError {
    case permissionDenied
    case permissionRestricted
    case timeout
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .permissionDenied:
            #if os(iOS)
            return "位置情報の利用が許可されていません。設定 ＞ プライバシーとセキュリティ ＞ 位置情報サービス で QSLnote を許可してください。"
            #else
            return "位置情報の利用が許可されていません。システム設定 ＞ プライバシーとセキュリティ ＞ 位置情報サービス で QSLnote を許可してください。"
            #endif
        case .permissionRestricted:
            #if os(iOS)
            return "この端末では位置情報サービスが制限されています。"
            #else
            return "この Mac では位置情報サービスが制限されています。"
            #endif
        case .timeout:
            return "現在地の取得がタイムアウトしました。電波状況や Wi-Fi が有効か確認してもう一度お試しください。"
        case .failed(let message):
            return "現在地の取得に失敗しました: \(message)"
        }
    }
}

@MainActor
public final class CurrentLocationService: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var authContinuation: CheckedContinuation<CLAuthorizationStatus, Never>?
    private var locationContinuation: CheckedContinuation<(latitude: Double, longitude: Double), Error>?
    private var timeoutTask: Task<Void, Never>?

    public override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    public func fetchCurrentLocation(overrides: [JCCJCGOverride] = []) async throws -> CurrentLocationResult {
        var status = manager.authorizationStatus
        if status == .notDetermined {
            status = await requestAuthorization()
        }

        switch status {
        case .denied:
            throw CurrentLocationError.permissionDenied
        case .restricted:
            throw CurrentLocationError.permissionRestricted
        default:
            break
        }

        let coords = try await requestCoordinate(timeoutSeconds: 12)
        let gl = RadioHelpers.gridSquare(latitude: coords.latitude, longitude: coords.longitude)

        var qth = ""
        var jccJcg: String?
        var geocodingFailed = false

        do {
            let geocoder = CLGeocoder()
            let location = CLLocation(latitude: coords.latitude, longitude: coords.longitude)
            let placemarks = try await geocoder.reverseGeocodeLocation(
                location,
                preferredLocale: Locale(identifier: "ja_JP")
            )
            if let pm = placemarks.first {
                qth = JCCJCGResolver.formatQTH(
                    prefecture: pm.administrativeArea,
                    locality: pm.locality,
                    subAdministrativeArea: pm.subAdministrativeArea,
                    subLocality: pm.subLocality
                )
                jccJcg = JCCJCGResolver.resolve(
                    prefecture: pm.administrativeArea,
                    locality: pm.locality,
                    subAdministrativeArea: pm.subAdministrativeArea,
                    subLocality: pm.subLocality,
                    overrides: overrides
                )
            }
        } catch {
            geocodingFailed = true
        }

        return CurrentLocationResult(
            latitude: coords.latitude,
            longitude: coords.longitude,
            gridSquare: gl,
            qth: qth,
            jccJcg: jccJcg,
            geocodingFailed: geocodingFailed
        )
    }

    private func requestAuthorization() async -> CLAuthorizationStatus {
        await withCheckedContinuation { continuation in
            self.authContinuation = continuation
            self.manager.requestWhenInUseAuthorization()
        }
    }

    private func requestCoordinate(timeoutSeconds: Double) async throws -> (latitude: Double, longitude: Double) {
        try await withCheckedThrowingContinuation { continuation in
            self.locationContinuation = continuation
            self.timeoutTask?.cancel()
            self.timeoutTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(timeoutSeconds))
                guard let self, let pending = self.locationContinuation else { return }
                self.locationContinuation = nil
                self.manager.stopUpdatingLocation()
                pending.resume(throwing: CurrentLocationError.timeout)
            }
            self.manager.requestLocation()
        }
    }

    private func handleAuthorizationChange(_ status: CLAuthorizationStatus) {
        guard status != .notDetermined, let pending = authContinuation else { return }
        authContinuation = nil
        pending.resume(returning: status)
    }

    private func handleLocationUpdate(latitude: Double, longitude: Double) {
        timeoutTask?.cancel()
        timeoutTask = nil
        guard let pending = locationContinuation else { return }
        locationContinuation = nil
        pending.resume(returning: (latitude, longitude))
    }

    private func handleLocationFailure(code: CLError.Code?, message: String) {
        timeoutTask?.cancel()
        timeoutTask = nil
        guard let pending = locationContinuation else { return }
        locationContinuation = nil
        if code == .denied {
            pending.resume(throwing: CurrentLocationError.permissionDenied)
        } else {
            pending.resume(throwing: CurrentLocationError.failed(message))
        }
    }

    public nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            self?.handleAuthorizationChange(status)
        }
    }

    public nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        let lat = last.coordinate.latitude
        let lon = last.coordinate.longitude
        Task { @MainActor [weak self] in
            self?.handleLocationUpdate(latitude: lat, longitude: lon)
        }
    }

    public nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let code = (error as? CLError)?.code
        let message = error.localizedDescription
        Task { @MainActor [weak self] in
            self?.handleLocationFailure(code: code, message: message)
        }
    }
}
