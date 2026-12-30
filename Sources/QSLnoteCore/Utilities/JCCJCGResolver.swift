import Foundation

public enum JCCJCGEntryKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case jcc = "JCC"
    case jcg = "JCG"

    public var id: String { rawValue }
}

public struct JCCJCGOverride: Identifiable, Codable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var prefecture: String
    public var areaName: String
    public var kind: JCCJCGEntryKind
    public var code: String
    public var isDisabled: Bool
    public var note: String

    public init(
        id: UUID = UUID(),
        prefecture: String = "",
        areaName: String,
        kind: JCCJCGEntryKind = .jcc,
        code: String,
        isDisabled: Bool = false,
        note: String = ""
    ) {
        self.id = id
        self.prefecture = prefecture
        self.areaName = areaName
        self.kind = kind
        self.code = code
        self.isDisabled = isDisabled
        self.note = note
    }

    public var formattedCode: String {
        let cleaned = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !cleaned.isEmpty else { return "" }
        if cleaned.hasPrefix("JCC ") || cleaned.hasPrefix("JCG ") {
            return cleaned
        }
        return "\(kind.rawValue) \(cleaned)"
    }
}

public struct JCCJCGMasterEntry: Identifiable, Hashable, Sendable {
    public let id: String
    public let category: String
    public let prefecture: String
    public let areaName: String
    public let kind: JCCJCGEntryKind
    public let code: String

    public var formattedCode: String {
        "\(kind.rawValue) \(code)"
    }
}

public struct JCCJCGLookupResult: Identifiable, Hashable, Sendable {
    public let id: String
    public let kind: JCCJCGEntryKind
    public let code: String
    public let prefecture: String
    public let areaName: String
    public let fullDisplayName: String
    public let category: String
    public let subAreas: [String]
    public let isOverride: Bool
    public let isDisabled: Bool

    public var formattedCode: String {
        "\(kind.rawValue) \(code)"
    }
}

public enum JCCJCGResolver {
    private static let cityCodeToShortPref: [String: String] = {
        var map: [String: String] = [:]
        for (key, code) in JCCJCGData.jccByPrefAndCity where code.count == 4 {
            let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
            if parts.count == 2 {
                map[code] = parts[0]
            }
        }
        return map
    }()

    private static let gunCodeToTowns: [String: [String]] = {
        var map: [String: [String]] = [:]
        for (key, code) in JCCJCGData.jcgByPrefAndTown {
            let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
            if parts.count == 2 {
                map[code, default: []].append(parts[1])
            }
        }
        for (k, v) in map {
            map[k] = v.sorted()
        }
        return map
    }()

    private static let cityCodeToWards: [String: [String]] = {
        var map: [String: [String]] = [:]
        for (key, code) in JCCJCGData.kuByCityAndWard where code.count == 6 {
            let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
            if parts.count == 2 {
                let prefix = String(code.prefix(4))
                map[prefix, default: []].append("\(parts[1])区")
            }
        }
        for (k, v) in map {
            map[k] = v.sorted()
        }
        return map
    }()

    public static func fullPrefectureName(_ shortPref: String) -> String {
        let trimmed = shortPref.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if trimmed == "北海道" || trimmed.hasSuffix("都") || trimmed.hasSuffix("府") || trimmed.hasSuffix("県") {
            return trimmed
        }
        switch trimmed {
        case "東京": return "東京都"
        case "大阪": return "大阪府"
        case "京都": return "京都府"
        default: return "\(trimmed)県"
        }
    }

