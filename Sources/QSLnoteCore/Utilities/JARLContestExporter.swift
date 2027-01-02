import Foundation

public enum JARLContestExchangeKind: String, Codable, Sendable {
    case nypOperatorName
    case areaAndPower
    case cityGunAndPower
    case ageOr01
    case ituZone
    case custom
}

public enum JARLContestPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case nyp
    case allJA
    case allAsianDXCW
    case sixMeterAndDown
    case iaruHF
    case fieldDay
    case allAsianDXPhone
    case acag
    case worldWideRTTY
    case custom

    public var id: String { rawValue }

    /// Backward-compatible decoding mapping legacy `"allAsianDX"` -> `.allAsianDXCW`.
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if raw == "allAsianDX" {
            self = .allAsianDXCW
        } else if let value = JARLContestPreset(rawValue: raw) {
            self = value
        } else {
            self = .custom
        }
    }

    public var displayName: String {
        switch self {
        case .nyp: return "QSOパーティ (NYP)"
        case .allJA: return "ALL JAコンテスト"
        case .allAsianDXCW: return "ALL ASIAN DX (電信 / CW)"
        case .sixMeterAndDown: return "6m AND DOWNコンテスト"
        case .iaruHF: return "IARU HF World Championship"
        case .fieldDay: return "フィールドデーコンテスト"
        case .allAsianDXPhone: return "ALL ASIAN DX (電話 / PHONE)"
        case .acag: return "全市全郡コンテスト (ACAG)"
        case .worldWideRTTY: return "JARL World Wide RTTYコンテスト"
        case .custom: return "その他 / カスタム"
        }
    }

    public var shortName: String {
        switch self {
        case .nyp: return "NYP"
        case .allJA: return "ALL JA"
        case .allAsianDXCW: return "AADX CW"
        case .sixMeterAndDown: return "6m&Down"
        case .iaruHF: return "IARU HF"
        case .fieldDay: return "FD"
        case .allAsianDXPhone: return "AADX PH"
        case .acag: return "ACAG"
        case .worldWideRTTY: return "WW RTTY"
        case .custom: return "カスタム"
        }
    }

    public var officialContestName: String {
        switch self {
        case .nyp: return "QSOパーティ"
        case .allJA: return "ALL JAコンテスト"
        case .allAsianDXCW: return "ALL ASIAN DXコンテスト電信部門"
        case .sixMeterAndDown: return "6m AND DOWNコンテスト"
        case .iaruHF: return "IARU HF World Championship"
        case .fieldDay: return "フィールドデーコンテスト"
        case .allAsianDXPhone: return "ALL ASIAN DXコンテスト電話部門"
        case .acag: return "全市全郡コンテスト"
        case .worldWideRTTY: return "JARL World Wide RTTYコンテスト"
        case .custom: return ""
        }
    }

    public var filePrefix: String {
        switch self {
        case .nyp: return "NYP"
        case .allJA: return "ALLJA"
        case .allAsianDXCW: return "AADXCW"
        case .sixMeterAndDown: return "6D"
        case .iaruHF: return "IARUHF"
        case .fieldDay: return "FD"
        case .allAsianDXPhone: return "AADXPH"
        case .acag: return "ACAG"
        case .worldWideRTTY: return "WWRTTY"
        case .custom: return "JARL"
        }
    }

    public var defaultCategoryCode: String {
        switch self {
        case .nyp: return "30"
        case .allAsianDXCW, .allAsianDXPhone: return "SOABLP"
        case .worldWideRTTY: return "SOLP"
        case .iaruHF: return "SOAB-MIX-LP"
        case .custom: return ""
        default: return "XMA"
        }
    }

    public var defaultTimezone: DisplayTimezone {
        isInternationalDX ? .utc : .jst
    }

    public var isNYP: Bool { self == .nyp }
    public var requiresFDFields: Bool { self == .fieldDay }

    public var isInternationalDX: Bool {
        switch self {
        case .allAsianDXCW, .allAsianDXPhone, .worldWideRTTY, .iaruHF:
            return true
        default:
            return false
        }
    }

    public var usesJCCJCGNumber: Bool {
        self == .acag
    }

    public var exchangeKind: JARLContestExchangeKind {
        switch self {
        case .nyp: return .nypOperatorName
        case .allJA, .sixMeterAndDown, .fieldDay: return .areaAndPower
        case .acag: return .cityGunAndPower
        case .allAsianDXCW, .allAsianDXPhone, .worldWideRTTY: return .ageOr01
        case .iaruHF: return .ituZone
        case .custom: return .custom
        }
    }

    public var powerRuleScheme: JARLPowerRuleScheme {
        switch self {
        case .fieldDay: return .fieldDayMax50W
        case .sixMeterAndDown: return .max100W_vhf20W
        default: return .max100W_50to430
        }
    }

    public var scheduleDescription: String {
        switch self {
        case .nyp: return "毎年1月2日 09:00 〜 1月7日 21:00 JST"
        case .allJA: return "毎年4月最終日曜の前日 21:00 〜 最終日曜 21:00 JST"
        case .allAsianDXCW: return "毎年6月第3土曜 00:00 〜 翌日 24:00 UTC"
        case .sixMeterAndDown: return "毎年7月第1土曜 21:00 〜 翌日 15:00 JST"
        case .iaruHF: return "毎年7月第2土曜 12:00 〜 翌日 12:00 UTC"
        case .fieldDay: return "毎年8月第1土曜 21:00 〜 翌日 15:00 JST"
        case .allAsianDXPhone: return "毎年9月第1土曜 00:00 〜 翌日 24:00 UTC"
        case .acag: return "毎年10月第2月曜の前々日 21:00 〜 前日 21:00 JST"
        case .worldWideRTTY: return "毎年10月第3土曜 00:00 〜 翌日 24:00 UTC"
        case .custom: return "任意の日時範囲を指定してください"
        }
    }

    public var seasonalSummary: String {
        switch self {
        case .nyp: return "1月2日〜7日（お正月）"
        case .allJA: return "4月最終土日"
        case .allAsianDXCW: return "6月第3土日"
        case .sixMeterAndDown: return "7月第1土日"
        case .iaruHF: return "7月第2土日"
        case .fieldDay: return "8月第1土日"
        case .allAsianDXPhone: return "9月第1土日"
        case .acag: return "10月スポーツの日前の土日"
        case .worldWideRTTY: return "10月第3土日"
        case .custom: return "任意"
        }
    }

    public var bandsSummary: String {
        switch self {
        case .nyp: return "全アマチュアバンド"
        case .allJA: return "3.5〜50MHz"
        case .allAsianDXCW, .allAsianDXPhone: return "160m〜10m (CW / SSB)"
        case .sixMeterAndDown: return "50MHz以上"
        case .iaruHF: return "160m〜10m (CW / SSB)"
        case .fieldDay: return "1.9MHz以上 (移動推奨・最大50W)"
        case .acag: return "1.9MHz以上"
        case .worldWideRTTY: return "80m〜10m (RTTY Baudot)"
        case .custom: return "任意"
        }
    }

    public var exchangeSummary: String {
        switch self {
        case .nyp: return "RS(T) + オペレーター名（20局以上でステッカー）"
        case .allJA: return "RS(T) + 都府県・地域No + 電力1文字（100W超H / 10(20)〜100W M / 5〜10(20)W L / 5W以下P）"
        case .sixMeterAndDown: return "50〜1200MHz: RS(T)+都府県・地域No+電力 / 2400MHz以上: 市郡区No+電力（20W境界）"
        case .fieldDay: return "1.9〜1200MHz: RS(T)+地域No+電力 / 2400MHz以上: 市郡区No+電力（最大50W・局種係数あり）"
        case .acag: return "RS(T) + 市・郡・区ナンバー（JCC/JCG）+ 電力1文字（50〜430MHzは20W境界）"
        case .allAsianDXCW, .allAsianDXPhone: return "RS(T) + オペレーターの年齢（または 01）"
        case .worldWideRTTY: return "RST + 年齢（または 01 / 00 / 99）"
        case .iaruHF: return "RS(T) + ITUゾーン番号（日本本土は 45）"
        case .custom: return "コンテスト規約に従ったナンバー"
        }
    }

    public var rulesURL: URL {
        switch self {
        case .nyp: return URL(string: "https://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/qso_party_rules.html")!
        case .allJA: return URL(string: "https://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/allja_rules.html")!
        case .allAsianDXCW, .allAsianDXPhone: return URL(string: "https://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/aadx_rules.html")!
        case .sixMeterAndDown: return URL(string: "https://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/6d_rules.html")!
        case .iaruHF: return URL(string: "https://www.arrl.org/iaru-hf-world-championship")!
        case .fieldDay: return URL(string: "https://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/fd_rules.html")!
        case .acag: return URL(string: "https://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/acag_rules.html")!
        case .worldWideRTTY: return URL(string: "https://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/rtty_rules.html")!
        case .custom: return URL(string: "https://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/index.html")!
        }
    }

    public var categorySuggestions: [(code: String, label: String)] {
        switch self {
        case .nyp:
            return [
                ("30", "30: アマチュア局"),
                ("31", "31: SWL")
            ]
        case .allAsianDXCW, .allAsianDXPhone:
            return [
                ("SOABLP", "SOABLP: シングルオペ オールバンド LP"),
                ("SOABHP", "SOABHP: シングルオペ オールバンド HP"),
                ("SOABLP24", "SOABLP24: オールバンド 24時間 LP"),
                ("SOABHP24", "SOABHP24: オールバンド 24時間 HP"),
                ("SO160LP", "SO160LP: 1.9MHz LP"),
                ("SO80LP", "SO80LP: 3.5MHz LP"),
                ("SO40LP", "SO40LP: 7MHz LP"),
                ("SO20LP", "SO20LP: 14MHz LP"),
                ("SO15LP", "SO15LP: 21MHz LP"),
                ("SO10LP", "SO10LP: 28MHz LP"),
                ("SOJR", "SOJR: ジュニア (JA局・20歳未満)"),
                ("SOSV", "SOSV: シルバー (JA局・70歳以上)"),
                ("MSLP", "MSLP: マルチオペ シングルTX LP"),
                ("MSHP", "MSHP: マルチオペ シングルTX HP"),
                ("MMLP", "MMLP: マルチオペ マルチTX LP"),
                ("MMHP", "MMHP: マルチオペ マルチTX HP"),
                ("CHECKLOG", "CHECKLOG: チェックログ")
            ]
        case .worldWideRTTY:
            return [
                ("SOLP", "SOLP: シングルオペ オールバンド LP (100W以下)"),
                ("SOHP", "SOHP: シングルオペ オールバンド HP"),
                ("SOQRP", "SOQRP: シングルオペ オールバンド QRP (5W以下)"),
                ("MMLP", "MMLP: マルチオペ オールバンド LP"),
                ("MMHP", "MMHP: マルチオペ オールバンド HP"),
                ("CHECKLOG", "CHECKLOG: チェックログ")
            ]
        case .iaruHF:
            return [
                ("SOAB-MIX-LP", "SOAB-MIX-LP: シングルオペ ミックス LP"),
                ("SOAB-CW-LP", "SOAB-CW-LP: シングルオペ CW LP"),
                ("SOAB-SSB-LP", "SOAB-SSB-LP: シングルオペ SSB LP"),
                ("SOAB-MIX-HP", "SOAB-MIX-HP: シングルオペ ミックス HP"),
                ("SOAB-MIX-QRP", "SOAB-MIX-QRP: シングルオペ ミックス QRP"),
                ("CHECKLOG", "CHECKLOG: チェックログ")
            ]
        case .sixMeterAndDown:
            return [
                ("XMA", "XMA: 電信電話オールバンド"),
                ("X50", "X50: 電信電話 50MHz"),
                ("X144", "X144: 電信電話 144MHz"),
                ("X430", "X430: 電信電話 430MHz"),
                ("X1200", "X1200: 電信電話 1200MHz"),
                ("CMA", "CMA: 電信オールバンド"),
                ("PMA", "PMA: 電話オールバンド"),
                ("XS", "XS: シルバー"),
                ("SOJR", "SOJR: ジュニア"),
                ("PN", "PN: ニューカマー"),
                ("SWL", "SWL"),
                ("CHECKLOG", "CHECKLOG: チェックログ")
            ]
        default:
            return [
                ("XMA", "XMA: 電信電話オールバンド"),
                ("XMH", "XMH: 電信電話オールバンド(H)"),
                ("XMM", "XMM: 電信電話オールバンド(M)"),
                ("XMP", "XMP: 電信電話オールバンド(P)"),
                ("CMA", "CMA: 電信オールバンド"),
                ("PMA", "PMA: 電話オールバンド"),
                ("XS", "XS: シルバー"),
                ("SOJR", "SOJR: ジュニア"),
                ("PN", "PN: ニューカマー"),
                ("SWL", "SWL"),
                ("CHECKLOG", "CHECKLOG: チェックログ")
            ]
        }
    }

    public func resolvedCategoryName(for code: String) -> String {
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { return "" }
        for item in categorySuggestions where item.code.uppercased() == normalized {
            let prefix = "\(item.code): "
            if item.label.hasPrefix(prefix) {
                return String(item.label.dropFirst(prefix.count))
            }
            return item.label
        }
        return ""
    }
}

