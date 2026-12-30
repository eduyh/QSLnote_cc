import Foundation

public enum AwardProgram: String, Codable, CaseIterable, Identifiable, Sendable {
    case pota
    case sota

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .pota: return "POTA"
        case .sota: return "SOTA"
        }
    }
}

public enum AwardExternalLinks {
    public static let potaHomeURL = URL(string: "https://pota.app/")!
    public static let potaMapURL = URL(string: "https://pota.app/#/map")!
    public static let sotaHomeURL = URL(string: "https://www.sota.org.uk/")!
    public static let sotlasMapURL = URL(string: "https://sotl.as/map")!
    public static let sotadataURL = URL(string: "https://www.sotadata.org.uk/")!

    public static let potaParksCSVURL = URL(string: "https://pota.app/all_parks_ext.csv")!
    public static let sotaSummitsCSVURL = URL(string: "https://www.sotadata.org.uk/summitslist.csv")!
}

public struct AwardReferenceItem: Identifiable, Codable, Equatable, Hashable, Sendable {
    public var id: String
    public var program: AwardProgram
    public var reference: String
    public var name: String
    public var region: String
    public var latitude: Double
    public var longitude: Double
    public var gridSquare: String
    public var altitudeMeters: Int?
    public var points: Int?
    public var bonusPoints: Int?
    public var isActive: Bool

    public init(
        program: AwardProgram,
        reference: String,
        name: String,
        region: String = "",
        latitude: Double,
        longitude: Double,
        gridSquare: String = "",
        altitudeMeters: Int? = nil,
        points: Int? = nil,
        bonusPoints: Int? = nil,
        isActive: Bool = true
    ) {
        let normalizedRef = reference.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.id = "\(program.rawValue):\(normalizedRef)"
        self.program = program
        self.reference = normalizedRef
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.region = region.trimmingCharacters(in: .whitespacesAndNewlines)
        self.latitude = latitude
        self.longitude = longitude
        let trimmedGL = gridSquare.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.gridSquare = trimmedGL.isEmpty
            ? RadioHelpers.gridSquare(latitude: latitude, longitude: longitude).uppercased()
            : trimmedGL
        self.altitudeMeters = altitudeMeters
        self.points = points
        self.bonusPoints = bonusPoints
        self.isActive = isActive
    }

    public var primaryWebURL: URL? {
        guard !reference.isEmpty else { return nil }
        switch program {
        case .pota:
            return URL(string: "https://pota.app/#/park/\(reference)")
        case .sota:
            return URL(string: "https://sotl.as/summits/\(reference)")
        }
    }

    public var secondaryWebURL: URL? {
        guard !reference.isEmpty else { return nil }
        switch program {
        case .pota:
            return nil
        case .sota:
            return URL(string: "https://www.sotadata.org.uk/en/summit/\(reference)")
        }
    }
}

public struct NearbyAwardResult: Identifiable, Equatable, Sendable {
    public var id: String { item.id }
    public var item: AwardReferenceItem
    public var distanceKm: Double
    public var azimuthDeg: Double
    public var compassLabel: String

    public init(item: AwardReferenceItem, distanceKm: Double, azimuthDeg: Double, compassLabel: String) {
        self.item = item
        self.distanceKm = distanceKm
        self.azimuthDeg = azimuthDeg
        self.compassLabel = compassLabel
    }
}

