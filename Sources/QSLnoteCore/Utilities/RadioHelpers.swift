import Foundation
import CoreGraphics

public enum RadioHelpers {
    public struct JapanBandInfo: Sendable, Equatable {
        public let edgeLabel: String
        public let licenseNote: String?
        public let detailTooltip: String

        public init(edgeLabel: String, licenseNote: String?, detailTooltip: String) {
            self.edgeLabel = edgeLabel
            self.licenseNote = licenseNote
            self.detailTooltip = detailTooltip
        }
    }

    public struct BandDefinition: Sendable, Hashable, Codable, Identifiable {
        public var id: String { name }
        public let name: String
        public let lowerMHz: Double
        public let upperMHz: Double
        public let defaultFrequencyMHz: Double
        public let frequencyLabel: String
        public let japanEdgeLabel: String
        public let japanLicenseNote: String?
        public let japanDetailNote: String?

        public var menuLabel: String {
            "\(name) (\(frequencyLabel))"
        }

        public init(
            name: String,
            lowerMHz: Double,
            upperMHz: Double,
            defaultFrequencyMHz: Double,
            frequencyLabel: String,
            japanEdgeLabel: String,
            japanLicenseNote: String? = nil,
            japanDetailNote: String? = nil
        ) {
            self.name = name
            self.lowerMHz = lowerMHz
            self.upperMHz = upperMHz
            self.defaultFrequencyMHz = defaultFrequencyMHz
            self.frequencyLabel = frequencyLabel
            self.japanEdgeLabel = japanEdgeLabel
            self.japanLicenseNote = japanLicenseNote
            self.japanDetailNote = japanDetailNote
        }
    }

    /// Amateur radio bands including Japan allocations.
    public static let bands: [BandDefinition] = [
        BandDefinition(
            name: "2190m", lowerMHz: 0.1357, upperMHz: 0.1378, defaultFrequencyMHz: 0.136, frequencyLabel: "135kHz",
            japanEdgeLabel: "135.7 - 137.8 kHz", japanLicenseNote: "1アマのみ"
        ),
        BandDefinition(
            name: "630m", lowerMHz: 0.472, upperMHz: 0.479, defaultFrequencyMHz: 0.475, frequencyLabel: "475kHz",
            japanEdgeLabel: "472 - 479 kHz", japanLicenseNote: "1アマのみ"
        ),
        BandDefinition(
            name: "160m", lowerMHz: 1.8, upperMHz: 2.0, defaultFrequencyMHz: 1.910, frequencyLabel: "1.9MHz",
            japanEdgeLabel: "1.800 - 1.875 / 1.9075 - 1.9125 MHz", japanLicenseNote: "4アマ不可"
        ),
        BandDefinition(
            name: "80m", lowerMHz: 3.5, upperMHz: 4.0, defaultFrequencyMHz: 3.550, frequencyLabel: "3.5MHz",
            japanEdgeLabel: "3.500 - 3.687 MHz", japanLicenseNote: nil,
            japanDetailNote: "3.500 - 3.580 / 3.599 - 3.612 / 3.662 - 3.687 MHz（3.8MHz帯 3.702 - 3.805 MHzは1・2アマのみ）"
        ),
        BandDefinition(
            name: "40m", lowerMHz: 7.0, upperMHz: 7.3, defaultFrequencyMHz: 7.100, frequencyLabel: "7MHz",
            japanEdgeLabel: "7.000 - 7.200 MHz"
        ),
        BandDefinition(
            name: "30m", lowerMHz: 10.1, upperMHz: 10.15, defaultFrequencyMHz: 10.136, frequencyLabel: "10MHz",
            japanEdgeLabel: "10.100 - 10.150 MHz", japanLicenseNote: "4アマ不可・電話不可"
        ),
        BandDefinition(
            name: "20m", lowerMHz: 14.0, upperMHz: 14.35, defaultFrequencyMHz: 14.074, frequencyLabel: "14MHz",
            japanEdgeLabel: "14.000 - 14.350 MHz", japanLicenseNote: "3・4アマ不可"
        ),
        BandDefinition(
            name: "17m", lowerMHz: 18.068, upperMHz: 18.168, defaultFrequencyMHz: 18.100, frequencyLabel: "18MHz",
            japanEdgeLabel: "18.068 - 18.168 MHz", japanLicenseNote: "4アマ不可"
        ),
        BandDefinition(
            name: "15m", lowerMHz: 21.0, upperMHz: 21.45, defaultFrequencyMHz: 21.074, frequencyLabel: "21MHz",
            japanEdgeLabel: "21.000 - 21.450 MHz"
        ),
        BandDefinition(
            name: "12m", lowerMHz: 24.89, upperMHz: 24.99, defaultFrequencyMHz: 24.915, frequencyLabel: "24MHz",
            japanEdgeLabel: "24.890 - 24.990 MHz", japanLicenseNote: "4アマ不可"
        ),
        BandDefinition(
            name: "10m", lowerMHz: 28.0, upperMHz: 29.7, defaultFrequencyMHz: 28.074, frequencyLabel: "28MHz",
            japanEdgeLabel: "28.000 - 29.700 MHz"
        ),
        BandDefinition(
            name: "6m", lowerMHz: 50.0, upperMHz: 54.0, defaultFrequencyMHz: 50.313, frequencyLabel: "50MHz",
            japanEdgeLabel: "50.000 - 54.000 MHz"
        ),
        BandDefinition(
            name: "2m", lowerMHz: 144.0, upperMHz: 148.0, defaultFrequencyMHz: 145.000, frequencyLabel: "144MHz",
            japanEdgeLabel: "144.000 - 146.000 MHz"
        ),
        BandDefinition(
            name: "70cm", lowerMHz: 430.0, upperMHz: 440.0, defaultFrequencyMHz: 433.000, frequencyLabel: "430MHz",
            japanEdgeLabel: "430.000 - 440.000 MHz"
        ),
        BandDefinition(
            name: "23cm", lowerMHz: 1240.0, upperMHz: 1300.0, defaultFrequencyMHz: 1294.000, frequencyLabel: "1200MHz",
            japanEdgeLabel: "1260 - 1300 MHz"
        ),
        BandDefinition(
            name: "13cm", lowerMHz: 2300.0, upperMHz: 2450.0, defaultFrequencyMHz: 2427.000, frequencyLabel: "2400MHz",
            japanEdgeLabel: "2400 - 2450 MHz"
        )
    ]

