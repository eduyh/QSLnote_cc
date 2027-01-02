import Foundation

public struct JARLContestAreaEntry: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let code: String
    public let nameKanji: String
    public let nameRomaji: String
    public let parentPrefecture: String
    public let callArea: Int

    public var id: String { code }

    public var displayTitle: String {
        if parentPrefecture.hasPrefix("北海道") {
            return "北海道・\(nameKanji)"
        }
        if code == "48" {
            return "東京都・\(nameKanji)"
        }
        return nameKanji
    }

    public init(
        code: String,
        nameKanji: String,
        nameRomaji: String = "",
        parentPrefecture: String = "",
        callArea: Int
    ) {
        self.code = code
        self.nameKanji = nameKanji
        self.nameRomaji = nameRomaji
        self.parentPrefecture = parentPrefecture
        self.callArea = callArea
    }
}

public struct JARLContestAreaDataset: Codable, Equatable, Sendable {
    public var entries: [JARLContestAreaEntry]
    public var notes: [String]
    public var updatedAt: Date?
    public var sourceLabel: String

    public init(
        entries: [JARLContestAreaEntry],
        notes: [String],
        updatedAt: Date? = nil,
        sourceLabel: String = "内蔵JARLデータ"
    ) {
        self.entries = entries
        self.notes = notes
        self.updatedAt = updatedAt
        self.sourceLabel = sourceLabel
    }
}

public enum JARLPowerRuleScheme: String, CaseIterable, Identifiable, Codable, Sendable {
    /// ALL JA / ACAG: H (>100W), M (>10W(20W)–100W), L (>5W–10W(20W)), P (<=5W)
    case max100W_50to430
    /// 6m AND DOWN: H (>100W), M (>20W–100W), L (>5W–20W), P (<=5W)
    case max100W_vhf20W
    /// Field Day: M (>10W(20W)–50W), L (>5W–10W(20W)), P (<=5W) — 最大50W
    case fieldDayMax50W

    public var id: String { rawValue }

    public var applicableCodes: [JARLContestPowerCode] {
        switch self {
        case .fieldDayMax50W: return [.m, .l, .p]
        case .max100W_50to430, .max100W_vhf20W: return [.h, .m, .l, .p]
        }
    }

    public func rangeSummary(for code: JARLContestPowerCode) -> String {
        switch self {
        case .max100W_50to430:
            switch code {
            case .h: return "100W超"
            case .m: return "10W（20W）を超え100W以下"
            case .l: return "5Wを超え10W（20W）以下"
            case .p: return "5W以下"
            }
        case .max100W_vhf20W:
            switch code {
            case .h: return "100W超"
            case .m: return "20Wを超え100W以下"
            case .l: return "5Wを超え20W以下"
            case .p: return "5W以下"
            }
        case .fieldDayMax50W:
            switch code {
            case .h: return "対象外（最大50W）"
            case .m: return "10W（20W）を超え50W以下"
            case .l: return "5Wを超え10W（20W）以下"
            case .p: return "5W以下"
            }
        }
    }

    public var footnote: String {
        switch self {
        case .max100W_50to430: return "※（ ）内は50MHz（全市全郡は50〜430MHz）バンドのとき"
        case .max100W_vhf20W: return "※ 50MHz以上の全バンドで20W境界を適用"
        case .fieldDayMax50W: return "※（ ）内は50〜430MHzバンドのとき。最大空中線電力は50W"
        }
    }
}

public enum JARLContestPowerCode: String, CaseIterable, Identifiable, Codable, Sendable {
    case h = "H"
    case m = "M"
    case l = "L"
    case p = "P"

    public var id: String { rawValue }

    public var rangeSummary: String {
        JARLPowerRuleScheme.max100W_50to430.rangeSummary(for: self)
    }

    public var phoneticWord: String {
        switch self {
        case .h: return "Hotel"
        case .m: return "Mike"
        case .l: return "Lima"
        case .p: return "Papa"
        }
    }
}

public struct JARLPortableExample: Equatable, Sendable {
    public let callArea: Int
    public let cwText: String
    public let cwDisplay: String
    public let phoneDisplay: String
}

/// Official JARL Contest Number table (`shicho-list.txt`) and builder utilities
/// for domestic JARL contests (1.9MHz–1200MHz).
public enum JARLContestNumberCatalog {
    public static let officialListURL = URL(string: "https://www.jarl.org/Japanese/A_Shiryo/A-2_jcc-jcg/shicho-list.txt")!