public enum AwardReferenceCatalog {
    /// RFC 4180 CSV line parser supporting quoted fields, escaped `""` quotes, embedded commas, and trailing `\r`.
    public static func parseCSVLine(_ line: Substring) -> [String] {
        var fields: [String] = []
        fields.reserveCapacity(12)

        var current = ""
        current.reserveCapacity(32)
        var inQuotes = false
        var index = line.startIndex
        let endIndex = line.endIndex

        while index < endIndex {
            let ch = line[index]
            if ch == "\r" && !inQuotes {
                index = line.index(after: index)
                continue
            }
            if inQuotes {
                if ch == "\"" {
                    let next = line.index(after: index)
                    if next < endIndex && line[next] == "\"" {
                        current.append("\"")
                        index = line.index(after: next)
                    } else {
                        inQuotes = false
                        index = next
                    }
                } else {
                    current.append(ch)
                    index = line.index(after: index)
                }
            } else {
                if ch == "," {
                    fields.append(current)
                    current.removeAll(keepingCapacity: true)
                    index = line.index(after: index)
                } else if ch == "\"" && current.isEmpty {
                    inQuotes = true
                    index = line.index(after: index)
                } else {
                    current.append(ch)
                    index = line.index(after: index)
                }
            }
        }
        fields.append(current)
        return fields
    }

    /// Parses POTA's `all_parks_ext.csv`.
    /// Expected header: `"reference","name","active","entityId","locationDesc","latitude","longitude","grid"`
    public static func parsePOTACSV(_ csv: String, activeOnly: Bool = true) -> [AwardReferenceItem] {
        let lines = csv.split(omittingEmptySubsequences: true, whereSeparator: \.isNewline)
        guard !lines.isEmpty else { return [] }

        var headerMap: [String: Int]?
        var startLineIndex = 0
        for (idx, rawLine) in lines.enumerated() {
            let cols = parseCSVLine(rawLine)
            let lowered = cols.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            if lowered.contains("reference"), lowered.contains("latitude"), lowered.contains("longitude") {
                var map: [String: Int] = [:]
                for (colIdx, name) in lowered.enumerated() {
                    map[name] = colIdx
                }
                headerMap = map
                startLineIndex = idx + 1
                break
            }
        }

        guard let map = headerMap,
              let refIdx = map["reference"],
              let nameIdx = map["name"],
              let latIdx = map["latitude"],
              let lonIdx = map["longitude"] else {
            return []
        }

        let activeIdx = map["active"]
        let regionIdx = map["locationdesc"]
        let gridIdx = map["grid"]

        var results: [AwardReferenceItem] = []
        results.reserveCapacity(min(lines.count, 50_000))

        for line in lines[startLineIndex...] {
            let cols = parseCSVLine(line)
            guard cols.count > max(refIdx, nameIdx, latIdx, lonIdx) else { continue }

            let ref = cols[refIdx].trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard !ref.isEmpty else { continue }

            let isActive: Bool
            if let aIdx = activeIdx, aIdx < cols.count {
                let rawActive = cols[aIdx].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                isActive = (rawActive == "1" || rawActive == "true")
            } else {
                isActive = true
            }
            if activeOnly && !isActive { continue }

            guard let lat = Double(cols[latIdx].trimmingCharacters(in: .whitespacesAndNewlines)),
                  let lon = Double(cols[lonIdx].trimmingCharacters(in: .whitespacesAndNewlines)),
                  lat.isFinite, lon.isFinite,
                  lat >= -90, lat <= 90,
                  lon >= -180, lon <= 180,
                  !(abs(lat) < 0.0001 && abs(lon) < 0.0001) else {
                continue
            }

            let name = cols[nameIdx].trimmingCharacters(in: .whitespacesAndNewlines)
            let region = regionIdx.flatMap { $0 < cols.count ? cols[$0] : nil } ?? ""
            let grid = gridIdx.flatMap { $0 < cols.count ? cols[$0] : nil } ?? ""

            results.append(AwardReferenceItem(
                program: .pota,
                reference: ref,
                name: name,
                region: region,
                latitude: lat,
                longitude: lon,
                gridSquare: grid,
                isActive: isActive
            ))
        }

        return results
    }