    /// Reverse-looks up a JCC/JCG code (e.g. "100113", "JCC 110109", "10002", "JCG 01006").
    public static func lookupByCode(_ rawCode: String, overrides: [JCCJCGOverride] = []) -> JCCJCGLookupResult? {
        guard let parsed = parseCodeQuery(rawCode) else { return nil }
        let code = parsed.code

        // 1. Check user overrides first
        if let ov = overrides.first(where: { ov in
            let ovCode = parseCodeQuery(ov.code)?.code ?? ov.code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard ovCode == code else { return false }
            if let reqKind = parsed.kind, ov.kind != reqKind { return false }
            return true
        }) {
            if ov.isDisabled { return nil }
            let fullPref = fullPrefectureName(ov.prefecture)
            let fullDisplay = ov.areaName.hasPrefix(fullPref) || fullPref.isEmpty ? ov.areaName : "\(fullPref)\(ov.areaName)"
            return JCCJCGLookupResult(
                id: "ov-\(ov.id.uuidString)",
                kind: ov.kind,
                code: code,
                prefecture: fullPref,
                areaName: ov.areaName,
                fullDisplayName: fullDisplay,
                category: "カスタム",
                subAreas: [],
                isOverride: true,
                isDisabled: false
            )
        }

        // 2. Built-in JCC (4-digit city or 6-digit Tokyo ward)
        if parsed.kind == nil || parsed.kind == .jcc {
            if code.count == 4 || code.count == 6 {
                if let (key, _) = JCCJCGData.jccByPrefAndCity.first(where: { $0.value == code }) {
                    let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
                    if parts.count == 2 {
                        let fullPref = fullPrefectureName(parts[0])
                        let suffix = code.count == 6 ? "区" : "市"
                        let areaName = "\(parts[1])\(suffix)"
                        return JCCJCGLookupResult(
                            id: "jcc-\(code)",
                            kind: .jcc,
                            code: code,
                            prefecture: fullPref,
                            areaName: areaName,
                            fullDisplayName: "\(fullPref)\(areaName)",
                            category: code.count == 6 ? "特別区" : "市",
                            subAreas: code.count == 4 ? (cityCodeToWards[code] ?? []) : [],
                            isOverride: false,
                            isDisabled: false
                        )
                    }
                }
            }
            // Built-in designated city ward (6-digit)
            if code.count == 6, let (key, _) = JCCJCGData.kuByCityAndWard.first(where: { $0.value == code }) {
                let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
                if parts.count == 2 {
                    let cityPrefix = String(code.prefix(4))
                    let shortPref = cityCodeToShortPref[cityPrefix] ?? ""
                    let fullPref = fullPrefectureName(shortPref)
                    let areaName = "\(parts[0])市\(parts[1])区"
                    return JCCJCGLookupResult(
                        id: "ku-\(code)",
                        kind: .jcc,
                        code: code,
                        prefecture: fullPref,
                        areaName: areaName,
                        fullDisplayName: "\(fullPref)\(areaName)",
                        category: "政令区",
                        subAreas: [],
                        isOverride: false,
                        isDisabled: false
                    )
                }
            }
        }

        // 3. Built-in JCG (5-digit county/gun)
        if parsed.kind == nil || parsed.kind == .jcg {
            if code.count == 5 {
                if let (key, _) = JCCJCGData.jcgByPrefAndGun.first(where: { $0.value == code }) {
                    let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
                    if parts.count == 2 {
                        let fullPref = fullPrefectureName(parts[0])
                        let areaName = "\(parts[1])郡"
                        return JCCJCGLookupResult(
                            id: "gun-\(code)",
                            kind: .jcg,
                            code: code,
                            prefecture: fullPref,
                            areaName: areaName,
                            fullDisplayName: "\(fullPref)\(areaName)",
                            category: "郡",
                            subAreas: gunCodeToTowns[code] ?? [],
                            isOverride: false,
                            isDisabled: false
                        )
                    }
                }
                // Split-subprefecture Hokkaido guns (only present in jcgByPrefAndTown)
                if let towns = gunCodeToTowns[code], !towns.isEmpty {
                    let firstMatch = JCCJCGData.jcgByPrefAndTown.first(where: { $0.value == code })?.key ?? ""
                    let shortPref = firstMatch.split(separator: "|", maxSplits: 1).first.map(String.init) ?? ""
                    let fullPref = fullPrefectureName(shortPref)
                    let areaName = towns.joined(separator: "・")
                    return JCCJCGLookupResult(
                        id: "town-gun-\(code)",
                        kind: .jcg,
                        code: code,
                        prefecture: fullPref,
                        areaName: areaName,
                        fullDisplayName: "\(fullPref)\(towns.first ?? areaName)",
                        category: "郡 (分割)",
                        subAreas: towns,
                        isOverride: false,
                        isDisabled: false
                    )
                }
            }
        }

        return nil
    }