    private static let lock = NSLock()
    private nonisolated(unsafe) static var downloadedDataset: JARLContestAreaDataset?

    /// Exact snapshot of official `shicho-list.txt` (UTF-8 converted from Shift-JIS).
    private static let builtInRawList: String = """
    JARLコンテストで使用する都府県・北海道の地域・番号表

    都道府県No./（地域）ナンバー  名称(ﾛｰﾏ字)    名称(漢字)

    北海道(01)
                101                Soya            宗谷
                102                Rumoi           留萌
                103                Kamikawa        上川
                104                Okhotsk         オホーツク
                105                Sorachi         空知
                106                Ishikari        石狩
                107                Nemuro          根室
                108                Shiribeshi      後志
                109                Tokachi         十勝
                110                Kushiro         釧路
                111                Hidaka          日高
                112                Iburi           胆振
                113                Hiyama          檜山
                114                Oshima          渡島

    ※札幌市内は石狩地域の区域に含まれるものとします。

    青森県(02)
    岩手県(03)
    秋田県(04)
    山形県(05)
    宮城県(06)
    福島県(07)
    新潟県(08)
    長野県(09)
    東京都(10)
                48        Ogasawara        小笠原

    ※コンテストナンバーでは大島，三宅，八丈は，東京都(10)に含まれる。
    ※硫黄島、沖ノ鳥島、南鳥島は小笠原の区域に含まれる。

    神奈川県(11)
    千葉県(12)
    埼玉県(13)
    茨城県(14)
    栃木県(15)
    群馬県(16)
    山梨県(17)
    静岡県(18)
    岐阜県(19)
    愛知県(20)
    三重県(21)
    京都府(22)
    滋賀県(23)
    奈良県(24)
    大阪府(25)
    和歌山県(26)
    兵庫県(27)
    富山県(28)
    福井県(29)
    石川県(30)
    岡山県(31)
    島根県(32)
    山口県(33)
    鳥取県(34)
    広島県(35)
    香川県(36)
    徳島県(37)
    愛媛県(38)
    高知県(39)
    福岡県(40)
    佐賀県(41)
    長崎県(42)
    熊本県(43)
    大分県(44)
    宮崎県(45)
    鹿児島県(46)
    沖縄県(47)
    """

    public static let builtInDataset: JARLContestAreaDataset = parseShichoList(
        builtInRawList,
        updatedAt: nil,
        sourceLabel: "内蔵JARLデータ"
    )

    public static func installDownloadedDataset(_ dataset: JARLContestAreaDataset?) {
        lock.lock()
        downloadedDataset = dataset
        lock.unlock()
    }

    public static var currentDataset: JARLContestAreaDataset {
        lock.lock()
        let ds = downloadedDataset ?? builtInDataset
        lock.unlock()
        return ds
    }

    public static var currentEntries: [JARLContestAreaEntry] {
        currentDataset.entries
    }

    public static var currentNotes: [String] {
        currentDataset.notes
    }

    public static var isUsingDownloadedDataset: Bool {
        lock.lock()
        let flag = (downloadedDataset != nil)
        lock.unlock()
        return flag
    }

    public static func entry(forCode code: String) -> JARLContestAreaEntry? {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        return currentEntries.first { $0.code == trimmed }
    }

    // MARK: - Parser