public enum JARLPowerMeasurementKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case rated
    case measured
    case unspecified

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .rated: return "定格出力"
        case .measured: return "実測出力"
        case .unspecified: return "未指定"
        }
    }
}

public struct JARLContestSubmissionInfo: Codable, Equatable, Sendable {
    public var preset: JARLContestPreset
    public var contestName: String
    public var categoryCode: String
    public var categoryName: String
    public var callsign: String
    public var opCallsign: String
    public var name: String
    public var sentOperatorNameOrNumber: String
    public var address: String
    public var tel: String
    public var email: String
    public var licenseClass: String
    public var maxPowerWatts: String
    public var powerMeasurementKind: JARLPowerMeasurementKind
    public var fdCoefficient: String
    public var opPlace: String
    public var powerSupply: String
    public var licenseDate: String
    public var age: String
    public var equipment: String
    public var multiOpList: String
    public var regClubNumber: String
    public var regClubName: String
    public var comments: String
    public var signature: String
    public var submissionDate: Date
    public var useUTC: Bool

    public var isSWL: Bool {
        let code = categoryCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return code == "31" || code == "SWL" || code.hasPrefix("SWL")
    }

    public var resolvedCategoryName: String {
        let trimmed = categoryName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? preset.resolvedCategoryName(for: categoryCode) : trimmed
    }