    public static var bandNames: [String] { bands.map(\.name) }

    public static let commonModes: [String] = [
        "FM", "AM", "DV", "C4FM", "SSB", "CW", "FT8", "FT4", "RTTY", "JS8", "PSK31", "SSTV"
    ]

    public static let continents: [String] = [
        "AS", "EU", "NA", "SA", "OC", "AF", "AN"
    ]

    public static func band(forFrequencyMHz freq: Double, bands customBands: [BandDefinition] = bands) -> String? {
        for def in customBands {
            if freq >= def.lowerMHz && freq <= def.upperMHz {
                return def.name
            }
        }
        return nil
    }

    public static func defaultFrequency(forBand band: String, bands customBands: [BandDefinition] = bands) -> Double? {
        let lower = band.lowercased()
        return customBands.first(where: { $0.name.lowercased() == lower })?.defaultFrequencyMHz
    }

    public static func japanBandInfo(forBand band: String, frequencyMHz: Double? = nil, bands customBands: [BandDefinition] = bands) -> JapanBandInfo? {
        let lower = band.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let def = customBands.first(where: { $0.name.lowercased() == lower }) else {
            return nil
        }
        if lower == "80m", let freq = frequencyMHz, freq >= 3.700, def.japanDetailNote != nil {
            let detail = def.japanDetailNote ?? "3.702 - 3.805 MHz（1・2アマのみ）"
            return JapanBandInfo(
                edgeLabel: "3.702 - 3.805 MHz",
                licenseNote: "3・4アマ不可",
                detailTooltip: "日本バンドプラン (3.8MHz帯): \(detail)"
            )
        }
        let notePart = def.japanLicenseNote.map { " [\($0)]" } ?? ""
        let tooltip = def.japanDetailNote ?? "日本バンドプラン (\(def.name)): \(def.japanEdgeLabel)\(notePart)"
        return JapanBandInfo(
            edgeLabel: def.japanEdgeLabel,
            licenseNote: def.japanLicenseNote,
            detailTooltip: tooltip
        )
    }

    public static func isDigitalSNRMode(_ mode: String) -> Bool {
        switch mode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() {
        case "FT8", "FT4", "JS8", "JT65", "JT9":
            return true
        default:
            return false
        }
    }

    public static func normalizeRST(_ raw: String, forMode mode: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        guard isDigitalSNRMode(mode) else { return trimmed }

        if trimmed.range(of: #"^[+-]?\d{1,2}$"#, options: .regularExpression) != nil {
            if let value = Int(trimmed) {
                let sign = value < 0 ? "-" : "+"
                return String(format: "%@%02d", sign, abs(value))
            }
        }
        return trimmed
    }

    /// Standard band + mode default frequency in MHz (Japan allocations).
    public static func defaultFrequency(forBand band: String, mode: String) -> Double? {
        let b = band.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let m = mode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

        let ft8Map: [String: Double] = [
            "160m": 1.840, "80m": 3.573, "40m": 7.074, "30m": 10.136,
            "20m": 14.074, "17m": 18.100, "15m": 21.074, "12m": 24.915,
            "10m": 28.074, "6m": 50.313, "2m": 144.460, "70cm": 430.510
        ]
        let ft4Map: [String: Double] = [
            "40m": 7.048, "30m": 10.140, "20m": 14.080, "17m": 18.104,
            "15m": 21.140, "12m": 24.919, "10m": 28.180, "6m": 50.318
        ]
        let cwMap: [String: Double] = [
            "40m": 7.015, "20m": 14.025, "15m": 21.025, "10m": 28.025,
            "6m": 50.090, "2m": 144.050, "70cm": 430.050
        ]
        let fmMap: [String: Double] = [
            "10m": 29.300, "6m": 51.000, "2m": 145.000, "70cm": 433.000, "23cm": 1295.000
        ]
        let ssbMap: [String: Double] = [
            "40m": 7.100, "20m": 14.200, "15m": 21.250, "10m": 28.500,
            "6m": 50.200, "2m": 144.200, "70cm": 430.200
        ]

        switch m {
        case "FT8":
            if let f = ft8Map[b] { return f }
        case "FT4":
            if let f = ft4Map[b] { return f }
        case "CW":
            if let f = cwMap[b] { return f }
        case "FM", "DV", "DSTAR", "C4FM":
            if let f = fmMap[b] { return f }
        case "SSB", "USB", "LSB":
            if let f = ssbMap[b] { return f }
        default:
            break
        }
        return ssbMap[b] ?? defaultFrequency(forBand: b)
    }

    /// Standard tuning step in MHz:
    /// - 70cm / 23cm / 13cm: 20 kHz by default (1 kHz only for narrowband CW/digital modes)
    /// - 10m / 6m / 2m: 20 kHz for FM-family modes (FM / DSTAR / C4FM), 1 kHz otherwise
    /// - HF / MF / LF: 1 kHz
    public static func frequencyStepMHz(forBand band: String, mode: String) -> Double {
        let b = band.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let m = mode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let narrowbandModes: Set<String> = ["CW", "FT8", "FT4", "JS8", "RTTY", "PSK31", "PSK", "BPSK", "JT65", "JT9"]
        let uhfDefault20kHzBands: Set<String> = ["70cm", "23cm", "13cm"]
        if uhfDefault20kHzBands.contains(b) {
            return narrowbandModes.contains(m) ? 0.001 : 0.020
        }
        let fmModes: Set<String> = ["FM", "DV", "DSTAR", "C4FM"]
        let fmChannelBands: Set<String> = ["10m", "6m", "2m"]
        if fmModes.contains(m) && fmChannelBands.contains(b) {
            return 0.020
        }
        return 0.001
    }

