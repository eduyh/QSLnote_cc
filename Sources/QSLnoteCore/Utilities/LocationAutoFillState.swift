import Foundation

public enum LocationAutoFillKey: String, Equatable, Sendable {
    case jcc
    case gridSquare
}

public enum LocationLookupRequest: Equatable, Sendable {
    case none
    case gridSquareFromJCC(generation: Int, code: String, primaryAddress: String, fallbackAddress: String?)
    case jccAndQTHFromGridSquare(generation: Int, gridSquare: String, bounds: RadioHelpers.GridSquareBounds)
}

public struct LocationAutoFillUpdate: Equatable, Sendable {
    public var jccJcg: String
    public var gridSquare: String
    public var qth: String
    public var lookupRequest: LocationLookupRequest

    public init(jccJcg: String, gridSquare: String, qth: String, lookupRequest: LocationLookupRequest) {
        self.jccJcg = jccJcg
        self.gridSquare = gridSquare
        self.qth = qth
        self.lookupRequest = lookupRequest
    }
}

/// Deterministic state machine for bidirectional, first-entered-wins location auto-fill:
/// - `JCC/JCG` first -> `QTH` immediately (offline) + async `GL` lookup request.
/// - `GL` first -> async `JCC/JCG` + `QTH` reverse lookup request.
/// - Manually edited fields are never overwritten or cleared by later key edits.
public struct LocationAutoFillState: Equatable, Sendable {
    public private(set) var key: LocationAutoFillKey? = nil
    public private(set) var jccAutoFilled: Bool = false
    public private(set) var glAutoFilled: Bool = false
    public private(set) var qthAutoFilled: Bool = false
    public private(set) var generation: Int = 0

    public init() {}

    public mutating func reset() {
        generation += 1
        key = nil
        jccAutoFilled = false
        glAutoFilled = false
        qthAutoFilled = false
    }

    public mutating func userEditedJCC(
        _ newValue: String,
        currentGL: String,
        currentQTH: String,
        overrides: [JCCJCGOverride] = []
    ) -> LocationAutoFillUpdate {
        jccAutoFilled = false
        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.isEmpty {
            generation += 1
            if key == .jcc {
                let nextGL = glAutoFilled ? "" : currentGL
                let nextQTH = qthAutoFilled ? "" : currentQTH
                glAutoFilled = false
                qthAutoFilled = false
                key = nil
                return LocationAutoFillUpdate(
                    jccJcg: newValue,
                    gridSquare: nextGL,
                    qth: nextQTH,
                    lookupRequest: .none
                )
            }
            return LocationAutoFillUpdate(
                jccJcg: newValue,
                gridSquare: currentGL,
                qth: currentQTH,
                lookupRequest: .none
            )
        }

        if key == nil {
            key = .jcc
        }

        guard let resolved = JCCJCGResolver.lookupByCode(trimmed, overrides: overrides) else {
            if key == .jcc {
                generation += 1
            }
            return LocationAutoFillUpdate(
                jccJcg: newValue,
                gridSquare: currentGL,
                qth: currentQTH,
                lookupRequest: .none
            )
        }

        var nextQTH = currentQTH
        if currentQTH.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || qthAutoFilled {
            nextQTH = resolved.fullDisplayName
            qthAutoFilled = true
        }

        if currentGL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || glAutoFilled {
            generation += 1
            let fallback: String? = (!resolved.subAreas.isEmpty && resolved.areaName.hasSuffix("郡"))
                ? "\(resolved.prefecture)\(resolved.subAreas[0])"
                : nil
            return LocationAutoFillUpdate(
                jccJcg: newValue,
                gridSquare: currentGL,
                qth: nextQTH,
                lookupRequest: .gridSquareFromJCC(
                    generation: generation,
                    code: resolved.code,
                    primaryAddress: resolved.fullDisplayName,
                    fallbackAddress: fallback
                )
            )
        }

        return LocationAutoFillUpdate(
            jccJcg: newValue,
            gridSquare: currentGL,
            qth: nextQTH,
            lookupRequest: .none
        )
    }