    /// Searches both JCC/JCG codes and municipality/prefecture/town names.
    public static func search(_ rawQuery: String, overrides: [JCCJCGOverride] = [], limit: Int = 100) -> [JCCJCGLookupResult] {
        let q = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let qLower = q.lowercased()
        var results: [JCCJCGLookupResult] = []
        var seenIDs: Set<String> = []

        func append(_ item: JCCJCGLookupResult) {
            if seenIDs.insert(item.id).inserted {
                results.append(item)
            }
        }

        // Exact code lookup first
        if !q.isEmpty, let exact = lookupByCode(q, overrides: overrides) {
            append(exact)
        }

        // User overrides
        for ov in overrides {
            let fullPref = fullPrefectureName(ov.prefecture)
            let fullDisplay = ov.areaName.hasPrefix(fullPref) || fullPref.isEmpty ? ov.areaName : "\(fullPref)\(ov.areaName)"
            let match = q.isEmpty
                || fullPref.lowercased().contains(qLower)
                || ov.areaName.lowercased().contains(qLower)
                || ov.code.lowercased().contains(qLower)
                || ov.note.lowercased().contains(qLower)
                || ov.kind.rawValue.lowercased().contains(qLower)
            if match {
                append(JCCJCGLookupResult(
                    id: "ov-\(ov.id.uuidString)",
                    kind: ov.kind,
                    code: ov.code,
                    prefecture: fullPref,
                    areaName: ov.areaName,
                    fullDisplayName: fullDisplay,
                    category: ov.isDisabled ? "無効化" : "カスタム",
                    subAreas: [],
                    isOverride: true,
                    isDisabled: ov.isDisabled
                ))
            }
        }

        // Built-in entries (including full prefecture + ward/town search)
        let codeToken = parseCodeQuery(q)?.code.lowercased()
        let entries = builtInEntries()
        for entry in entries {
            if results.count >= limit { break }
            let fullPref = fullPrefectureName(entry.prefecture.isEmpty && entry.code.count == 6 ? (cityCodeToShortPref[String(entry.code.prefix(4))] ?? "") : entry.prefecture)
            let fullDisplay = entry.areaName.hasPrefix(fullPref) || fullPref.isEmpty ? entry.areaName : "\(fullPref)\(entry.areaName)"
            let subAreas: [String]
            if entry.kind == .jcc && entry.code.count == 4 {
                subAreas = cityCodeToWards[entry.code] ?? []
            } else if entry.kind == .jcg && entry.code.count == 5 {
                subAreas = gunCodeToTowns[entry.code] ?? []
            } else {
                subAreas = []
            }

            let matches: Bool
            if q.isEmpty {
                matches = true
            } else {
                matches = entry.code.lowercased().contains(qLower)
                    || (codeToken.map { entry.code.lowercased().contains($0) } ?? false)
                    || fullPref.lowercased().contains(qLower)
                    || entry.areaName.lowercased().contains(qLower)
                    || fullDisplay.lowercased().contains(qLower)
                    || subAreas.contains(where: { $0.lowercased().contains(qLower) })
            }
            if matches {
                append(JCCJCGLookupResult(
                    id: "\(entry.kind.rawValue.lowercased())-\(entry.code)-\(entry.areaName)",
                    kind: entry.kind,
                    code: entry.code,
                    prefecture: fullPref,
                    areaName: entry.areaName,
                    fullDisplayName: fullDisplay,
                    category: entry.category,
                    subAreas: subAreas,
                    isOverride: false,
                    isDisabled: false
                ))
            }
        }

        return Array(results.prefix(limit))
    }