    public static func formattedStepLabel(forBand band: String, mode: String) -> String {
        let stepKHz = Int((frequencyStepMHz(forBand: band, mode: mode) * 1000).rounded())
        return "±\(stepKHz)kHz"
    }

    public static func steppedFrequency(from currentMHz: Double?, band: String, mode: String, deltaSteps: Int) -> Double {
        let step = frequencyStepMHz(forBand: band, mode: mode)
        let base = currentMHz ?? defaultFrequency(forBand: band, mode: mode) ?? 433.000
        let raw = base + step * Double(deltaSteps)
        let rounded = (raw * 1000.0).rounded() / 1000.0
        return max(0.001, rounded)
    }

    public static func defaultRST(forMode mode: String) -> String {
        switch mode.uppercased() {
        case "CW", "RTTY", "PSK31", "PSK", "BPSK":
            return "599"
        case "FT8", "FT4", "JS8", "JT65", "JT9":
            return "-10"
        default:
            return "59"
        }
    }

    /// Strips portable/location suffixes such as /P, /M, /1, /QRP, or prefix like J1/
    public static func baseCallsign(_ callsign: String) -> String {
        let cleaned = callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let parts = cleaned.split(separator: "/").map(String.init)
        guard parts.count > 1 else { return cleaned }
        // Heuristic: the longest segment that contains a digit is usually the main callsign
        let withDigits = parts.filter { $0.rangeOfCharacter(from: .decimalDigits) != nil }
        if let best = withDigits.max(by: { $0.count < $1.count }) {
            return best
        }
        return parts.max(by: { $0.count < $1.count }) ?? cleaned
    }