    public init(
        preset: JARLContestPreset = .nyp,
        contestName: String = "QSOパーティ",
        categoryCode: String = "30",
        categoryName: String = "",
        callsign: String = "",
        opCallsign: String = "",
        name: String = "",
        sentOperatorNameOrNumber: String = "",
        address: String = "",
        tel: String = "",
        email: String = "",
        licenseClass: String = "",
        maxPowerWatts: String = "50",
        powerMeasurementKind: JARLPowerMeasurementKind = .rated,
        fdCoefficient: String = "",
        opPlace: String = "",
        powerSupply: String = "",
        licenseDate: String = "",
        age: String = "",
        equipment: String = "",
        multiOpList: String = "",
        regClubNumber: String = "",
        regClubName: String = "",
        comments: String = "",
        signature: String = "",
        submissionDate: Date = Date(),
        useUTC: Bool = false
    ) {
        self.preset = preset
        self.contestName = contestName
        self.categoryCode = categoryCode
        self.categoryName = categoryName
        self.callsign = callsign
        self.opCallsign = opCallsign
        self.name = name
        self.sentOperatorNameOrNumber = sentOperatorNameOrNumber
        self.address = address
        self.tel = tel
        self.email = email
        self.licenseClass = licenseClass
        self.maxPowerWatts = maxPowerWatts
        self.powerMeasurementKind = powerMeasurementKind
        self.fdCoefficient = fdCoefficient
        self.opPlace = opPlace
        self.powerSupply = powerSupply
        self.licenseDate = licenseDate
        self.age = age
        self.equipment = equipment
        self.multiOpList = multiOpList
        self.regClubNumber = regClubNumber
        self.regClubName = regClubName
        self.comments = comments
        self.signature = signature
        self.submissionDate = submissionDate
        self.useUTC = useUTC
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.preset = try c.decodeIfPresent(JARLContestPreset.self, forKey: .preset) ?? .nyp
        self.contestName = try c.decodeIfPresent(String.self, forKey: .contestName) ?? "QSOパーティ"
        self.categoryCode = try c.decodeIfPresent(String.self, forKey: .categoryCode) ?? "30"
        self.categoryName = try c.decodeIfPresent(String.self, forKey: .categoryName) ?? ""
        self.callsign = try c.decodeIfPresent(String.self, forKey: .callsign) ?? ""
        self.opCallsign = try c.decodeIfPresent(String.self, forKey: .opCallsign) ?? ""
        self.name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        self.sentOperatorNameOrNumber = try c.decodeIfPresent(String.self, forKey: .sentOperatorNameOrNumber) ?? ""
        self.address = try c.decodeIfPresent(String.self, forKey: .address) ?? ""
        self.tel = try c.decodeIfPresent(String.self, forKey: .tel) ?? ""
        self.email = try c.decodeIfPresent(String.self, forKey: .email) ?? ""
        self.licenseClass = try c.decodeIfPresent(String.self, forKey: .licenseClass) ?? ""
        self.maxPowerWatts = try c.decodeIfPresent(String.self, forKey: .maxPowerWatts) ?? "50"
        self.powerMeasurementKind = try c.decodeIfPresent(JARLPowerMeasurementKind.self, forKey: .powerMeasurementKind) ?? .rated
        self.fdCoefficient = try c.decodeIfPresent(String.self, forKey: .fdCoefficient) ?? ""
        self.opPlace = try c.decodeIfPresent(String.self, forKey: .opPlace) ?? ""
        self.powerSupply = try c.decodeIfPresent(String.self, forKey: .powerSupply) ?? ""
        self.licenseDate = try c.decodeIfPresent(String.self, forKey: .licenseDate) ?? ""
        self.age = try c.decodeIfPresent(String.self, forKey: .age) ?? ""
        self.equipment = try c.decodeIfPresent(String.self, forKey: .equipment) ?? ""
        self.multiOpList = try c.decodeIfPresent(String.self, forKey: .multiOpList) ?? ""
        self.regClubNumber = try c.decodeIfPresent(String.self, forKey: .regClubNumber) ?? ""
        self.regClubName = try c.decodeIfPresent(String.self, forKey: .regClubName) ?? ""
        self.comments = try c.decodeIfPresent(String.self, forKey: .comments) ?? ""
        self.signature = try c.decodeIfPresent(String.self, forKey: .signature) ?? ""
        self.submissionDate = try c.decodeIfPresent(Date.self, forKey: .submissionDate) ?? Date()
        self.useUTC = try c.decodeIfPresent(Bool.self, forKey: .useUTC) ?? false
    }
}