    public mutating func userEditedGridSquare(
        _ newValue: String,
        currentJCC: String,
        currentQTH: String
    ) -> LocationAutoFillUpdate {
        glAutoFilled = false
        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

        if trimmed.isEmpty {
            generation += 1
            if key == .gridSquare {
                let nextJCC = jccAutoFilled ? "" : currentJCC
                let nextQTH = qthAutoFilled ? "" : currentQTH
                jccAutoFilled = false
                qthAutoFilled = false
                key = nil
                return LocationAutoFillUpdate(
                    jccJcg: nextJCC,
                    gridSquare: newValue,
                    qth: nextQTH,
                    lookupRequest: .none
                )
            }
            return LocationAutoFillUpdate(
                jccJcg: currentJCC,
                gridSquare: newValue,
                qth: currentQTH,
                lookupRequest: .none
            )
        }

        if key == nil {
            key = .gridSquare
        }

        guard let bounds = RadioHelpers.coordinates(forGridSquare: trimmed) else {
            if key == .gridSquare {
                generation += 1
            }
            return LocationAutoFillUpdate(
                jccJcg: currentJCC,
                gridSquare: newValue,
                qth: currentQTH,
                lookupRequest: .none
            )
        }

        let needsJCC = currentJCC.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || jccAutoFilled
        let needsQTH = currentQTH.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (qthAutoFilled && key == .gridSquare)
        if needsJCC || needsQTH {
            generation += 1
            return LocationAutoFillUpdate(
                jccJcg: currentJCC,
                gridSquare: newValue,
                qth: currentQTH,
                lookupRequest: .jccAndQTHFromGridSquare(
                    generation: generation,
                    gridSquare: trimmed,
                    bounds: bounds
                )
            )
        }

        return LocationAutoFillUpdate(
            jccJcg: currentJCC,
            gridSquare: newValue,
            qth: currentQTH,
            lookupRequest: .none
        )
    }

    public mutating func userEditedQTH() {
        qthAutoFilled = false
    }

    public mutating func applyGridSquareLookupResult(
        generation: Int,
        resolvedGL: String,
        currentGL: String
    ) -> String? {
        guard generation == self.generation,
              !resolvedGL.isEmpty,
              currentGL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || glAutoFilled
        else {
            return nil
        }
        glAutoFilled = true
        return resolvedGL.uppercased()
    }

    public mutating func applyReverseGLLookupResult(
        generation: Int,
        resolvedJCC: String?,
        resolvedQTH: String,
        currentJCC: String,
        currentQTH: String
    ) -> (jcc: String, qth: String, didChange: Bool) {
        guard generation == self.generation else {
            return (currentJCC, currentQTH, false)
        }

        var nextJCC = currentJCC
        if currentJCC.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || jccAutoFilled {
            if let resolvedJCC, !resolvedJCC.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                nextJCC = resolvedJCC
                jccAutoFilled = true
            } else if jccAutoFilled {
                nextJCC = ""
                jccAutoFilled = false
            }
        }

        var nextQTH = currentQTH
        if currentQTH.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (qthAutoFilled && key == .gridSquare) {
            let trimmedQTH = resolvedQTH.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedQTH.isEmpty {
                nextQTH = trimmedQTH
                qthAutoFilled = true
            } else if qthAutoFilled && key == .gridSquare {
                nextQTH = ""
                qthAutoFilled = false
            }
        }

        return (nextJCC, nextQTH, nextJCC != currentJCC || nextQTH != currentQTH)
    }

    public static func formatPlacemarkQTH(
        prefecture: String?,
        locality: String?,
        subAdministrativeArea: String?,
        subLocality: String?,
        country: String?,
        isoCountryCode: String?
    ) -> String {
        if isoCountryCode == nil || isoCountryCode?.uppercased() == "JP" {
            let jp = JCCJCGResolver.formatQTH(
                prefecture: prefecture,
                locality: locality,
                subAdministrativeArea: subAdministrativeArea,
                subLocality: subLocality
            )
            if !jp.isEmpty {
                return jp
            }
        }

        var parts: [String] = []
        for candidate in [locality, prefecture, country] {
            let trimmed = candidate?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !trimmed.isEmpty, !parts.contains(trimmed) else { continue }
            parts.append(trimmed)
        }
        return parts.joined(separator: ", ")
    }
}
