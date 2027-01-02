import Foundation
import CoreLocation
import QSLnoteCore

@MainActor
public final class LocationLookupService {
    private struct CachedPlacemark: Sendable {
        let prefecture: String?
        let locality: String?
        let subAdministrativeArea: String?
        let subLocality: String?
        let country: String?
        let isoCountryCode: String?
    }

    private var addressToGLCache: [String: String] = [:]
    private var glToPlacemarkCache: [String: CachedPlacemark] = [:]

    public init() {}

    public func lookupGridSquare(primaryAddress: String, fallbackAddress: String?) async -> String? {
        let primary = primaryAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !primary.isEmpty else { return nil }

        if let cached = addressToGLCache[primary] {
            return cached
        }

        if let resolved = await geocodeAddressToGL(primary) {
            addressToGLCache[primary] = resolved
            return resolved
        }

        if let fallback = fallbackAddress?.trimmingCharacters(in: .whitespacesAndNewlines),
           !fallback.isEmpty,
           fallback != primary,
           let resolved = await geocodeAddressToGL(fallback) {
            addressToGLCache[primary] = resolved
            return resolved
        }

        return nil
    }

    public func reverseLookupGridSquare(
        _ gridSquare: String,
        bounds: RadioHelpers.GridSquareBounds,
        overrides: [JCCJCGOverride]
    ) async -> (jccJcg: String?, qth: String)? {
        let key = gridSquare.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !key.isEmpty else { return nil }

        if let cached = glToPlacemarkCache[key] {
            let jcc = JCCJCGResolver.resolve(
                prefecture: cached.prefecture,
                locality: cached.locality,
                subAdministrativeArea: cached.subAdministrativeArea,
                subLocality: cached.subLocality,
                overrides: overrides
            )
            let qth = LocationAutoFillState.formatPlacemarkQTH(
                prefecture: cached.prefecture,
                locality: cached.locality,
                subAdministrativeArea: cached.subAdministrativeArea,
                subLocality: cached.subLocality,
                country: cached.country,
                isoCountryCode: cached.isoCountryCode
            )
            return (jcc, qth)
        }

        do {
            let geocoder = CLGeocoder()
            let location = CLLocation(latitude: bounds.centerLat, longitude: bounds.centerLon)
            let placemarks = try await geocoder.reverseGeocodeLocation(
                location,
                preferredLocale: Locale(identifier: "ja_JP")
            )
            guard let pm = placemarks.first else { return nil }
            let cached = CachedPlacemark(
                prefecture: pm.administrativeArea,
                locality: pm.locality,
                subAdministrativeArea: pm.subAdministrativeArea,
                subLocality: pm.subLocality,
                country: pm.country,
                isoCountryCode: pm.isoCountryCode
            )
            glToPlacemarkCache[key] = cached

            let jcc = JCCJCGResolver.resolve(
                prefecture: cached.prefecture,
                locality: cached.locality,
                subAdministrativeArea: cached.subAdministrativeArea,
                subLocality: cached.subLocality,
                overrides: overrides
            )
            let qth = LocationAutoFillState.formatPlacemarkQTH(
                prefecture: cached.prefecture,
                locality: cached.locality,
                subAdministrativeArea: cached.subAdministrativeArea,
                subLocality: cached.subLocality,
                country: cached.country,
                isoCountryCode: cached.isoCountryCode
            )
            return (jcc, qth)
        } catch {
            return nil
        }
    }

    private func geocodeAddressToGL(_ address: String) async -> String? {
        do {
            let geocoder = CLGeocoder()
            let placemarks = try await geocoder.geocodeAddressString(
                address,
                in: nil,
                preferredLocale: Locale(identifier: "ja_JP")
            )
            let chosen = placemarks.first(where: { $0.isoCountryCode?.uppercased() == "JP" }) ?? placemarks.first
            guard let coord = chosen?.location?.coordinate else { return nil }
            return RadioHelpers.gridSquare(latitude: coord.latitude, longitude: coord.longitude).uppercased()
        } catch {
            return nil
        }
    }
}