public struct JARLContestLogRow: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let index: Int
    public let qso: QSORecord
    public let dateText: String
    public let timeText: String
    public let bandLabel: String
    public let modeLabel: String
    public let callsign: String
    public let sentRST: String
    public let sentNumber: String
    public let rcvdRST: String
    public let rcvdNumber: String
    public let multiplier: String
    public let points: Int
    public let isDuplicate: Bool
    public let remarks: String
}

public struct JARLContestBandSummary: Identifiable, Equatable, Sendable {
    public let id: String
    public let bandLabel: String
    public let qsoCount: Int
    public let validQSOCount: Int
    public let duplicateCount: Int
    public let multiplierCount: Int
    public let points: Int
}

public struct JARLContestCompiledReport: Equatable, Sendable {
    public let rows: [JARLContestLogRow]
    public let bandSummaries: [JARLContestBandSummary]
    public let totalQSOs: Int
    public let validQSOs: Int
    public let uniqueStations: Int
    public let duplicateCount: Int
    public let totalMultipliers: Int
    public let totalPoints: Int
    public let fdMultiplier: Int
    public let totalScore: Int
    public let warnings: [String]
}

public struct JARLAnnualContestStat: Identifiable, Equatable, Sendable {
    public let preset: JARLContestPreset
    public let year: Int
    public let startDate: Date
    public let endDate: Date
    public let formattedPeriod: String
    public let totalQSOs: Int
    public let validQSOs: Int
    public let uniqueStations: Int
    public let duplicateCount: Int
    public let bandSummaryText: String

    public var id: String { "\(preset.rawValue)-\(year)" }
    public var nypAchieved: Bool {
        preset.isNYP && validQSOs >= JARLContestExporter.nypRequiredStations
    }
}

public enum JARLContestExporter {
    public static let officialOath: String = "私は、JARL制定のコンテスト規約および電波法令にしたがい運用した結果、ここに提出するサマリーシートおよびログシートなどが事実と相違ないものであることを、私の名誉において誓います。"
    public static let contestHomeURL = URL(string: "https://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/index.html")!
    public static let webUploadURL = URL(string: "https://contest.jarl.org/upload-redirect.html")!
    public static let qsoPartyInfoURL = URL(string: "https://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/qso_party.html")!
    public static let logFormatInfoURL = URL(string: "https://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/logformat.html")!
    public static let officialSummarySheetPDFURL = URL(string: "https://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/summary-sheet.pdf")!
    public static let officialLogSheetPDFURL = URL(string: "https://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/logsheet.pdf")!
    public static let nypRequiredStations: Int = 20

    /// Returns the official New Year Party (QSOパーティ) interval in JST:
    /// January 2 09:00:00 JST through January 7 21:00:59 JST.
    public static func nypDateInterval(year: Int) -> (start: Date, end: Date) {
        contestDateInterval(for: .nyp, year: year)!
    }