    private static func parseCodeQuery(_ raw: String) -> (kind: JCCJCGEntryKind?, code: String)? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !trimmed.isEmpty else { return nil }
        let compact = trimmed.replacingOccurrences(of: " ", with: "")

        if compact.hasPrefix("JCC") {
            let rest = String(compact.dropFirst(3))
            if rest.range(of: #"^\d{4,6}$"#, options: .regularExpression) != nil {
                return (.jcc, rest)
            }
        }
        if compact.hasPrefix("JCG") {
            let rest = String(compact.dropFirst(3))
            if rest.range(of: #"^\d{5}[A-Z]?$"#, options: .regularExpression) != nil {
                return (.jcg, rest)
            }
        }
        if compact.range(of: #"^C\d{4,6}$"#, options: .regularExpression) != nil {
            return (.jcc, String(compact.dropFirst()))
        }
        if compact.range(of: #"^G\d{5}[A-Z]?$"#, options: .regularExpression) != nil {
            return (.jcg, String(compact.dropFirst()))
        }
        if compact.range(of: #"^\d{4}$"#, options: .regularExpression) != nil ||
           compact.range(of: #"^\d{6}$"#, options: .regularExpression) != nil {
            return (.jcc, compact)
        }
        if compact.range(of: #"^\d{5}[A-Z]?$"#, options: .regularExpression) != nil {
            return (.jcg, compact)
        }
        return nil
    }

    public static var builtInCounts: (cities: Int, wards: Int, guns: Int, towns: Int) {
        (
            JCCJCGData.jccByPrefAndCity.count,
            JCCJCGData.kuByCityAndWard.count,
            JCCJCGData.jcgByPrefAndGun.count,
            JCCJCGData.jcgByPrefAndTown.count
        )
    }

    /// Returns all built-in JARL entries sorted by code for browsing/overriding in the UI.
    public static func builtInEntries() -> [JCCJCGMasterEntry] {
        var entries: [JCCJCGMasterEntry] = []
        entries.reserveCapacity(
            JCCJCGData.jccByPrefAndCity.count +
            JCCJCGData.kuByCityAndWard.count +
            JCCJCGData.jcgByPrefAndGun.count +
            JCCJCGData.jcgByPrefAndTown.count
        )

        for (key, code) in JCCJCGData.jccByPrefAndCity {
            let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            let suffix = code.count == 6 ? "区" : "市"
            entries.append(JCCJCGMasterEntry(
                id: "jcc|\(key)|\(code)",
                category: code.count == 6 ? "特別区" : "市",
                prefecture: parts[0],
                areaName: "\(parts[1])\(suffix)",
                kind: .jcc,
                code: code
            ))
        }

        for (key, code) in JCCJCGData.kuByCityAndWard {
            let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            entries.append(JCCJCGMasterEntry(
                id: "ku|\(key)|\(code)",
                category: "政令区",
                prefecture: "",
                areaName: "\(parts[0])市\(parts[1])区",
                kind: .jcc,
                code: code
            ))
        }

        for (key, code) in JCCJCGData.jcgByPrefAndGun {
            let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            entries.append(JCCJCGMasterEntry(
                id: "gun|\(key)|\(code)",
                category: "郡",
                prefecture: parts[0],
                areaName: "\(parts[1])郡",
                kind: .jcg,
                code: code
            ))
        }

        for (key, code) in JCCJCGData.jcgByPrefAndTown {
            let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            entries.append(JCCJCGMasterEntry(
                id: "town|\(key)|\(code)",
                category: "町村",
                prefecture: parts[0],
                areaName: parts[1],
                kind: .jcg,
                code: code
            ))
        }

        return entries.sorted { a, b in
            if a.code != b.code { return a.code < b.code }
            if a.prefecture != b.prefecture { return a.prefecture < b.prefecture }
            return a.areaName < b.areaName
        }
    }