    public static func parseShichoList(
        _ text: String,
        updatedAt: Date? = nil,
        sourceLabel: String = "JARL公式 shicho-list.txt"
    ) -> JARLContestAreaDataset {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        var entries: [JARLContestAreaEntry] = []
        var notes: [String] = []
        var currentParent = ""

        for rawLine in normalized.components(separatedBy: "\n") {
            let trimmed = rawLine.trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: "\u{3000}")))
            guard !trimmed.isEmpty else { continue }

            if trimmed.hasPrefix("※") {
                notes.append(trimmed)
                continue
            }

            // Skip header / title lines
            if trimmed.contains("JARLコンテスト") || trimmed.contains("都道府県No.") {
                continue
            }

            // Match top-level prefecture line, e.g. "北海道(01)" or "東京都（10）"
            let prefNormalized = trimmed
                .replacingOccurrences(of: "（", with: "(")
                .replacingOccurrences(of: "）", with: ")")
            if let range = prefNormalized.range(of: #"^([^0-9\s(]+)\((\d{2})\)$"#, options: .regularExpression) {
                let matched = String(prefNormalized[range])
                if let openIdx = matched.firstIndex(of: "("),
                   let closeIdx = matched.firstIndex(of: ")") {
                    let name = String(matched[..<openIdx]).trimmingCharacters(in: .whitespaces)
                    let code = String(matched[matched.index(after: openIdx)..<closeIdx])
                    currentParent = "\(name)(\(code))"
                    // Hokkaido uses regional codes 101..114 instead of 01
                    if code != "01" {
                        entries.append(JARLContestAreaEntry(
                            code: code,
                            nameKanji: name,
                            nameRomaji: "",
                            parentPrefecture: "",
                            callArea: callArea(forCode: code)
                        ))
                    }
                    continue
                }
            }

            // Match sub-entry line, e.g. "            101                Soya            宗谷"
            if let (code, romaji, kanji) = parseSubEntry(trimmed) {
                entries.append(JARLContestAreaEntry(
                    code: code,
                    nameKanji: kanji,
                    nameRomaji: romaji,
                    parentPrefecture: currentParent,
                    callArea: callArea(forCode: code)
                ))
            }
        }

        return JARLContestAreaDataset(
            entries: entries,
            notes: notes,
            updatedAt: updatedAt,
            sourceLabel: sourceLabel
        )
    }

    private static func parseSubEntry(_ trimmed: String) -> (code: String, romaji: String, kanji: String)? {
        let tokens = trimmed
            .components(separatedBy: CharacterSet.whitespaces.union(CharacterSet(charactersIn: "\u{3000}")))
            .filter { !$0.isEmpty }
        guard tokens.count >= 3 else { return nil }
        let code = tokens[0]
        guard (2...3).contains(code.count), code.allSatisfy(\.isNumber) else { return nil }
        let romaji = tokens[1]
        let kanji = tokens.dropFirst(2).joined(separator: " ")
        return (code, romaji, kanji)
    }

    // MARK: - Area & Call Area Mapping

    public static func callArea(forCode code: String) -> Int {
        let c = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let num = Int(c) else { return 1 }
        switch num {
        case 1, 101...114: return 8
        case 2...7: return 7
        case 8...9: return 0
        case 10...17, 48: return 1
        case 18...21: return 2
        case 22...27: return 3
        case 28...30: return 9
        case 31...35: return 4
        case 36...39: return 5
        case 40...47: return 6
        default: return 1
        }
    }

    public static func is50to430MHzBand(_ band: String) -> Bool {
        switch band.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "6m", "2m", "70cm", "50", "144", "430", "50mhz", "144mhz", "430mhz":
            return true
        default:
            return false
        }
    }

    public static func powerCode(
        watts: Double,
        band: String,
        scheme: JARLPowerRuleScheme = .max100W_50to430
    ) -> JARLContestPowerCode {
        powerCode(watts: watts, is50to430MHz: is50to430MHzBand(band), scheme: scheme)
    }

    public static func powerCode(
        watts: Double,
        is50to430MHz: Bool,
        scheme: JARLPowerRuleScheme = .max100W_50to430
    ) -> JARLContestPowerCode {
        if watts <= 5.0 { return .p }
        switch scheme {
        case .max100W_50to430:
            let lMax = is50to430MHz ? 20.0 : 10.0
            if watts <= lMax { return .l }
            if watts <= 100.0 { return .m }
            return .h
        case .max100W_vhf20W:
            if watts <= 20.0 { return .l }
            if watts <= 100.0 { return .m }
            return .h
        case .fieldDayMax50W:
            let lMax = is50to430MHz ? 20.0 : 10.0
            if watts <= lMax { return .l }
            return .m
        }
    }

    public static func contestNumberSuffix(
        areaCode: String,
        watts: Double,
        band: String,
        scheme: JARLPowerRuleScheme = .max100W_50to430
    ) -> String {
        contestNumberSuffix(areaCode: areaCode, watts: watts, is50to430MHz: is50to430MHzBand(band), scheme: scheme)
    }

    public static func contestNumberSuffix(
        areaCode: String,
        watts: Double,
        is50to430MHz: Bool,
        scheme: JARLPowerRuleScheme = .max100W_50to430
    ) -> String {
        let code = areaCode.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = powerCode(watts: watts, is50to430MHz: is50to430MHz, scheme: scheme)
        return "\(code)\(p.rawValue)"
    }

    public static func buildContestNumber(
        rst: String,
        areaCode: String,
        watts: Double,
        band: String,
        scheme: JARLPowerRuleScheme = .max100W_50to430
    ) -> String {
        buildContestNumber(rst: rst, areaCode: areaCode, watts: watts, is50to430MHz: is50to430MHzBand(band), scheme: scheme)
    }

    public static func buildContestNumber(
        rst: String,
        areaCode: String,
        watts: Double,
        is50to430MHz: Bool,
        scheme: JARLPowerRuleScheme = .max100W_50to430
    ) -> String {
        let trimmedRST = rst.trimmingCharacters(in: .whitespacesAndNewlines)
        let suffix = contestNumberSuffix(areaCode: areaCode, watts: watts, is50to430MHz: is50to430MHz, scheme: scheme)
        return "\(trimmedRST)\(suffix)"
    }

    public static func extractJCCJCGDigits(_ raw: String) -> String {
        raw.filter(\.isNumber)
    }

    public static func inferAreaCode(fromJCCJCG jccJcg: String, qth: String) -> String? {
        let q = qth.trimmingCharacters(in: .whitespacesAndNewlines)
        let j = jccJcg.trimmingCharacters(in: .whitespacesAndNewlines)

        // Ogasawara & surrounding islands (48) take precedence over Tokyo (10)
        if q.contains("小笠原") || q.contains("硫黄島") || q.contains("沖ノ鳥島") || q.contains("南鳥島") {
            return "48"
        }

        // Sapporo maps to Ishikari (106) per official note
        if q.contains("札幌") {
            return "106"
        }

        // Hokkaido regional subprefectures by kanji name
        let entries = currentEntries
        for entry in entries where entry.parentPrefecture.hasPrefix("北海道") {
            if !entry.nameKanji.isEmpty && q.contains(entry.nameKanji) {
                return entry.code
            }
        }

        // Inspect digits of JCC/JCG code
        let digits = j.filter(\.isNumber)
        if digits.count >= 4 && digits.hasPrefix("0101") {
            return "106"
        }
        if digits.count >= 2 {
            let prefix2 = String(digits.prefix(2))
            if let num = Int(prefix2), (2...47).contains(num) {
                return prefix2
            }
        }

        // Fallback: match prefecture kanji name in QTH
        for entry in entries where entry.code.count == 2 && entry.code != "48" {
            if q.contains(entry.nameKanji) {
                return entry.code
            }
            let shortName = entry.nameKanji
                .replacingOccurrences(of: "県", with: "")
                .replacingOccurrences(of: "府", with: "")
                .replacingOccurrences(of: "都", with: "")
            if !shortName.isEmpty && q.contains(shortName) {
                return entry.code
            }
        }

        return nil
    }

    public static func portableExample(baseCallsign: String, areaCode: String) -> JARLPortableExample {
        let trimmed = baseCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let base = RadioHelpers.baseCallsign(trimmed)
        let resolvedBase = base.isEmpty ? "JA1RL" : base
        let area = callArea(forCode: areaCode)
        let suffixDisplay = (area == 0) ? "φ" : "\(area)"
        return JARLPortableExample(
            callArea: area,
            cwText: "\(resolvedBase)/\(area)",
            cwDisplay: "\(resolvedBase)/\(suffixDisplay)",
            phoneDisplay: "\(resolvedBase)ポータブル\(suffixDisplay)"
        )
    }

    public static func search(query: String) -> [JARLContestAreaEntry] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let entries = currentEntries
        guard !q.isEmpty else { return entries }

        return entries.filter { entry in
            if entry.code.lowercased().contains(q) { return true }
            if entry.nameKanji.lowercased().contains(q) { return true }
            if entry.nameRomaji.lowercased().contains(q) { return true }
            if entry.parentPrefecture.lowercased().contains(q) { return true }
            if "エリア\(entry.callArea)" == q || "\(entry.callArea)エリア" == q { return true }

            // Official note aliases
            if entry.code == "106" && q.contains("札幌") { return true }
            if entry.code == "48" && (q.contains("硫黄島") || q.contains("沖ノ鳥島") || q.contains("南鳥島")) { return true }
            if entry.code == "10" && (q.contains("大島") || q.contains("三宅") || q.contains("八丈")) { return true }
            return false
        }
    }
}