    /// Computes the official scheduled date/time interval for any registered JARL / IARU contest in `year`.
    public static func contestDateInterval(for preset: JARLContestPreset, year: Int) -> (start: Date, end: Date)? {
        let jst = TimeZone(identifier: "Asia/Tokyo")!
        let utc = TimeZone(secondsFromGMT: 0)!

        func makeCalendar(_ tz: TimeZone) -> Calendar {
            var c = Calendar(identifier: .gregorian)
            c.timeZone = tz
            return c
        }

        func nthWeekday(year: Int, month: Int, weekday: Int, nth: Int, tz: TimeZone) -> Date {
            let cal = makeCalendar(tz)
            let first = cal.date(from: DateComponents(year: year, month: month, day: 1))!
            let firstWD = cal.component(.weekday, from: first)
            let delta = (weekday - firstWD + 7) % 7
            let day = 1 + delta + (nth - 1) * 7
            return cal.date(from: DateComponents(year: year, month: month, day: day))!
        }

        func lastWeekday(year: Int, month: Int, weekday: Int, tz: TimeZone) -> Date {
            let cal = makeCalendar(tz)
            let first = cal.date(from: DateComponents(year: year, month: month, day: 1))!
            let daysInMonth = cal.range(of: .day, in: .month, for: first)!.count
            let last = cal.date(from: DateComponents(year: year, month: month, day: daysInMonth))!
            let lastWD = cal.component(.weekday, from: last)
            let back = (lastWD - weekday + 7) % 7
            return cal.date(from: DateComponents(year: year, month: month, day: daysInMonth - back))!
        }

        func at(_ base: Date, hour: Int, minute: Int, second: Int, tz: TimeZone) -> Date {
            let cal = makeCalendar(tz)
            let dc = cal.dateComponents([.year, .month, .day], from: base)
            return cal.date(from: DateComponents(year: dc.year, month: dc.month, day: dc.day, hour: hour, minute: minute, second: second))!
        }

        switch preset {
        case .nyp:
            let cal = makeCalendar(jst)
            let start = cal.date(from: DateComponents(year: year, month: 1, day: 2, hour: 9, minute: 0, second: 0))!
            let end = cal.date(from: DateComponents(year: year, month: 1, day: 7, hour: 21, minute: 0, second: 59))!
            return (start, end)

        case .allJA:
            // Last Sunday of April: Saturday 21:00 JST through Sunday 21:00 JST
            let cal = makeCalendar(jst)
            let sunday = lastWeekday(year: year, month: 4, weekday: 1, tz: jst)
            let saturday = cal.date(byAdding: .day, value: -1, to: sunday)!
            return (at(saturday, hour: 21, minute: 0, second: 0, tz: jst), at(sunday, hour: 21, minute: 0, second: 59, tz: jst))

        case .allAsianDXCW:
            // 3rd Saturday of June 00:00 UTC through Sunday 23:59:59 UTC
            let cal = makeCalendar(utc)
            let saturday = nthWeekday(year: year, month: 6, weekday: 7, nth: 3, tz: utc)
            let sunday = cal.date(byAdding: .day, value: 1, to: saturday)!
            return (at(saturday, hour: 0, minute: 0, second: 0, tz: utc), at(sunday, hour: 23, minute: 59, second: 59, tz: utc))

        case .sixMeterAndDown:
            // 1st Saturday of July 21:00 JST through Sunday 15:00 JST
            let cal = makeCalendar(jst)
            let saturday = nthWeekday(year: year, month: 7, weekday: 7, nth: 1, tz: jst)
            let sunday = cal.date(byAdding: .day, value: 1, to: saturday)!
            return (at(saturday, hour: 21, minute: 0, second: 0, tz: jst), at(sunday, hour: 15, minute: 0, second: 59, tz: jst))

        case .iaruHF:
            // 2nd Saturday of July 12:00 UTC through Sunday 12:00 UTC
            let cal = makeCalendar(utc)
            let saturday = nthWeekday(year: year, month: 7, weekday: 7, nth: 2, tz: utc)
            let sunday = cal.date(byAdding: .day, value: 1, to: saturday)!
            return (at(saturday, hour: 12, minute: 0, second: 0, tz: utc), at(sunday, hour: 12, minute: 0, second: 59, tz: utc))

        case .fieldDay:
            // 1st Saturday of August 21:00 JST through Sunday 15:00 JST
            let cal = makeCalendar(jst)
            let saturday = nthWeekday(year: year, month: 8, weekday: 7, nth: 1, tz: jst)
            let sunday = cal.date(byAdding: .day, value: 1, to: saturday)!
            return (at(saturday, hour: 21, minute: 0, second: 0, tz: jst), at(sunday, hour: 15, minute: 0, second: 59, tz: jst))

        case .allAsianDXPhone:
            // 1st Saturday of September 00:00 UTC through Sunday 23:59:59 UTC
            let cal = makeCalendar(utc)
            let saturday = nthWeekday(year: year, month: 9, weekday: 7, nth: 1, tz: utc)
            let sunday = cal.date(byAdding: .day, value: 1, to: saturday)!
            return (at(saturday, hour: 0, minute: 0, second: 0, tz: utc), at(sunday, hour: 23, minute: 59, second: 59, tz: utc))

        case .acag:
            // 2nd Monday of October (Sports Day): Saturday 21:00 JST through Sunday 21:00 JST
            let cal = makeCalendar(jst)
            let monday = nthWeekday(year: year, month: 10, weekday: 2, nth: 2, tz: jst)
            let saturday = cal.date(byAdding: .day, value: -2, to: monday)!
            let sunday = cal.date(byAdding: .day, value: -1, to: monday)!
            return (at(saturday, hour: 21, minute: 0, second: 0, tz: jst), at(sunday, hour: 21, minute: 0, second: 59, tz: jst))

        case .worldWideRTTY:
            // 3rd Saturday of October 00:00 UTC through Sunday 23:59:59 UTC
            let cal = makeCalendar(utc)
            let saturday = nthWeekday(year: year, month: 10, weekday: 7, nth: 3, tz: utc)
            let sunday = cal.date(byAdding: .day, value: 1, to: saturday)!
            return (at(saturday, hour: 0, minute: 0, second: 0, tz: utc), at(sunday, hour: 23, minute: 59, second: 59, tz: utc))

        case .custom:
            return nil
        }
    }

