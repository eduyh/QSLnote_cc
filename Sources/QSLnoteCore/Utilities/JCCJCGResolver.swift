import Foundation

public struct JARLPrefecture: Identifiable, Equatable, Hashable, Sendable {
    public let code: String
    public let shortName: String
    public let fullName: String

    public var id: String { code }

    public init(code: String, shortName: String, fullName: String) {
        self.code = code
        self.shortName = shortName
        self.fullName = fullName
    }
}

public struct JCCJCGDataset: Codable, Equatable, Sendable {
    public var jccByPrefAndCity: [String: String]
    public var kuByCityAndWard: [String: String]
    public var jcgByPrefAndGun: [String: String]
    public var jcgByPrefAndTown: [String: String]
    public var updatedAt: Date?
    public var sourceLabel: String

    public init(
        jccByPrefAndCity: [String: String],
        kuByCityAndWard: [String: String],
        jcgByPrefAndGun: [String: String],
        jcgByPrefAndTown: [String: String],
        updatedAt: Date? = nil,
        sourceLabel: String = "内蔵JARLデータ"
    ) {
        self.jccByPrefAndCity = jccByPrefAndCity
        self.kuByCityAndWard = kuByCityAndWard
        self.jcgByPrefAndGun = jcgByPrefAndGun
        self.jcgByPrefAndTown = jcgByPrefAndTown
        self.updatedAt = updatedAt
        self.sourceLabel = sourceLabel
    }
}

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
    /// All 47 prefectures in official JARL JCC/JCG numbering order (`01`..`47`).
    public static let allPrefectures: [JARLPrefecture] = [
        JARLPrefecture(code: "01", shortName: "北海道", fullName: "北海道"),
        JARLPrefecture(code: "02", shortName: "青森", fullName: "青森県"),
        JARLPrefecture(code: "03", shortName: "岩手", fullName: "岩手県"),
        JARLPrefecture(code: "04", shortName: "秋田", fullName: "秋田県"),
        JARLPrefecture(code: "05", shortName: "山形", fullName: "山形県"),
        JARLPrefecture(code: "06", shortName: "宮城", fullName: "宮城県"),
        JARLPrefecture(code: "07", shortName: "福島", fullName: "福島県"),
        JARLPrefecture(code: "08", shortName: "新潟", fullName: "新潟県"),
        JARLPrefecture(code: "09", shortName: "長野", fullName: "長野県"),
        JARLPrefecture(code: "10", shortName: "東京", fullName: "東京都"),
        JARLPrefecture(code: "11", shortName: "神奈川", fullName: "神奈川県"),
        JARLPrefecture(code: "12", shortName: "千葉", fullName: "千葉県"),
        JARLPrefecture(code: "13", shortName: "埼玉", fullName: "埼玉県"),
        JARLPrefecture(code: "14", shortName: "茨城", fullName: "茨城県"),
        JARLPrefecture(code: "15", shortName: "栃木", fullName: "栃木県"),
        JARLPrefecture(code: "16", shortName: "群馬", fullName: "群馬県"),
        JARLPrefecture(code: "17", shortName: "山梨", fullName: "山梨県"),
        JARLPrefecture(code: "18", shortName: "静岡", fullName: "静岡県"),
        JARLPrefecture(code: "19", shortName: "岐阜", fullName: "岐阜県"),
        JARLPrefecture(code: "20", shortName: "愛知", fullName: "愛知県"),
        JARLPrefecture(code: "21", shortName: "三重", fullName: "三重県"),
        JARLPrefecture(code: "22", shortName: "京都", fullName: "京都府"),
        JARLPrefecture(code: "23", shortName: "滋賀", fullName: "滋賀県"),
        JARLPrefecture(code: "24", shortName: "奈良", fullName: "奈良県"),
        JARLPrefecture(code: "25", shortName: "大阪", fullName: "大阪府"),
        JARLPrefecture(code: "26", shortName: "和歌山", fullName: "和歌山県"),
        JARLPrefecture(code: "27", shortName: "兵庫", fullName: "兵庫県"),
        JARLPrefecture(code: "28", shortName: "富山", fullName: "富山県"),
        JARLPrefecture(code: "29", shortName: "福井", fullName: "福井県"),
        JARLPrefecture(code: "30", shortName: "石川", fullName: "石川県"),
        JARLPrefecture(code: "31", shortName: "岡山", fullName: "岡山県"),
        JARLPrefecture(code: "32", shortName: "島根", fullName: "島根県"),
        JARLPrefecture(code: "33", shortName: "山口", fullName: "山口県"),
        JARLPrefecture(code: "34", shortName: "鳥取", fullName: "鳥取県"),
        JARLPrefecture(code: "35", shortName: "広島", fullName: "広島県"),
        JARLPrefecture(code: "36", shortName: "香川", fullName: "香川県"),
        JARLPrefecture(code: "37", shortName: "徳島", fullName: "徳島県"),
        JARLPrefecture(code: "38", shortName: "愛媛", fullName: "愛媛県"),
        JARLPrefecture(code: "39", shortName: "高知", fullName: "高知県"),
        JARLPrefecture(code: "40", shortName: "福岡", fullName: "福岡県"),
        JARLPrefecture(code: "41", shortName: "佐賀", fullName: "佐賀県"),
        JARLPrefecture(code: "42", shortName: "長崎", fullName: "長崎県"),
        JARLPrefecture(code: "43", shortName: "熊本", fullName: "熊本県"),
        JARLPrefecture(code: "44", shortName: "大分", fullName: "大分県"),
        JARLPrefecture(code: "45", shortName: "宮崎", fullName: "宮崎県"),
        JARLPrefecture(code: "46", shortName: "鹿児島", fullName: "鹿児島県"),
        JARLPrefecture(code: "47", shortName: "沖縄", fullName: "沖縄県")
    ]

    public static let prefectureShortNameByCode: [String: String] = {
        Dictionary(uniqueKeysWithValues: allPrefectures.map { ($0.code, $0.shortName) })
    }()

    public static let builtInDataset: JCCJCGDataset = JCCJCGDataset(
        jccByPrefAndCity: JCCJCGData.jccByPrefAndCity,
        kuByCityAndWard: JCCJCGData.kuByCityAndWard,
        jcgByPrefAndGun: JCCJCGData.jcgByPrefAndGun,
        jcgByPrefAndTown: JCCJCGData.jcgByPrefAndTown,
        updatedAt: nil,
        sourceLabel: "内蔵JARLデータ"
    )

    private struct Snapshot: Sendable {
        let dataset: JCCJCGDataset
        let isDownloaded: Bool
        let cityCodeToShortPref: [String: String]
        let gunCodeToTowns: [String: [String]]
        let cityCodeToWards: [String: [String]]

        init(dataset: JCCJCGDataset, isDownloaded: Bool) {
            self.dataset = dataset
            self.isDownloaded = isDownloaded

            var cityPref: [String: String] = [:]
            for (key, code) in dataset.jccByPrefAndCity where code.count == 4 {
                let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
                if parts.count == 2 {
                    cityPref[code] = parts[0]
                }
            }
            self.cityCodeToShortPref = cityPref

            var gunTowns: [String: [String]] = [:]
            for (key, code) in dataset.jcgByPrefAndTown {
                let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
                if parts.count == 2 {
                    gunTowns[code, default: []].append(parts[1])
                }
            }
            for (k, v) in gunTowns {
                gunTowns[k] = v.sorted()
            }
            self.gunCodeToTowns = gunTowns

            var cityWards: [String: [String]] = [:]
            for (key, code) in dataset.kuByCityAndWard where code.count == 6 {
                let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
                if parts.count == 2 {
                    let prefix = String(code.prefix(4))
                    cityWards[prefix, default: []].append("\(parts[1])区")
                }
            }
            for (k, v) in cityWards {
                cityWards[k] = v.sorted()
            }
            self.cityCodeToWards = cityWards
        }
    }

    private final class DatasetStore: @unchecked Sendable {
        private let lock = NSLock()
        private var current: Snapshot

        init(initial: Snapshot) {
            self.current = initial
        }

        func read() -> Snapshot {
            lock.lock()
            defer { lock.unlock() }
            return current
        }

        func write(_ snapshot: Snapshot) {
            lock.lock()
            current = snapshot
            lock.unlock()
        }
    }

    private static let store = DatasetStore(initial: Snapshot(dataset: builtInDataset, isDownloaded: false))

    public static var activeDataset: JCCJCGDataset {
        store.read().dataset
    }

    public static var isUsingDownloadedDataset: Bool {
        store.read().isDownloaded
    }

    /// Installs a downloaded JARL dataset (layered below user overrides), or pass `nil` to restore the built-in dataset.
    public static func installDownloadedDataset(_ dataset: JCCJCGDataset?) {
        if let dataset {
            store.write(Snapshot(dataset: dataset, isDownloaded: true))
        } else {
            store.write(Snapshot(dataset: builtInDataset, isDownloaded: false))
        }
    }

    /// Parses the 3 official JARL lists (`jcc-list.txt`, `ku-list.txt`, `jcg-list.txt`) into a `JCCJCGDataset`.
    public static func parseJARLLists(
        jccText: String,
        kuText: String,
        jcgText: String,
        updatedAt: Date = Date()
    ) -> JCCJCGDataset {
        var jccMap: [String: String] = [:]
        var kuMap: [String: String] = [:]
        var gunCandidates: [String: [String]] = [:]
        var townMap: [String: String] = [:]

        // 1. jcc-list.txt
        for rawLine in jccText.split(omittingEmptySubsequences: true, whereSeparator: \.isNewline) {
            let trimmed = trimAllWhitespace(String(rawLine))
            guard !trimmed.isEmpty, !trimmed.hasPrefix("*"), !trimmed.hasPrefix("※") else { continue }
            let tokens = splitOnAllWhitespace(trimmed)
            guard tokens.count >= 3 else { continue }
            let codeToken = tokens[0]
            guard !codeToken.contains("*"), !codeToken.contains("※"),
                  codeToken.count == 4 || codeToken.count == 6,
                  codeToken.allSatisfy({ $0.isASCII && $0.isNumber }) else {
                continue
            }
            // Skip abolished entries carrying a quoted date or trailing marker
            let restJoined = tokens[1...].joined(separator: " ")
            if restJoined.contains("※") || restJoined.contains("以前") || restJoined.contains("\"") {
                continue
            }
            guard let pref = prefectureShortNameByCode[String(codeToken.prefix(2))] else { continue }
            let rawName = tokens[2]
            guard !rawName.isEmpty, rawName.rangeOfCharacter(from: .decimalDigits) == nil else { continue }
            let strippedName: String
            if codeToken.count == 6 {
                strippedName = stripSuffix(rawName, suffix: "区")
            } else {
                strippedName = stripSuffix(rawName, suffix: "市")
            }
            guard !strippedName.isEmpty else { continue }
            jccMap["\(pref)|\(strippedName)"] = codeToken
        }

        // 2. ku-list.txt
        var currentCity: String?
        for rawLine in kuText.split(omittingEmptySubsequences: true, whereSeparator: \.isNewline) {
            let trimmed = trimAllWhitespace(String(rawLine))
            guard !trimmed.isEmpty else { continue }

            // Header like "浜松市(1802)" or "横浜市（1101）"
            if let cityMatch = trimmed.range(of: #"^([^\s\(（]+?)市\s*[\(（]\d{4}[\)）]"#, options: .regularExpression) {
                let header = String(trimmed[cityMatch])
                if let cityEnd = header.firstIndex(of: "市") {
                    currentCity = String(header[..<cityEnd])
                }
                continue
            }

            if trimmed.contains("*") || trimmed.contains("※") || trimmed.contains("以前") {
                continue
            }
            guard let city = currentCity else { continue }
            let tokens = splitOnAllWhitespace(trimmed)
            guard tokens.count >= 3 else { continue }
            let codeToken = tokens[0]
            guard codeToken.count == 6,
                  codeToken.allSatisfy({ $0.isASCII && $0.isNumber }) else {
                continue
            }
            let wardName = stripSuffix(tokens[2], suffix: "区")
            guard !wardName.isEmpty else { continue }
            kuMap["\(city)|\(wardName)"] = codeToken
        }

        // 3. jcg-list.txt
        var activeGun: (pref: String, code: String)?
        for rawLine in jcgText.split(omittingEmptySubsequences: true, whereSeparator: \.isNewline) {
            let original = String(rawLine)
            let trimmed = trimAllWhitespace(original)
            guard !trimmed.isEmpty else { continue }

            // Abolished gun resets the active gun context
            if trimmed.hasPrefix("*") || trimmed.hasPrefix("※") {
                activeGun = nil
                continue
            }

            let tokens = splitOnAllWhitespace(trimmed)
            guard !tokens.isEmpty else { continue }

            // Check if this is a 5-digit gun code line
            let first = tokens[0]
            if first.count == 5, first.allSatisfy({ $0.isASCII && $0.isNumber }) {
                guard let pref = prefectureShortNameByCode[String(first.prefix(2))] else {
                    activeGun = nil
                    continue
                }
                if tokens.count >= 3 {
                    let restJoined = tokens[1...].joined(separator: " ")
                    if restJoined.contains("\"") || restJoined.contains("※") {
                        activeGun = nil
                        continue
                    }
                    let kanji = tokens[2]
                    activeGun = (pref: pref, code: first)

                    // Omit split-subprefecture guns (e.g. "虻田(後志)") from jcgByPrefAndGun; their towns go into jcgByPrefAndTown
                    if !kanji.contains("(") && !kanji.contains("（") {
                        let cleaned = stripSuffix(kanji, suffix: "郡")
                        if !cleaned.isEmpty {
                            gunCandidates["\(pref)|\(cleaned)", default: []].append(first)
                        }
                    }
                } else {
                    activeGun = nil
                }
                continue
            }

            // Indented sub-town line under the current active gun
            if let gun = activeGun,
               let firstChar = original.first,
               (firstChar == " " || firstChar == "\t" || firstChar == "\u{3000}"),
               tokens.count >= 2,
               tokens[0].allSatisfy({ $0.isASCII && ($0.isLetter || $0 == "-" || $0 == "'" || $0 == ".") }) {
                let townName = tokens[1]
                if !townName.isEmpty && !townName.contains("\"") && !townName.contains("※") {
                    townMap["\(gun.pref)|\(townName)"] = gun.code
                }
            }
        }

        // Only keep unambiguous gun names (1 unique code per pref|gun)
        var gunMap: [String: String] = [:]
        for (key, codes) in gunCandidates {
            let unique = Set(codes)
            if unique.count == 1, let code = unique.first {
                gunMap[key] = code
            }
        }

        return JCCJCGDataset(
            jccByPrefAndCity: jccMap,
            kuByCityAndWard: kuMap,
            jcgByPrefAndGun: gunMap,
            jcgByPrefAndTown: townMap,
            updatedAt: updatedAt,
            sourceLabel: "JARL公式リスト (取得済)"
        )
    }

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
        let snap = store.read()
        let ds = snap.dataset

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

        // 2. Active JCC (4-digit city or 6-digit Tokyo ward)
        if parsed.kind == nil || parsed.kind == .jcc {
            if code.count == 4 || code.count == 6 {
                if let (key, _) = ds.jccByPrefAndCity.first(where: { $0.value == code }) {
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
                            subAreas: code.count == 4 ? (snap.cityCodeToWards[code] ?? []) : [],
                            isOverride: false,
                            isDisabled: false
                        )
                    }
                }
            }
            // Active designated city ward (6-digit)
            if code.count == 6, let (key, _) = ds.kuByCityAndWard.first(where: { $0.value == code }) {
                let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
                if parts.count == 2 {
                    let cityPrefix = String(code.prefix(4))
                    let shortPref = snap.cityCodeToShortPref[cityPrefix] ?? (prefectureShortNameByCode[String(code.prefix(2))] ?? "")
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

        // 3. Active JCG (5-digit county/gun)
        if parsed.kind == nil || parsed.kind == .jcg {
            if code.count == 5 {
                if let (key, _) = ds.jcgByPrefAndGun.first(where: { $0.value == code }) {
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
                            subAreas: snap.gunCodeToTowns[code] ?? [],
                            isOverride: false,
                            isDisabled: false
                        )
                    }
                }
                // Split-subprefecture Hokkaido guns (only present in jcgByPrefAndTown)
                if let towns = snap.gunCodeToTowns[code], !towns.isEmpty {
                    let firstMatch = ds.jcgByPrefAndTown.first(where: { $0.value == code })?.key ?? ""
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
        let snap = store.read()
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

        // Active JARL dataset entries (including full prefecture + ward/town search)
        let codeToken = parseCodeQuery(q)?.code.lowercased()
        let entries = entries(from: snap.dataset)
        for entry in entries {
            if results.count >= limit { break }
            let prefShort = entry.prefecture.isEmpty && entry.code.count == 6
                ? (snap.cityCodeToShortPref[String(entry.code.prefix(4))] ?? prefectureShortNameByCode[String(entry.code.prefix(2))] ?? "")
                : entry.prefecture
            let fullPref = fullPrefectureName(prefShort)
            let fullDisplay = entry.areaName.hasPrefix(fullPref) || fullPref.isEmpty ? entry.areaName : "\(fullPref)\(entry.areaName)"
            let subAreas: [String]
            if entry.kind == .jcc && entry.code.count == 4 {
                subAreas = snap.cityCodeToWards[entry.code] ?? []
            } else if entry.kind == .jcg && entry.code.count == 5 {
                subAreas = snap.gunCodeToTowns[entry.code] ?? []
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
        let ds = store.read().dataset
        return (
            ds.jccByPrefAndCity.count,
            ds.kuByCityAndWard.count,
            ds.jcgByPrefAndGun.count,
            ds.jcgByPrefAndTown.count
        )
    }

    /// Returns all active JARL entries sorted by code for browsing/overriding in the UI.
    public static func builtInEntries() -> [JCCJCGMasterEntry] {
        entries(from: store.read().dataset)
    }

    private static func entries(from ds: JCCJCGDataset) -> [JCCJCGMasterEntry] {
        var entries: [JCCJCGMasterEntry] = []
        entries.reserveCapacity(
            ds.jccByPrefAndCity.count +
            ds.kuByCityAndWard.count +
            ds.jcgByPrefAndGun.count +
            ds.jcgByPrefAndTown.count
        )

        for (key, code) in ds.jccByPrefAndCity {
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

        for (key, code) in ds.kuByCityAndWard {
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

        for (key, code) in ds.jcgByPrefAndGun {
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

        for (key, code) in ds.jcgByPrefAndTown {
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
    /// User-supplied `overrides` take precedence over the active JARL snapshot; a matching override with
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

        let ds = store.read().dataset

        // 1. Designated city ward (政令指定都市の区)
        if loc.hasSuffix("市"), let wardName = extractLeadingWard(from: subLoc) {
            let cityKey = stripSuffix(loc, suffix: "市")
            if let code = ds.kuByCityAndWard["\(cityKey)|\(wardName)"] {
                return "JCC \(code)"
            }
        }
        if let (cityKey, wardName) = splitCityAndWard(loc) {
            if let code = ds.kuByCityAndWard["\(cityKey)|\(wardName)"] {
                return "JCC \(code)"
            }
        }

        // 2. Tokyo 23 special wards & regular cities
        if !pref.isEmpty, !loc.isEmpty {
            if loc.hasSuffix("区") {
                let wardKey = stripSuffix(loc, suffix: "区")
                if let code = ds.jccByPrefAndCity["\(pref)|\(wardKey)"] {
                    return "JCC \(code)"
                }
            }
            if loc.hasSuffix("市") {
                let cityKey = stripSuffix(loc, suffix: "市")
                if let code = ds.jccByPrefAndCity["\(pref)|\(cityKey)"] {
                    return "JCC \(code)"
                }
            }
            if let code = ds.jccByPrefAndCity["\(pref)|\(loc)"] {
                return "JCC \(code)"
            }
        }

        // 3. Town/village lookup first (disambiguates split-subprefecture Hokkaido guns like 虻田郡)
        if !pref.isEmpty {
            for candidate in [loc, subLoc] where !candidate.isEmpty {
                if let code = ds.jcgByPrefAndTown["\(pref)|\(candidate)"] {
                    return "JCG \(code)"
                }
            }
            if !loc.isEmpty {
                for suffix in ["町", "村"] {
                    if let code = ds.jcgByPrefAndTown["\(pref)|\(loc)\(suffix)"] {
                        return "JCG \(code)"
                    }
                }
            }
        }

        // 4. County/gun lookup
        if !pref.isEmpty, !subAdmin.isEmpty, subAdmin.hasSuffix("郡") {
            let gunKey = stripSuffix(subAdmin, suffix: "郡")
            if let code = ds.jcgByPrefAndGun["\(pref)|\(gunKey)"] {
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

    private static func trimAllWhitespace(_ string: String) -> String {
        string.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{3000}")))
    }

    private static func splitOnAllWhitespace(_ string: String) -> [String] {
        var result: [String] = []
        var current = ""
        for ch in string {
            if ch == " " || ch == "\t" || ch == "\u{3000}" || ch == "\r" {
                if !current.isEmpty {
                    result.append(current)
                    current.removeAll(keepingCapacity: true)
                }
            } else {
                current.append(ch)
            }
        }
        if !current.isEmpty {
            result.append(current)
        }
        return result
    }
}