    /// Parses SOTA's `summitslist.csv`.
    /// Note: line 1 is typically a banner (`SOTA Summits List (Date=...)`), and `Longitude` precedes `Latitude`.
    public static func parseSOTACSV(
        _ csv: String,
        activeOnly: Bool = true,
        referenceDate: Date = Date()
    ) -> [AwardReferenceItem] {
        let lines = csv.split(omittingEmptySubsequences: true, whereSeparator: \.isNewline)
        guard !lines.isEmpty else { return [] }

        var headerMap: [String: Int]?
        var startLineIndex = 0
        for (idx, rawLine) in lines.enumerated() {
            let cols = parseCSVLine(rawLine)
            let lowered = cols.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            if lowered.contains("summitcode"), lowered.contains("latitude"), lowered.contains("longitude") {
                var map: [String: Int] = [:]
                for (colIdx, name) in lowered.enumerated() {
                    map[name] = colIdx
                }
                headerMap = map
                startLineIndex = idx + 1
                break
            }
        }

        guard let map = headerMap,
              let refIdx = map["summitcode"],
              let nameIdx = map["summitname"],
              let latIdx = map["latitude"],
              let lonIdx = map["longitude"] else {
            return []
        }

        let assocIdx = map["associationname"]
        let regionIdx = map["regionname"]
        let altMIdx = map["altm"]
        let pointsIdx = map["points"]
        let bonusIdx = map["bonuspoints"]
        let validToIdx = map["validto"]

        let todayInt = utcYYYYMMDD(for: referenceDate)

        var results: [AwardReferenceItem] = []
        results.reserveCapacity(min(lines.count, 180_000))

        for line in lines[startLineIndex...] {
            let cols = parseCSVLine(line)
            guard cols.count > max(refIdx, nameIdx, latIdx, lonIdx) else { continue }

            let ref = cols[refIdx].trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard !ref.isEmpty else { continue }

            let isActive: Bool
            if let vIdx = validToIdx, vIdx < cols.count {
                let rawValidTo = cols[vIdx].trimmingCharacters(in: .whitespacesAndNewlines)
                if let validToInt = parseDDMMYYYY(rawValidTo) {
                    isActive = validToInt >= todayInt
                } else {
                    isActive = true
                }
            } else {
                isActive = true
            }
            if activeOnly && !isActive { continue }

            guard let lat = Double(cols[latIdx].trimmingCharacters(in: .whitespacesAndNewlines)),
                  let lon = Double(cols[lonIdx].trimmingCharacters(in: .whitespacesAndNewlines)),
                  lat.isFinite, lon.isFinite,
                  lat >= -90, lat <= 90,
                  lon >= -180, lon <= 180,
                  !(abs(lat) < 0.0001 && abs(lon) < 0.0001) else {
                continue
            }

            let name = cols[nameIdx].trimmingCharacters(in: .whitespacesAndNewlines)
            let assoc = assocIdx.flatMap { $0 < cols.count ? cols[$0].trimmingCharacters(in: .whitespacesAndNewlines) : nil } ?? ""
            let reg = regionIdx.flatMap { $0 < cols.count ? cols[$0].trimmingCharacters(in: .whitespacesAndNewlines) : nil } ?? ""
            let combinedRegion: String
            if assoc.isEmpty {
                combinedRegion = reg
            } else if reg.isEmpty || reg.caseInsensitiveCompare(assoc) == .orderedSame {
                combinedRegion = assoc
            } else {
                combinedRegion = "\(assoc) / \(reg)"
            }

            let altM = altMIdx.flatMap { idx -> Int? in
                guard idx < cols.count else { return nil }
                let s = cols[idx].trimmingCharacters(in: .whitespacesAndNewlines)
                if let i = Int(s) { return i }
                if let d = Double(s) { return Int(d.rounded()) }
                return nil
            }
            let points = pointsIdx.flatMap { idx -> Int? in
                guard idx < cols.count else { return nil }
                return Int(cols[idx].trimmingCharacters(in: .whitespacesAndNewlines))
            }
            let bonus = bonusIdx.flatMap { idx -> Int? in
                guard idx < cols.count else { return nil }
                return Int(cols[idx].trimmingCharacters(in: .whitespacesAndNewlines))
            }

            results.append(AwardReferenceItem(
                program: .sota,
                reference: ref,
                name: name,
                region: combinedRegion,
                latitude: lat,
                longitude: lon,
                altitudeMeters: altM,
                points: points,
                bonusPoints: bonus,
                isActive: isActive
            ))
        }

        return results
    }