    public static func formattedIntervalSummary(for preset: JARLContestPreset, year: Int) -> String {
        guard let interval = contestDateInterval(for: preset, year: year) else {
            return "任意の日時範囲を指定"
        }
        let tz = preset.isInternationalDX ? TimeZone(secondsFromGMT: 0)! : TimeZone(identifier: "Asia/Tokyo")!
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = tz
        fmt.dateFormat = "M/d HH:mm"
        let tzLabel = preset.isInternationalDX ? "UTC" : "JST"
        return "\(fmt.string(from: interval.start)) 〜 \(fmt.string(from: interval.end)) \(tzLabel)"
    }

    public static func annualContestSummaries(qsos: [QSORecord], year: Int) -> [JARLAnnualContestStat] {
        JARLContestPreset.allCases.filter { $0 != .custom }.compactMap { preset in
            guard let interval = contestDateInterval(for: preset, year: year) else { return nil }
            let matched = qsos.filter { $0.qsoDateTime >= interval.start && $0.qsoDateTime <= interval.end }
            let info = JARLContestSubmissionInfo(
                preset: preset,
                contestName: preset.officialContestName,
                categoryCode: preset.defaultCategoryCode,
                useUTC: preset.defaultTimezone == .utc
            )
            let report = compile(qsos: matched, info: info)
            let bandSummaryText = report.bandSummaries
                .filter { $0.validQSOCount > 0 }
                .map { "\($0.bandLabel):\($0.validQSOCount)" }
                .joined(separator: " ")

            return JARLAnnualContestStat(
                preset: preset,
                year: year,
                startDate: interval.start,
                endDate: interval.end,
                formattedPeriod: formattedIntervalSummary(for: preset, year: year),
                totalQSOs: report.totalQSOs,
                validQSOs: report.validQSOs,
                uniqueStations: report.uniqueStations,
                duplicateCount: report.duplicateCount,
                bandSummaryText: bandSummaryText
            )
        }
    }