    public static func formatDateTime(_ date: Date, timezone: DisplayTimezone) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = timezone.timeZone
        df.dateFormat = "yyyy-MM-dd HH:mm"
        return df.string(from: date)
    }

    public static func formatCompactDateTime(_ date: Date, timezone: DisplayTimezone) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = timezone.timeZone
        df.dateFormat = "yy/MM/dd HH:mm"
        return df.string(from: date)
    }

    public struct QSOHistoryInfo: Sendable, Equatable {
        public let ordinal: Int
        public let pastBands: [String]

        public init(ordinal: Int, pastBands: [String]) {
            self.ordinal = ordinal
            self.pastBands = pastBands
        }
    }

    private static let bandOrderIndex: [String: Int] = {
        var map: [String: Int] = [:]
        for (idx, def) in bands.enumerated() {
            map[def.name.lowercased()] = idx
        }
        return map
    }()

    /// Returns unique band names sorted in standard band-plan order.
    public static func orderedUniqueBands(from qsos: [QSORecord]) -> [String] {
        let unique = Set(qsos.map { $0.band.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }.filter { !$0.isEmpty })
        return unique.sorted { lhs, rhs in
            let li = bandOrderIndex[lhs] ?? Int.max
            let ri = bandOrderIndex[rhs] ?? Int.max
            if li != ri { return li < ri }
            return lhs < rhs
        }
    }

    /// Computes per-QSO contact ordinal (1-based) and unique bands worked *before* each QSO,
    /// grouped by normalized base callsign (stripping portable suffixes like /P, /1).
    public static func buildHistoryIndex(for qsos: [QSORecord]) -> [UUID: QSOHistoryInfo] {
        let chronological = qsos.sorted { a, b in
            if a.qsoDateTime != b.qsoDateTime { return a.qsoDateTime < b.qsoDateTime }
            if a.createdAt != b.createdAt { return a.createdAt < b.createdAt }
            return a.id.uuidString < b.id.uuidString
        }

        var counts: [String: Int] = [:]
        var seenBands: [String: Set<String>] = [:]
        var result: [UUID: QSOHistoryInfo] = [:]
        result.reserveCapacity(qsos.count)

        for qso in chronological {
            let key = qso.normalizedBaseCallsign
            let nextOrdinal = (counts[key] ?? 0) + 1
            counts[key] = nextOrdinal

            let priorSet = seenBands[key] ?? []
            let sortedPrior = priorSet.sorted { lhs, rhs in
                let li = bandOrderIndex[lhs] ?? Int.max
                let ri = bandOrderIndex[rhs] ?? Int.max
                if li != ri { return li < ri }
                return lhs < rhs
            }
            result[qso.id] = QSOHistoryInfo(ordinal: nextOrdinal, pastBands: sortedPrior)

            let bandLower = qso.band.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !bandLower.isEmpty {
                var updated = priorSet
                updated.insert(bandLower)
                seenBands[key] = updated
            }
        }
        return result
    }

    public static func formatDateOnly(_ date: Date, timezone: DisplayTimezone) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = timezone.timeZone
        df.dateFormat = "yyyy-MM-dd"
        return df.string(from: date)
    }

    public static func formatCompactDate(_ date: Date, timezone: DisplayTimezone) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = timezone.timeZone
        df.dateFormat = "yy/MM/dd"
        return df.string(from: date)
    }

    public static func formatTimeOnly(_ date: Date, timezone: DisplayTimezone) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = timezone.timeZone
        df.dateFormat = "HH:mm"
        return df.string(from: date)
    }

    public static func formatADIFDateUTC(_ date: Date) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(secondsFromGMT: 0)
        df.dateFormat = "yyyyMMdd"
        return df.string(from: date)
    }

    public static func formatADIFTimeUTC(_ date: Date) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(secondsFromGMT: 0)
        df.dateFormat = "HHmmss"
        return df.string(from: date)
    }

    public static func formatADIFTimestampUTC(_ date: Date) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(secondsFromGMT: 0)
        df.dateFormat = "yyyyMMdd HHmmss"
        return df.string(from: date)
    }

    public static func parseADIFDateUTC(_ dateStr: String, timeStr: String? = nil) -> Date? {
        let dClean = dateStr.trimmingCharacters(in: .whitespacesAndNewlines)
        guard dClean.count == 8 else { return nil }
        let tRaw = (timeStr ?? "000000").trimmingCharacters(in: .whitespacesAndNewlines)
        let tClean: String
        if tRaw.count == 4 {
            tClean = tRaw + "00"
        } else if tRaw.count == 6 {
            tClean = tRaw
        } else if tRaw.count > 6 {
            tClean = String(tRaw.prefix(6))
        } else {
            tClean = "000000"
        }

        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(secondsFromGMT: 0)
        df.dateFormat = "yyyyMMddHHmmss"
        return df.date(from: dClean + tClean)
    }

    /// Parses #RRGGBB or #RGB to CGColor (sRGB).
    public static func cgColor(fromHex hex: String, alpha: Double = 1.0) -> CGColor {
        let (r, g, b) = rgbComponents(fromHex: hex)
        return CGColor(srgbRed: r, green: g, blue: b, alpha: max(0, min(1, alpha)))
    }

    public static func rgbComponents(fromHex hex: String) -> (r: CGFloat, g: CGFloat, b: CGFloat) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        if cleaned.count == 3 {
            let chars = Array(cleaned)
            cleaned = "\(chars[0])\(chars[0])\(chars[1])\(chars[1])\(chars[2])\(chars[2])"
        }
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else {
            return (0.1, 0.1, 0.1)
        }
        let r = CGFloat((value >> 16) & 0xFF) / 255.0
        let g = CGFloat((value >> 8) & 0xFF) / 255.0
        let b = CGFloat(value & 0xFF) / 255.0
        return (r, g, b)
    }

    public static func hexString(r: Double, g: Double, b: Double) -> String {
        let ri = max(0, min(255, Int((r * 255).rounded())))
        let gi = max(0, min(255, Int((g * 255).rounded())))
        let bi = max(0, min(255, Int((b * 255).rounded())))
        return String(format: "#%02X%02X%02X", ri, gi, bi)
    }

    /// Detects whether a JCC/JCG code represents JCC or JCG using JARL digit rules:
    /// - 4 digits (city) or 6 digits (ward of designated city) -> JCC
    /// - 5 digits (county/gun) or 5 digits + 1 letter (town/village) -> JCG
    public static func detectJCCJCGKind(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !trimmed.isEmpty else { return nil }

        if trimmed.hasPrefix("JCC") { return "JCC" }
        if trimmed.hasPrefix("JCG") { return "JCG" }

        let compact = trimmed.replacingOccurrences(of: " ", with: "")
        if compact.range(of: #"^C\d{4,6}$"#, options: .regularExpression) != nil {
            return "JCC"
        }
        if compact.range(of: #"^G\d{5}[A-Z]?$"#, options: .regularExpression) != nil {
            return "JCG"
        }
        if compact.range(of: #"^\d{4}$"#, options: .regularExpression) != nil ||
           compact.range(of: #"^\d{6}$"#, options: .regularExpression) != nil {
            return "JCC"
        }
        if compact.range(of: #"^\d{5}[A-Z]?$"#, options: .regularExpression) != nil {
            return "JCG"
        }
        return nil
    }

    /// Normalizes JARL JCC/JCG input while preserving arbitrary non-matching text (e.g. overseas counties).
    public static func normalizeJCCJCG(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let upper = trimmed.uppercased()

        if let match = upper.range(of: #"^JCC\s*(\d{4,6}[A-Z]?)$"#, options: .regularExpression) {
            let code = upper[match].dropFirst(3).trimmingCharacters(in: .whitespaces)
            return "JCC \(code)"
        }
        if let match = upper.range(of: #"^JCG\s*(\d{5}[A-Z]?)$"#, options: .regularExpression) {
            let code = upper[match].dropFirst(3).trimmingCharacters(in: .whitespaces)
            return "JCG \(code)"
        }

        let compact = upper.replacingOccurrences(of: " ", with: "")
        if compact.range(of: #"^C\d{4,6}$"#, options: .regularExpression) != nil {
            return "JCC \(compact.dropFirst())"
        }
        if compact.range(of: #"^G\d{5}[A-Z]?$"#, options: .regularExpression) != nil {
            return "JCG \(compact.dropFirst())"
        }
        if compact.range(of: #"^\d{4}$"#, options: .regularExpression) != nil ||
           compact.range(of: #"^\d{6}$"#, options: .regularExpression) != nil {
            return "JCC \(compact)"
        }
        if compact.range(of: #"^\d{5}[A-Z]?$"#, options: .regularExpression) != nil {
            return "JCG \(compact)"
        }
        return trimmed
    }

    /// Computes a standard 6-character Maidenhead grid locator (e.g. "PM95vq") from WGS84 latitude/longitude.
    public static func gridSquare(latitude: Double, longitude: Double) -> String {
        let clampedLon = max(-180.0, min(179.999999, longitude)) + 180.0
        let clampedLat = max(-90.0, min(89.999999, latitude)) + 90.0

        let fieldLon = Int(floor(clampedLon / 20.0))
        let fieldLat = Int(floor(clampedLat / 10.0))

        let remLon1 = clampedLon - Double(fieldLon) * 20.0
        let remLat1 = clampedLat - Double(fieldLat) * 10.0
        let squareLon = Int(floor(remLon1 / 2.0))
        let squareLat = Int(floor(remLat1))

        let remLon2 = remLon1 - Double(squareLon) * 2.0
        let remLat2 = remLat1 - Double(squareLat)
        let subLon = min(23, max(0, Int(floor(remLon2 / (2.0 / 24.0)))))
        let subLat = min(23, max(0, Int(floor(remLat2 / (1.0 / 24.0)))))

        let upperBase = Int(UnicodeScalar("A").value)
        let lowerBase = Int(UnicodeScalar("a").value)

        let c1 = Character(UnicodeScalar(upperBase + fieldLon)!)
        let c2 = Character(UnicodeScalar(upperBase + fieldLat)!)
        let c3 = Character(String(squareLon))
        let c4 = Character(String(squareLat))
        let c5 = Character(UnicodeScalar(lowerBase + subLon)!)
        let c6 = Character(UnicodeScalar(lowerBase + subLat)!)

        return String([c1, c2, c3, c4, c5, c6])
    }

    public enum QSLPrintSortOrder: String, Codable, CaseIterable, Identifiable, Sendable {
        case jarlBureau
        case chronological
        case callsignAZ

        public var id: String { rawValue }

        public var displayName: String {
            switch self {
            case .jarlBureau: return "JARLビューロー順"
            case .chronological: return "交信日時順"
            case .callsignAZ: return "コールサイン A→Z"
            }
        }
    }

    public struct JARLBureauSortKey: Comparable, Sendable, Equatable {
        public let isOverseas: Bool
        public let areaRank: Int
        public let prefixGroup: Int
        public let prefix: String
        public let suffix: String
        public let fullCallsign: String

        public static func < (lhs: JARLBureauSortKey, rhs: JARLBureauSortKey) -> Bool {
            if lhs.isOverseas != rhs.isOverseas { return !lhs.isOverseas }
            if lhs.isOverseas {
                return lhs.fullCallsign < rhs.fullCallsign
            }
            if lhs.areaRank != rhs.areaRank { return lhs.areaRank < rhs.areaRank }
            if lhs.prefixGroup != rhs.prefixGroup { return lhs.prefixGroup < rhs.prefixGroup }
            if lhs.prefix != rhs.prefix { return lhs.prefix < rhs.prefix }
            if lhs.suffix != rhs.suffix { return lhs.suffix < rhs.suffix }
            return lhs.fullCallsign < rhs.fullCallsign
        }
    }

    /// Computes a JARL bureau sorting key. When `qslVia` looks like a manager callsign
    /// (not BURO/DIRECT/etc.), routing uses `qslVia`.
    public static func jarlBureauSortKey(forCallsign callsign: String, qslVia: String = "") -> JARLBureauSortKey {
        let routingRaw = routingCallsignForBureau(callsign: callsign, qslVia: qslVia)
        let base = baseCallsign(routingRaw)

        let chars = Array(base)
        // Standard JA-JS: J[A-S][0-9][A-Z]+
        if chars.count >= 4,
           chars[0] == "J",
           chars[1] >= "A" && chars[1] <= "S",
           chars[2].isASCII && chars[2].isNumber,
           let digit = chars[2].wholeNumberValue {
            let areaRank = digit == 0 ? 10 : digit
            let prefix = String(chars[0...2])
            let suffix = String(chars[3...])
            return JARLBureauSortKey(isOverseas: false, areaRank: areaRank, prefixGroup: 0, prefix: prefix, suffix: suffix, fullCallsign: base)
        }

        // 7J-7N (all belong to 1-area in JARL bureau sorting)
        if chars.count >= 4,
           chars[0] == "7",
           chars[1] >= "J" && chars[1] <= "N",
           chars[2] >= "1" && chars[2] <= "4" {
            let prefix = String(chars[0...2])
            let suffix = String(chars[3...])
            return JARLBureauSortKey(isOverseas: false, areaRank: 1, prefixGroup: 1, prefix: prefix, suffix: suffix, fullCallsign: base)
        }

        // 8J-8N special event stations: 8[J-N][0-9][A-Z0-9]+
        if chars.count >= 4,
           chars[0] == "8",
           chars[1] >= "J" && chars[1] <= "N",
           chars[2].isASCII && chars[2].isNumber,
           let digit = chars[2].wholeNumberValue {
            let areaRank = digit == 0 ? 10 : digit
            let prefix = String(chars[0...2])
            let suffix = String(chars[3...])
            return JARLBureauSortKey(isOverseas: false, areaRank: areaRank, prefixGroup: 2, prefix: prefix, suffix: suffix, fullCallsign: base)
        }

        // Overseas DX station
        return JARLBureauSortKey(isOverseas: true, areaRank: 99, prefixGroup: 99, prefix: base, suffix: "", fullCallsign: base)
    }

    private static func routingCallsignForBureau(callsign: String, qslVia: String) -> String {
        let via = qslVia.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let ignored: Set<String> = ["BURO", "BUREAU", "JARL", "DIRECT", "NONE", "NO", "LOTW", "EQSL", "HQSL", "NOQSL"]
        if !via.isEmpty && !ignored.contains(via) {
            let hasLetter = via.contains(where: { $0.isASCII && $0.isLetter })
            let hasDigit = via.contains(where: { $0.isASCII && $0.isNumber })
            let validChars = via.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "/") }
            if hasLetter && hasDigit && validChars {
                return via
            }
        }
        return callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    // MARK: - Grid Locator, Geo Path, Wavelength & Callsign Helpers

    public struct GridSquareBounds: Sendable, Equatable {
        public let minLat: Double
        public let maxLat: Double
        public let minLon: Double
        public let maxLon: Double
        public let centerLat: Double
        public let centerLon: Double

        public init(minLat: Double, maxLat: Double, minLon: Double, maxLon: Double) {
            self.minLat = minLat
            self.maxLat = maxLat
            self.minLon = minLon
            self.maxLon = maxLon
            self.centerLat = (minLat + maxLat) / 2.0
            self.centerLon = (minLon + maxLon) / 2.0
        }
    }

    /// Parses a 4-character or 6-character Maidenhead grid locator (e.g. "PM95", "PM95vq").
    public static func coordinates(forGridSquare raw: String) -> GridSquareBounds? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let chars = Array(s)
        guard chars.count == 4 || chars.count == 6 else { return nil }

        guard let fLonScalar = chars[0].asciiValue, fLonScalar >= 65 && fLonScalar <= 82, // A..R
              let fLatScalar = chars[1].asciiValue, fLatScalar >= 65 && fLatScalar <= 82, // A..R
              let sLonScalar = chars[2].asciiValue, sLonScalar >= 48 && sLonScalar <= 57, // 0..9
              let sLatScalar = chars[3].asciiValue, sLatScalar >= 48 && sLatScalar <= 57  // 0..9
        else { return nil }

        var minLon = Double(fLonScalar - 65) * 20.0 - 180.0 + Double(sLonScalar - 48) * 2.0
        var minLat = Double(fLatScalar - 65) * 10.0 - 90.0 + Double(sLatScalar - 48) * 1.0
        var lonSpan = 2.0
        var latSpan = 1.0

        if chars.count == 6 {
            guard let subLonScalar = chars[4].asciiValue, subLonScalar >= 65 && subLonScalar <= 88, // A..X
                  let subLatScalar = chars[5].asciiValue, subLatScalar >= 65 && subLatScalar <= 88  // A..X
            else { return nil }
            lonSpan = 2.0 / 24.0
            latSpan = 1.0 / 24.0
            minLon += Double(subLonScalar - 65) * lonSpan
            minLat += Double(subLatScalar - 65) * latSpan
        }

        return GridSquareBounds(
            minLat: minLat,
            maxLat: minLat + latSpan,
            minLon: minLon,
            maxLon: minLon + lonSpan
        )
    }

    public struct GeoPathInfo: Sendable, Equatable {
        public let distanceKm: Double
        public let shortPathAzimuthDeg: Double
        public let longPathAzimuthDeg: Double
        public let compassLabel: String
    }

    /// Computes spherical distance (km), short/long path azimuth (deg), and 16-point Japanese compass direction.
    public static func geoPath(fromLat: Double, fromLon: Double, toLat: Double, toLon: Double) -> GeoPathInfo {
        let earthRadiusKm = 6371.0088
        let deg2rad = Double.pi / 180.0
        let rad2deg = 180.0 / Double.pi

        let phi1 = fromLat * deg2rad
        let phi2 = toLat * deg2rad
        let dPhi = (toLat - fromLat) * deg2rad
        let dLam = (toLon - fromLon) * deg2rad

        let sinDPhi = sin(dPhi / 2.0)
        let sinDLam = sin(dLam / 2.0)
        let a = sinDPhi * sinDPhi + cos(phi1) * cos(phi2) * sinDLam * sinDLam
        let c = 2.0 * atan2(sqrt(min(1.0, max(0.0, a))), sqrt(max(0.0, 1.0 - a)))
        let distanceKm = earthRadiusKm * c

        let y = sin(dLam) * cos(phi2)
        let x = cos(phi1) * sin(phi2) - sin(phi1) * cos(phi2) * cos(dLam)
        let rawBearing = atan2(y, x) * rad2deg
        let shortAz = (rawBearing + 360.0).truncatingRemainder(dividingBy: 360.0)
        let longAz = (shortAz + 180.0).truncatingRemainder(dividingBy: 360.0)

        let directions = [
            "北 (N)", "北北東 (NNE)", "北東 (NE)", "東北東 (ENE)",
            "東 (E)", "東南東 (ESE)", "南東 (SE)", "南南東 (SSE)",
            "南 (S)", "南南西 (SSW)", "南西 (SW)", "西南西 (WSW)",
            "西 (W)", "西北西 (WNW)", "北西 (NW)", "北北西 (NNW)"
        ]
        let idx = Int(((shortAz + 11.25).truncatingRemainder(dividingBy: 360.0)) / 22.5) % 16

        return GeoPathInfo(
            distanceKm: distanceKm,
            shortPathAzimuthDeg: shortAz,
            longPathAzimuthDeg: longAz,
            compassLabel: directions[idx]
        )
    }

    public static func wavelengthMeters(frequencyMHz: Double) -> Double? {
        guard frequencyMHz > 0 else { return nil }
        return 299.792458 / frequencyMHz
    }

    public static func halfWaveDipoleMeters(frequencyMHz: Double, velocityFactor: Double = 0.95) -> Double? {
        guard let lambda = wavelengthMeters(frequencyMHz: frequencyMHz) else { return nil }
        return lambda * 0.5 * velocityFactor
    }

    public static func quarterWaveElementMeters(frequencyMHz: Double, velocityFactor: Double = 0.95) -> Double? {
        guard let lambda = wavelengthMeters(frequencyMHz: frequencyMHz) else { return nil }
        return lambda * 0.25 * velocityFactor
    }

    /// Returns a human-readable Japanese call area label for domestic callsigns (including /0-/9 portable suffix).
    public static func japanCallAreaInfo(forCallsign raw: String) -> String? {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !cleaned.isEmpty else { return nil }

        let areaNames: [Int: String] = [
            1: "1エリア（関東・山梨）",
            2: "2エリア（東海）",
            3: "3エリア（関西）",
            4: "4エリア（中国）",
            5: "5エリア（四国）",
            6: "6エリア（九州・沖縄）",
            7: "7エリア（東北）",
            8: "8エリア（北海道）",
            9: "9エリア（北陸）",
            0: "0エリア（信越）"
        ]

        let parts = cleaned.split(separator: "/").map(String.init)
        let base = baseCallsign(cleaned)
        let chars = Array(base)

        let homeArea: Int?
        if chars.count >= 4, chars[0] == "J", chars[1] >= "A" && chars[1] <= "S", let d = chars[2].wholeNumberValue {
            homeArea = d
        } else if chars.count >= 4, chars[0] == "7", chars[1] >= "J" && chars[1] <= "N", chars[2] >= "1" && chars[2] <= "4" {
            homeArea = 1
        } else if chars.count >= 4, chars[0] == "8", chars[1] >= "J" && chars[1] <= "N", let d = chars[2].wholeNumberValue {
            homeArea = d
        } else {
            homeArea = nil
        }

        guard let homeArea, let homeLabel = areaNames[homeArea] else { return nil }

        if let portablePart = parts.first(where: { $0.count == 1 && $0.first?.isNumber == true }),
           let pDigit = Int(portablePart),
           let pLabel = areaNames[pDigit] {
            if pDigit == homeArea {
                return "\(homeLabel)（常置エリア移動）"
            }
            return "移動先: \(pLabel) / 常置: \(homeLabel)"
        }
        return homeLabel
    }

    /// Official ITU phonetic alphabet & digits table for reference cheat sheets.
    public static let ituPhoneticTable: [(char: String, word: String)] = [
        ("A", "Alfa"), ("B", "Bravo"), ("C", "Charlie"), ("D", "Delta"), ("E", "Echo"),
        ("F", "Foxtrot"), ("G", "Golf"), ("H", "Hotel"), ("I", "India"), ("J", "Juliett"),
        ("K", "Kilo"), ("L", "Lima"), ("M", "Mike"), ("N", "November"), ("O", "Oscar"),
        ("P", "Papa"), ("Q", "Quebec"), ("R", "Romeo"), ("S", "Sierra"), ("T", "Tango"),
        ("U", "Uniform"), ("V", "Victor"), ("W", "Whiskey"), ("X", "X-ray"), ("Y", "Yankee"), ("Z", "Zulu"),
        ("0", "Zero"), ("1", "One"), ("2", "Two"), ("3", "Three"), ("4", "Four"),
        ("5", "Five"), ("6", "Six"), ("7", "Seven"), ("8", "Eight"), ("9", "Nine")
    ]

    /// Japan Radio Station Operation Regulations Appendix 5 Wabun phonetic table (和文通話表).
    public static let wabunPhoneticTable: [(char: String, phrase: String)] = [
        ("ア", "朝日のア"), ("イ", "いろはのイ"), ("ウ", "上野のウ"), ("エ", "英語のエ"), ("オ", "大阪のオ"),
        ("カ", "為替のカ"), ("キ", "切手のキ"), ("ク", "クラブのク"), ("ケ", "景色のケ"), ("コ", "子供のコ"),
        ("サ", "桜のサ"), ("シ", "新聞のシ"), ("ス", "すずめのス"), ("セ", "世界のセ"), ("ソ", "そろばんのソ"),
        ("タ", "煙草のタ"), ("チ", "ちどりのチ"), ("ツ", "つるかめのツ"), ("テ", "手紙のテ"), ("ト", "東京のト"),
        ("ナ", "名古屋のナ"), ("ニ", "日本のに"), ("ヌ", "沼津のヌ"), ("ネ", "ねずみのネ"), ("ノ", "野原のノ"),
        ("ハ", "はがきのハ"), ("ヒ", "飛行機のヒ"), ("フ", "富士山のフ"), ("ヘ", "平和のヘ"), ("ホ", "保険のホ"),
        ("マ", "マッチのマ"), ("ミ", "三笠のミ"), ("ム", "無線のム"), ("メ", "明治のメ"), ("モ", "もみじのモ"),
        ("ヤ", "大和のヤ"), ("ユ", "弓矢のユ"), ("ヨ", "吉野のヨ"),
        ("ラ", "ラジオのラ"), ("リ", "りんごのリ"), ("ル", "るすいのル"), ("レ", "れんげのレ"), ("ロ", "ローマのロ"),
        ("ワ", "わらびのワ"), ("ヰ", "ゐどのヰ"), ("ヱ", "かぎのあるヱ"), ("ヲ", "尾張のヲ"), ("ン", "おしまいのン"),
        ("゛", "濁点"), ("゜", "半濁点"), ("ー", "長音"),
        ("0", "数字のゼロ"), ("1", "数字のひと"), ("2", "数字のに"), ("3", "数字のさん"), ("4", "数字のよん"),
        ("5", "数字のご"), ("6", "数字のろく"), ("7", "数字のなな"), ("8", "数字のはち"), ("9", "数字のきゅう")
    ]

    /// Wabun phonetic table organized in strict 5-column Gojūon rows (ア行〜ワ行 + 記号 + 数字).
    public static let wabunPhoneticGojuonRows: [(rowTitle: String, items: [(char: String, phrase: String)?])] = {
        let map = Dictionary(uniqueKeysWithValues: wabunPhoneticTable.map { ($0.char, $0.phrase) })
        func entry(_ ch: String?) -> (char: String, phrase: String)? {
            guard let ch, let phrase = map[ch] else { return nil }
            return (ch, phrase)
        }
        return [
            ("ア行", [entry("ア"), entry("イ"), entry("ウ"), entry("エ"), entry("オ")]),
            ("カ行", [entry("カ"), entry("キ"), entry("ク"), entry("ケ"), entry("コ")]),
            ("サ行", [entry("サ"), entry("シ"), entry("ス"), entry("セ"), entry("ソ")]),
            ("タ行", [entry("タ"), entry("チ"), entry("ツ"), entry("テ"), entry("ト")]),
            ("ナ行", [entry("ナ"), entry("ニ"), entry("ヌ"), entry("ネ"), entry("ノ")]),
            ("ハ行", [entry("ハ"), entry("ヒ"), entry("フ"), entry("ヘ"), entry("ホ")]),
            ("マ行", [entry("マ"), entry("ミ"), entry("ム"), entry("メ"), entry("モ")]),
            ("ヤ行", [entry("ヤ"), nil, entry("ユ"), nil, entry("ヨ")]),
            ("ラ行", [entry("ラ"), entry("リ"), entry("ル"), entry("レ"), entry("ロ")]),
            ("ワ行", [entry("ワ"), entry("ヰ"), entry("ヱ"), entry("ヲ"), entry("ン")]),
            ("記号", [entry("゛"), entry("゜"), entry("ー"), nil, nil]),
            ("数字", [entry("0"), entry("1"), entry("2"), entry("3"), entry("4")]),
            ("数字", [entry("5"), entry("6"), entry("7"), entry("8"), entry("9")])
        ]
    }()

    public struct JapanCallAreaReference: Identifiable, Sendable, Equatable {
        public let id: Int
        public let areaDigit: String
        public let portableSuffix: String
        public let regionName: String
        public let prefectures: String
    }

    /// Japanese amateur radio call areas (JARL bureau order: 1..9, 0).
    public static let japanCallAreas: [JapanCallAreaReference] = [
        JapanCallAreaReference(id: 1, areaDigit: "1", portableSuffix: "/1", regionName: "関東・山梨", prefectures: "茨城・栃木・群馬・埼玉・千葉・東京・神奈川・山梨（7J–7Nも1エリア）"),
        JapanCallAreaReference(id: 2, areaDigit: "2", portableSuffix: "/2", regionName: "東海", prefectures: "岐阜・静岡・愛知・三重"),
        JapanCallAreaReference(id: 3, areaDigit: "3", portableSuffix: "/3", regionName: "関西", prefectures: "滋賀・京都・大阪・兵庫・奈良・和歌山"),
        JapanCallAreaReference(id: 4, areaDigit: "4", portableSuffix: "/4", regionName: "中国", prefectures: "鳥取・島根・岡山・広島・山口"),
        JapanCallAreaReference(id: 5, areaDigit: "5", portableSuffix: "/5", regionName: "四国", prefectures: "徳島・香川・愛媛・高知"),
        JapanCallAreaReference(id: 6, areaDigit: "6", portableSuffix: "/6", regionName: "九州・沖縄", prefectures: "福岡・佐賀・長崎・熊本・大分・宮崎・鹿児島・沖縄"),
        JapanCallAreaReference(id: 7, areaDigit: "7", portableSuffix: "/7", regionName: "東北", prefectures: "青森・岩手・宮城・秋田・山形・福島"),
        JapanCallAreaReference(id: 8, areaDigit: "8", portableSuffix: "/8", regionName: "北海道", prefectures: "北海道全域"),
        JapanCallAreaReference(id: 9, areaDigit: "9", portableSuffix: "/9", regionName: "北陸", prefectures: "富山・石川・福井"),
        JapanCallAreaReference(id: 0, areaDigit: "0", portableSuffix: "/0", regionName: "信越", prefectures: "新潟・長野")
    ]

    public static let portableSuffixNotes: [(suffix: String, meaning: String)] = [
        ("/1〜/0", "該当エリアでの移動運用（常置場所と異なるエリア）"),
        ("/P", "ポータブル / 野外・移動運用"),
        ("/M", "モービル / 車両移動運用"),
        ("/MM", "マリタイムモービル / 船舶運用"),
        ("/AM", "エアロモービル / 航空機運用"),
        ("/QRP", "小電力運用（一般に5W以下）")
    ]

    /// Converts hiragana/katakana (decomposing dakuten/handakuten, normalizing small kana) and digits into Wabun phonetic phrases.
    public static func wabunPhoneticSpelling(for raw: String) -> [(char: String, phrase: String)] {
        let lookup = Dictionary(uniqueKeysWithValues: wabunPhoneticTable.map { ($0.char, $0.phrase) })
        let katakana = raw.applyingTransform(.hiraganaToKatakana, reverse: false) ?? raw
        let decomposed = katakana.decomposedStringWithCanonicalMapping

        var result: [(char: String, phrase: String)] = []
        for scalar in decomposed.unicodeScalars {
            let mapped: String
            switch scalar.value {
            case 0x3099, 0x309B: mapped = "゛" // combining / standalone dakuten
            case 0x309A, 0x309C: mapped = "゜" // combining / standalone handakuten
            case 0x30A1: mapped = "ア" // ァ
            case 0x30A3: mapped = "イ" // ィ
            case 0x30A5: mapped = "ウ" // ゥ
            case 0x30A7: mapped = "エ" // ェ
            case 0x30A9: mapped = "オ" // ォ
            case 0x30C3: mapped = "ツ" // ッ
            case 0x30E3: mapped = "ヤ" // ャ
            case 0x30E5: mapped = "ユ" // ュ
            case 0x30E7: mapped = "ヨ" // ョ
            case 0x30EE: mapped = "ワ" // ヮ
            case 0xFF10...0xFF19: // full-width digits ０..９
                mapped = String(scalar.value - 0xFF10)
            default:
                mapped = String(scalar)
            }
            if let phrase = lookup[mapped] {
                result.append((mapped, phrase))
            }
        }
        return result
    }

    /// Returns official ITU phonetic spelling tuples for each character of a callsign.
    public static func phoneticSpelling(forCallsign raw: String) -> [(char: String, word: String)] {
        let table: [Character: String] = [
            "A": "Alfa", "B": "Bravo", "C": "Charlie", "D": "Delta", "E": "Echo",
            "F": "Foxtrot", "G": "Golf", "H": "Hotel", "I": "India", "J": "Juliett",
            "K": "Kilo", "L": "Lima", "M": "Mike", "N": "November", "O": "Oscar",
            "P": "Papa", "Q": "Quebec", "R": "Romeo", "S": "Sierra", "T": "Tango",
            "U": "Uniform", "V": "Victor", "W": "Whiskey", "X": "X-ray", "Y": "Yankee", "Z": "Zulu",
            "0": "Zero", "1": "One", "2": "Two", "3": "Three", "4": "Four",
            "5": "Five", "6": "Six", "7": "Seven", "8": "Eight", "9": "Nine",
            "/": "Stroke", "-": "Dash"
        ]
        return raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased().compactMap { ch in
            guard let word = table[ch] else { return nil }
            return (String(ch), word)
        }
    }
}