    public static func findNearby(
        items: [AwardReferenceItem],
        latitude: Double,
        longitude: Double,
        radiusKm: Double? = 50,
        programFilter: AwardProgram? = nil,
        searchQuery: String = "",
        limit: Int = 150
    ) -> [NearbyAwardResult] {
        guard limit > 0 else { return [] }

        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let hasQuery = !trimmedQuery.isEmpty
        let useRadius = (radiusKm ?? 0) > 0
        let maxKm = radiusKm ?? .greatestFiniteMagnitude

        // Bounding-box pre-filter for fast scans across large global CSVs
        let latDelta: Double
        let lonDelta: Double
        let checkLongitudeBox: Bool
        if useRadius {
            latDelta = maxKm / 110.574 + 0.05
            let cosLat = cos(latitude * .pi / 180.0)
            if abs(cosLat) > 0.02 {
                let candidateLonDelta = maxKm / (111.320 * abs(cosLat)) + 0.05
                if candidateLonDelta < 179.0 {
                    lonDelta = candidateLonDelta
                    checkLongitudeBox = true
                } else {
                    lonDelta = 180.0
                    checkLongitudeBox = false
                }
            } else {
                lonDelta = 180.0
                checkLongitudeBox = false
            }
        } else {
            latDelta = 180.0
            lonDelta = 180.0
            checkLongitudeBox = false
        }

        var matches: [NearbyAwardResult] = []
        matches.reserveCapacity(min(limit * 2, 512))

        for item in items {
            if let filter = programFilter, item.program != filter {
                continue
            }

            if useRadius {
                if abs(item.latitude - latitude) > latDelta {
                    continue
                }
                if checkLongitudeBox {
                    var dLon = abs(item.longitude - longitude)
                    if dLon > 180.0 {
                        dLon = 360.0 - dLon
                    }
                    if dLon > lonDelta {
                        continue
                    }
                }
            }

            if hasQuery {
                let hitRef = item.reference.lowercased().contains(trimmedQuery)
                let hitName = item.name.lowercased().contains(trimmedQuery)
                let hitRegion = item.region.lowercased().contains(trimmedQuery)
                if !hitRef && !hitName && !hitRegion {
                    continue
                }
            }

            let path = RadioHelpers.geoPath(
                fromLat: latitude,
                fromLon: longitude,
                toLat: item.latitude,
                toLon: item.longitude
            )
            if useRadius && path.distanceKm > maxKm {
                continue
            }

            matches.append(NearbyAwardResult(
                item: item,
                distanceKm: path.distanceKm,
                azimuthDeg: path.shortPathAzimuthDeg,
                compassLabel: path.compassLabel
            ))
        }

        matches.sort {
            if abs($0.distanceKm - $1.distanceKm) > 0.0001 {
                return $0.distanceKm < $1.distanceKm
            }
            return $0.item.reference < $1.item.reference
        }

        if matches.count > limit {
            return Array(matches.prefix(limit))
        }
        return matches
    }

    private static func utcYYYYMMDD(for date: Date) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return (c.year ?? 0) * 10_000 + (c.month ?? 0) * 100 + (c.day ?? 0)
    }

    /// Parses `DD/MM/YYYY` into `YYYYMMDD` integer without `DateFormatter`.
    private static func parseDDMMYYYY(_ string: String) -> Int? {
        let parts = string.split(separator: "/")
        guard parts.count == 3,
              let day = Int(parts[0]),
              let month = Int(parts[1]),
              let year = Int(parts[2]),
              (1...31).contains(day),
              (1...12).contains(month),
              year >= 1900 else {
            return nil
        }
        return year * 10_000 + month * 100 + day
    }
}