    public static func jarlBandLabel(forBand band: String, frequencyMHz: Double? = nil) -> String {
        switch band.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "160m": return "1.9"
        case "80m": return "3.5"
        case "40m": return "7"
        case "30m": return "10"
        case "20m": return "14"
        case "17m": return "18"
        case "15m": return "21"
        case "12m": return "24"
        case "10m": return "28"
        case "6m": return "50"
        case "2m": return "144"
        case "70cm": return "430"
        case "23cm": return "1200"
        case "13cm": return "2400"
        case "9cm": return "3400"
        case "5cm": return "5600"
        case "3cm": return "10G"
        case "1.25cm": return "24G"
        default:
            if let f = frequencyMHz {
                if f < 2.1 { return "1.9" }
                if f < 4.0 { return "3.5" }
                if f < 7.5 { return "7" }
                if f < 10.5 { return "10" }
                if f < 14.5 { return "14" }
                if f < 18.5 { return "18" }
                if f < 21.6 { return "21" }
                if f < 25.0 { return "24" }
                if f < 30.0 { return "28" }
                if f < 55.0 { return "50" }
                if f < 150.0 { return "144" }
                if f < 450.0 { return "430" }
                if f < 1350.0 { return "1200" }
                if f < 2500.0 { return "2400" }
                if f < 6000.0 { return "5600" }
                return "10G"
            }
            return band.isEmpty ? "-" : band
        }
    }

    private static let bandSortOrder = [
        "1.9", "3.5", "7", "10", "14", "18", "21", "24", "28", "50", "144", "430", "1200", "2400", "3400", "5600", "10G", "24G"
    ]

    public static func compile(
        qsos: [QSORecord],
        info: JARLContestSubmissionInfo
    ) -> JARLContestCompiledReport {
        let sorted = qsos.sorted { $0.qsoDateTime < $1.qsoDateTime }
        let tz: TimeZone = info.useUTC ? TimeZone(secondsFromGMT: 0)! : TimeZone(identifier: "Asia/Tokyo")!

        let dateFmt = DateFormatter()
        dateFmt.locale = Locale(identifier: "en_US_POSIX")
        dateFmt.timeZone = tz
        dateFmt.dateFormat = "yyyy-MM-dd"

        let timeFmt = DateFormatter()
        timeFmt.locale = Locale(identifier: "en_US_POSIX")
        timeFmt.timeZone = tz
        timeFmt.dateFormat = "HH:mm"

        var seenDuplicates: Set<String> = []
        var uniqueStations: Set<String> = []
        var seenMultipliersByBand: [String: Set<String>] = [:]
        var bandAccum: [String: (qso: Int, valid: Int, dup: Int, mult: Int, pts: Int)] = [:]

        var rows: [JARLContestLogRow] = []
        var totalPoints = 0
        var totalMults = 0
        var dupCount = 0
        var missingSentCount = 0
        var missingRcvdCount = 0

        let isNYP = info.preset.isNYP
        let fallbackSent = info.sentOperatorNameOrNumber.trimmingCharacters(in: .whitespacesAndNewlines)

        for (idx, q) in sorted.enumerated() {
            let call = q.callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            let baseCall = RadioHelpers.baseCallsign(call).uppercased()
            let bandLabel = jarlBandLabel(forBand: q.band, frequencyMHz: q.frequencyMHz)
            let modeLabel = jarlModeLabel(for: q)

            // NYP counts each unique station once across all bands; general contests deduplicate per band.
            let dupKey = isNYP ? call : "\(call)|\(bandLabel)"
            let isDup = !call.isEmpty && !seenDuplicates.insert(dupKey).inserted
            if isDup { dupCount += 1 }
            if !baseCall.isEmpty { uniqueStations.insert(baseCall) }

            let sentRST = q.rstSent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? RadioHelpers.defaultRST(forMode: modeLabel)
                : q.rstSent.trimmingCharacters(in: .whitespacesAndNewlines)
            let rcvdRST = q.rstRcvd.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? RadioHelpers.defaultRST(forMode: modeLabel)
                : q.rstRcvd.trimmingCharacters(in: .whitespacesAndNewlines)

            let rawSent = q.stxString.trimmingCharacters(in: .whitespacesAndNewlines)
            let sentNo = rawSent.isEmpty ? fallbackSent : rawSent

            let rcvdNo: String
            if isNYP {
                let op = q.operatorName.trimmingCharacters(in: .whitespacesAndNewlines)
                let srx = q.srxString.trimmingCharacters(in: .whitespacesAndNewlines)
                rcvdNo = op.isEmpty ? srx : op
            } else {
                rcvdNo = q.srxString.trimmingCharacters(in: .whitespacesAndNewlines)
            }

            if sentNo.isEmpty { missingSentCount += 1 }
            if rcvdNo.isEmpty { missingRcvdCount += 1 }

            let pts = isDup ? 0 : 1
            totalPoints += pts

            var multDisplay = "-"
            if !isDup {
                if isNYP {
                    multDisplay = "1"
                    totalMults += 1
                } else {
                    let multKey = extractMultiplier(from: rcvdNo, preset: info.preset)
                    if !multKey.isEmpty {
                        var set = seenMultipliersByBand[bandLabel] ?? []
                        if set.insert(multKey).inserted {
                            seenMultipliersByBand[bandLabel] = set
                            multDisplay = multKey
                            totalMults += 1
                        }
                    }
                }
            }

            var b = bandAccum[bandLabel] ?? (0, 0, 0, 0, 0)
            b.qso += 1
            if isDup { b.dup += 1 } else { b.valid += 1 }
            if multDisplay != "-" { b.mult += 1 }
            b.pts += pts
            bandAccum[bandLabel] = b

            let remarks = isDup ? "DUP" : q.remarks.trimmingCharacters(in: .whitespacesAndNewlines)

            rows.append(JARLContestLogRow(
                id: q.id,
                index: idx + 1,
                qso: q,
                dateText: dateFmt.string(from: q.qsoDateTime),
                timeText: timeFmt.string(from: q.qsoDateTime),
                bandLabel: bandLabel,
                modeLabel: modeLabel,
                callsign: call,
                sentRST: sentRST,
                sentNumber: sentNo,
                rcvdRST: rcvdRST,
                rcvdNumber: rcvdNo,
                multiplier: multDisplay,
                points: pts,
                isDuplicate: isDup,
                remarks: remarks
            ))
        }

        let bandSummaries = bandAccum.keys.sorted { a, b in
            let ia = bandSortOrder.firstIndex(of: a) ?? 999
            let ib = bandSortOrder.firstIndex(of: b) ?? 999
            if ia != ib { return ia < ib }
            return a < b
        }.map { band in
            let acc = bandAccum[band]!
            return JARLContestBandSummary(
                id: band,
                bandLabel: band,
                qsoCount: acc.qso,
                validQSOCount: acc.valid,
                duplicateCount: acc.dup,
                multiplierCount: acc.mult,
                points: acc.pts
            )
        }

        let validCount = rows.count - dupCount
        let fdCoeff: Int
        if info.preset.requiresFDFields, let parsed = Int(info.fdCoefficient.trimmingCharacters(in: .whitespaces)), parsed > 0 {
            fdCoeff = parsed
        } else {
            fdCoeff = 1
        }

        let totalScore: Int
        if isNYP {
            totalScore = validCount
        } else {
            totalScore = totalPoints * max(1, totalMults) * fdCoeff
        }

        // Validation warnings
        var warnings: [String] = []
        if info.callsign.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            warnings.append("自局コールサインが未入力です。")
        }
        if info.categoryCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            warnings.append("参加部門コードが未入力です。")
        }
        if info.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            warnings.append("氏名（またはクラブ局名）が未入力です。")
        }
        if info.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            warnings.append("連絡先住所が未入力です。")
        }
        if info.email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            warnings.append("E-mailアドレスが未入力です（電子ログ提出時は必須）。")
        }
        if info.preset.isNYP && validCount < nypRequiredStations {
            warnings.append("NYPステッカー申請には \(nypRequiredStations) 局以上の有効交信が必要です（現在 \(validCount) 局）。")
        }
        if missingSentCount > 0 {
            warnings.append(isNYP
                ? "送信オペレーター名が空の交信が \(missingSentCount) 件あります。"
                : "送信ナンバー (STX) が空の交信が \(missingSentCount) 件あります。")
        }
        if missingRcvdCount > 0 {
            warnings.append(isNYP
                ? "相手オペレーター名が空の交信が \(missingRcvdCount) 件あります。"
                : "受信ナンバー (SRX) が空の交信が \(missingRcvdCount) 件あります。")
        }
        if info.preset.requiresFDFields && info.opPlace.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            warnings.append("フィールドデーコンテストは運用地 (<OPPLACE>) の記入が必須です。")
        }

        return JARLContestCompiledReport(
            rows: rows,
            bandSummaries: bandSummaries,
            totalQSOs: rows.count,
            validQSOs: validCount,
            uniqueStations: uniqueStations.count,
            duplicateCount: dupCount,
            totalMultipliers: totalMults,
            totalPoints: totalPoints,
            fdMultiplier: fdCoeff,
            totalScore: totalScore,
            warnings: warnings
        )
    }

    public static func generateElectronicLog(
        report: JARLContestCompiledReport,
        info: JARLContestSubmissionInfo
    ) -> String {
        var lines: [String] = []
        lines.append("<SUMMARYSHEET VERSION=R2.1>")

        func addTag(_ tag: String, _ rawValue: String) {
            let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            lines.append("<\(tag)>\(trimmed)</\(tag)>")
        }

        let contestName = info.contestName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? info.preset.officialContestName
            : info.contestName
        addTag("CONTESTNAME", contestName)
        addTag("CATEGORYCODE", info.categoryCode.uppercased())
        addTag("CALLSIGN", info.callsign.uppercased())
        addTag("OPCALLSIGN", info.opCallsign.uppercased())
        addTag("TOTALSCORE", "\(report.totalScore)")
        addTag("ADDRESS", info.address)
        addTag("NAME", info.name)
        addTag("TEL", info.tel)
        addTag("EMAIL", info.email)
        addTag("LICENSEDATE", info.licenseDate)
        addTag("AGE", info.age)
        addTag("POWER", info.isSWL ? "0" : cleanedNumberString(info.maxPowerWatts))
        if info.preset.requiresFDFields {
            addTag("FDCOEFF", info.fdCoefficient)
            addTag("POWERSUPPLY", info.powerSupply)
        }
        addTag("OPPLACE", info.opPlace)
        addTag("COMMENTS", info.comments)
        addTag("MULTIOPLIST", info.multiOpList)
        addTag("REGCLUBNUMBER", info.regClubNumber)
        addTag("OATH", officialOath)
        addTag("DATE", formattedJapaneseDate(info.submissionDate))
        let sig = info.signature.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? info.name : info.signature
        addTag("SIGNATURE", sig)
        lines.append("</SUMMARYSHEET>")

        lines.append("<LOGSHEET TYPE=\"QSLnote\">")
        for row in report.rows {
            let parts: [String] = [
                row.dateText,
                row.timeText,
                pad(row.bandLabel, to: 4),
                pad(row.modeLabel, to: 4),
                pad(row.callsign, to: 10),
                pad(row.sentRST, to: 3),
                pad(sanitizeNumberField(row.sentNumber, allowJapanese: info.preset.isNYP), to: info.preset.isNYP ? 8 : 6),
                pad(row.rcvdRST, to: 3),
                pad(sanitizeNumberField(row.rcvdNumber, allowJapanese: info.preset.isNYP), to: info.preset.isNYP ? 8 : 6),
                pad(row.multiplier, to: 4),
                "\(row.points)"
            ]
            lines.append(parts.joined(separator: " "))
        }
        lines.append("</LOGSHEET>")
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    // MARK: - Helpers

    public static func formattedJapaneseDate(_ date: Date) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 2027)年\(c.month ?? 1)月\(c.day ?? 1)日"
    }

    private static func jarlModeLabel(for qso: QSORecord) -> String {
        let mode = qso.displayMode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        switch mode {
        case "USB", "LSB": return "SSB"
        case "C4FM": return "FM"
        case "": return "SSB"
        default: return mode
        }
    }

    private static func extractMultiplier(from rcvdNo: String, preset: JARLContestPreset) -> String {
        let trimmed = rcvdNo.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !trimmed.isEmpty else { return "" }
        if preset.isInternationalDX || preset == .custom {
            return trimmed
        }
        // Domestic JARL contests append a single power code letter (H/M/L/P) to the area/city/gun code.
        if trimmed.count >= 2, let last = trimmed.last, "HMLP".contains(last) {
            let prefix = String(trimmed.dropLast())
            if prefix.allSatisfy(\.isNumber) {
                return prefix
            }
        }
        return trimmed
    }

    private static func sanitizeNumberField(_ raw: String, allowJapanese: Bool) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        value = value.replacingOccurrences(of: " ", with: "")
        value = value.replacingOccurrences(of: "\t", with: "")
        if !allowJapanese {
            value = value.uppercased()
        }
        return value.isEmpty ? "-" : value
    }

    private static func cleanedNumberString(_ raw: String) -> String {
        let s = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
            .replacingOccurrences(of: "W", with: "")
            .replacingOccurrences(of: ",", with: "")
        return s
    }

    private static func pad(_ text: String, to width: Int) -> String {
        let len = text.count
        if len >= width { return text }
        return text + String(repeating: " ", count: width - len)
    }
}