    /// Normalizes a Japanese prefecture name by removing trailing 都/府/県 (preserving 北海道).
    public static func normalizePrefecture(_ raw: String?) -> String {
        guard let raw else { return "" }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if trimmed == "北海道" {
            return trimmed
        }
        if let last = trimmed.last, (last == "都" || last == "府" || last == "県"), trimmed.count > 1 {
            return String(trimmed.dropLast())
        }
        return trimmed
    }

    /// Resolves a JARL JCC/JCG code (e.g. "JCC 100113", "JCC 1007", "JCG 10002") from geocoder placemark fields.
    /// User-supplied `overrides` take precedence over the built-in JARL snapshot; a matching override with
    /// `isDisabled == true` suppresses resolution and returns `nil`.
    public static func resolve(
        prefecture: String?,
        locality: String?,
        subAdministrativeArea: String?,
        subLocality: String? = nil,
        overrides: [JCCJCGOverride] = []
    ) -> String? {
        let pref = normalizePrefecture(prefecture)
        let loc = (locality ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let subAdmin = (subAdministrativeArea ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let subLoc = (subLocality ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        // 0. Check user-defined overrides first (most specific / longest areaName wins)
        if !overrides.isEmpty {
            let candidates = buildOverrideCandidates(loc: loc, subAdmin: subAdmin, subLoc: subLoc)
            let matched = overrides
                .filter { override in
                    let ovPref = normalizePrefecture(override.prefecture)
                    let ovArea = override.areaName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !ovArea.isEmpty else { return false }
                    guard ovPref.isEmpty || ovPref == pref else { return false }
                    let strippedOvArea = stripAreaSuffix(ovArea)
                    return candidates.contains(ovArea) || (!strippedOvArea.isEmpty && candidates.contains(strippedOvArea))
                }
                .sorted { lhs, rhs in
                    lhs.areaName.count > rhs.areaName.count
                }
            if let winner = matched.first {
                if winner.isDisabled { return nil }
                let formatted = winner.formattedCode
                return formatted.isEmpty ? nil : formatted
            }
        }

        // 1. Designated city ward (政令指定都市の区)
        // Case A: locality = "横浜市", subLocality = "港北区" (or "港北区日吉")
        if loc.hasSuffix("市"), let wardName = extractLeadingWard(from: subLoc) {
            let cityKey = stripSuffix(loc, suffix: "市")
            if let code = JCCJCGData.kuByCityAndWard["\(cityKey)|\(wardName)"] {
                return "JCC \(code)"
            }
        }
        // Case B: locality = "横浜市港北区"
        if let (cityKey, wardName) = splitCityAndWard(loc) {
            if let code = JCCJCGData.kuByCityAndWard["\(cityKey)|\(wardName)"] {
                return "JCC \(code)"
            }
        }

        // 2. Tokyo 23 special wards & regular cities
        if !pref.isEmpty, !loc.isEmpty {
            if loc.hasSuffix("区") {
                let wardKey = stripSuffix(loc, suffix: "区")
                if let code = JCCJCGData.jccByPrefAndCity["\(pref)|\(wardKey)"] {
                    return "JCC \(code)"
                }
            }
            if loc.hasSuffix("市") {
                let cityKey = stripSuffix(loc, suffix: "市")
                if let code = JCCJCGData.jccByPrefAndCity["\(pref)|\(cityKey)"] {
                    return "JCC \(code)"
                }
            }
            // Exact fallback (in case caller omitted 市/区)
            if let code = JCCJCGData.jccByPrefAndCity["\(pref)|\(loc)"] {
                return "JCC \(code)"
            }
        }

        // 3. Town/village lookup first (disambiguates split-subprefecture Hokkaido guns like 虻田郡)
        if !pref.isEmpty {
            for candidate in [loc, subLoc] where !candidate.isEmpty {
                if let code = JCCJCGData.jcgByPrefAndTown["\(pref)|\(candidate)"] {
                    return "JCG \(code)"
                }
            }
            if !loc.isEmpty {
                for suffix in ["町", "村"] {
                    if let code = JCCJCGData.jcgByPrefAndTown["\(pref)|\(loc)\(suffix)"] {
                        return "JCG \(code)"
                    }
                }
            }
        }

        // 4. County/gun lookup
        if !pref.isEmpty, !subAdmin.isEmpty, subAdmin.hasSuffix("郡") {
            let gunKey = stripSuffix(subAdmin, suffix: "郡")
            if let code = JCCJCGData.jcgByPrefAndGun["\(pref)|\(gunKey)"] {
                return "JCG \(code)"
            }
        }

        return nil
    }

    /// Formats a clean Japanese QTH string from geocoder placemark fields
    /// (e.g. "東京都渋谷区", "神奈川県横浜市港北区", "東京都西多摩郡奥多摩町").
    public static func formatQTH(
        prefecture: String?,
        locality: String?,
        subAdministrativeArea: String?,
        subLocality: String? = nil
    ) -> String {
        let pref = (prefecture ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let loc = (locality ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let subAdmin = (subAdministrativeArea ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let subLoc = (subLocality ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        var parts: [String] = []
        if !pref.isEmpty {
            parts.append(pref)
        }
        if subAdmin.hasSuffix("郡"), !loc.contains(subAdmin) {
            parts.append(subAdmin)
        }
        if !loc.isEmpty {
            parts.append(loc)
            if loc.hasSuffix("市"), let ward = extractLeadingWard(from: subLoc) {
                parts.append("\(ward)区")
            }
        }
        return parts.joined()
    }

    private static func buildOverrideCandidates(loc: String, subAdmin: String, subLoc: String) -> Set<String> {
        var set: Set<String> = []
        func add(_ s: String) {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { return }
            set.insert(t)
            let stripped = stripAreaSuffix(t)
            if !stripped.isEmpty { set.insert(stripped) }
        }

        add(loc)
        add(subAdmin)
        add(subLoc)

        if loc.hasSuffix("市"), let ward = extractLeadingWard(from: subLoc) {
            let cityKey = stripSuffix(loc, suffix: "市")
            add("\(cityKey)市\(ward)区")
            add("\(cityKey)\(ward)")
            add("\(ward)区")
        }
        if let (cityKey, ward) = splitCityAndWard(loc) {
            add("\(cityKey)市\(ward)区")
            add("\(cityKey)\(ward)")
            add("\(ward)区")
        }
        return set
    }

    private static func stripAreaSuffix(_ text: String) -> String {
        for suffix in ["市", "区", "郡", "町", "村"] {
            if text.hasSuffix(suffix), text.count > suffix.count {
                return String(text.dropLast(suffix.count))
            }
        }
        return text
    }

    private static func stripSuffix(_ text: String, suffix: String) -> String {
        guard text.hasSuffix(suffix), text.count > suffix.count else { return text }
        return String(text.dropLast(suffix.count))
    }

    private static func extractLeadingWard(from text: String) -> String? {
        guard let idx = text.firstIndex(of: "区") else { return nil }
        let ward = String(text[..<idx]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !ward.isEmpty, !ward.contains("市") else { return nil }
        return ward
    }

    private static func splitCityAndWard(_ text: String) -> (city: String, ward: String)? {
        guard let cityIdx = text.firstIndex(of: "市"),
              text.hasSuffix("区") else { return nil }
        let city = String(text[..<cityIdx]).trimmingCharacters(in: .whitespacesAndNewlines)
        let afterCity = text.index(after: cityIdx)
        let wardWithSuffix = String(text[afterCity...]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !city.isEmpty, wardWithSuffix.hasSuffix("区"), wardWithSuffix.count > 1 else { return nil }
        let ward = String(wardWithSuffix.dropLast())
        return (city, ward)
    }
}
