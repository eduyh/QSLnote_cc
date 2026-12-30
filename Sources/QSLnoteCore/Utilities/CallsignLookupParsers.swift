import Foundation

public enum CallsignLookupExternalLinks {
    public static let qrzXMLEndpoint = URL(string: "https://xmldata.qrz.com/xml/current/")!
    public static let hamQTHXMLEndpoint = URL(string: "https://www.hamqth.com/xml.php")!
    public static let micJapanEndpointBase = "https://www.tele.soumu.go.jp/musen/list"
    public static let lotwUserActivityURL = URL(string: "https://lotw.arrl.org/lotw-user-activity.csv")!
    public static let eqslAGMemberListURL = URL(string: "https://www.eqsl.cc/qslcard/DownloadedFiles/AGMemberList.txt")!
    public static let ctyDatURL = URL(string: "https://www.country-files.com/cty/cty.dat")!

    public static func qrzWebURL(for callsign: String) -> URL? {
        let base = RadioHelpers.baseCallsign(callsign)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        guard !base.isEmpty,
              let encoded = base.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            return nil
        }
        return URL(string: "https://www.qrz.com/db/\(encoded)")
    }

    public static func micJapanURL(for callsign: String) -> URL? {
        let base = RadioHelpers.baseCallsign(callsign)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        guard !base.isEmpty else { return nil }
        var comps = URLComponents(string: micJapanEndpointBase)
        comps?.queryItems = [
            URLQueryItem(name: "ST", value: "1"),
            URLQueryItem(name: "OF", value: "2"),
            URLQueryItem(name: "DA", value: "1"),
            URLQueryItem(name: "OW", value: "AT"),
            URLQueryItem(name: "DC", value: "1"),
            URLQueryItem(name: "SC", value: "1"),
            URLQueryItem(name: "MA", value: base)
        ]
        return comps?.url
    }
}

public struct CallsignLookupResult: Equatable, Sendable {
    public var sources: [String]
    public var callsign: String
    public var name: String
    public var qth: String
    public var jccJcg: String
    public var gridSquare: String
    public var dxcc: String
    public var country: String
    public var continent: String
    public var cqZone: String
    public var ituZone: String
    public var iota: String
    public var state: String
    public var qslVia: String
    public var usesLoTW: Bool?
    public var usesEQSL: Bool?
    public var licenseNote: String

    public init(
        sources: [String] = [],
        callsign: String = "",
        name: String = "",
        qth: String = "",
        jccJcg: String = "",
        gridSquare: String = "",
        dxcc: String = "",
        country: String = "",
        continent: String = "",
        cqZone: String = "",
        ituZone: String = "",
        iota: String = "",
        state: String = "",
        qslVia: String = "",
        usesLoTW: Bool? = nil,
        usesEQSL: Bool? = nil,
        licenseNote: String = ""
    ) {
        self.sources = sources
        self.callsign = callsign
        self.name = name
        self.qth = qth
        self.jccJcg = jccJcg
        self.gridSquare = gridSquare
        self.dxcc = dxcc
        self.country = country
        self.continent = continent
        self.cqZone = cqZone
        self.ituZone = ituZone
        self.iota = iota
        self.state = state
        self.qslVia = qslVia
        self.usesLoTW = usesLoTW
        self.usesEQSL = usesEQSL
        self.licenseNote = licenseNote
    }

    public var isEmpty: Bool {
        name.isEmpty && qth.isEmpty && jccJcg.isEmpty && gridSquare.isEmpty
            && dxcc.isEmpty && country.isEmpty && continent.isEmpty
            && cqZone.isEmpty && ituZone.isEmpty && iota.isEmpty
            && state.isEmpty && qslVia.isEmpty && usesLoTW == nil
            && usesEQSL == nil && licenseNote.isEmpty
    }

    /// Returns a merged result preferring non-empty fields from `self`, filling gaps from `fallback`.
    public func merged(with fallback: CallsignLookupResult) -> CallsignLookupResult {
        var combinedSources = self.sources
        for src in fallback.sources where !combinedSources.contains(src) {
            combinedSources.append(src)
        }
        return CallsignLookupResult(
            sources: combinedSources,
            callsign: !self.callsign.isEmpty ? self.callsign : fallback.callsign,
            name: !self.name.isEmpty ? self.name : fallback.name,
            qth: !self.qth.isEmpty ? self.qth : fallback.qth,
            jccJcg: !self.jccJcg.isEmpty ? self.jccJcg : fallback.jccJcg,
            gridSquare: !self.gridSquare.isEmpty ? self.gridSquare : fallback.gridSquare,
            dxcc: !self.dxcc.isEmpty ? self.dxcc : fallback.dxcc,
            country: !self.country.isEmpty ? self.country : fallback.country,
            continent: !self.continent.isEmpty ? self.continent : fallback.continent,
            cqZone: !self.cqZone.isEmpty ? self.cqZone : fallback.cqZone,
            ituZone: !self.ituZone.isEmpty ? self.ituZone : fallback.ituZone,
            iota: !self.iota.isEmpty ? self.iota : fallback.iota,
            state: !self.state.isEmpty ? self.state : fallback.state,
            qslVia: !self.qslVia.isEmpty ? self.qslVia : fallback.qslVia,
            usesLoTW: self.usesLoTW ?? fallback.usesLoTW,
            usesEQSL: self.usesEQSL ?? fallback.usesEQSL,
            licenseNote: !self.licenseNote.isEmpty ? self.licenseNote : fallback.licenseNote
        )
    }
}

public struct CTYMatch: Equatable, Sendable {
    public let country: String
    public let primaryPrefix: String
    public let dxcc: String
    public let continent: String
    public let cqZone: String
    public let ituZone: String

    public init(
        country: String,
        primaryPrefix: String,
        dxcc: String,
        continent: String,
        cqZone: String,
        ituZone: String
    ) {
        self.country = country
        self.primaryPrefix = primaryPrefix
        self.dxcc = dxcc
        self.continent = continent
        self.cqZone = cqZone
        self.ituZone = ituZone
    }
}

public struct CTYDatabase: Equatable, Sendable {
    public let entityCount: Int
    public let exactMatches: [String: CTYMatch]
    public let prefixMatches: [String: CTYMatch]
    public let maxPrefixLength: Int

    public init(
        entityCount: Int,
        exactMatches: [String: CTYMatch],
        prefixMatches: [String: CTYMatch]
    ) {
        self.entityCount = entityCount
        self.exactMatches = exactMatches
        self.prefixMatches = prefixMatches
        self.maxPrefixLength = prefixMatches.keys.map(\.count).max() ?? 0
    }

    public static let dxccCodeByPrimaryPrefix: [String: String] = [
        "JA": "339", "JD/M": "177", "JD/O": "192",
        "K": "291", "KH6": "110", "KL": "6", "KP4": "202", "KH2": "103", "KH0": "166",
        "VE": "1", "VK": "150", "ZL": "170", "HL": "137", "BV": "386", "BY": "318",
        "DL": "230", "G": "223", "GM": "279", "GW": "294", "GI": "265", "F": "227",
        "I": "248", "EA": "281", "CT": "272", "ON": "209", "PA": "263", "HB": "287",
        "OE": "206", "OZ": "221", "SM": "284", "LA": "266", "OH": "224", "SP": "269",
        "OK": "503", "OM": "504", "HA": "239", "YO": "275", "LZ": "212", "SV": "236",
        "UA": "54", "UA9": "15", "UR": "288", "9A": "497", "S5": "499", "EI": "245",
        "PY": "108", "LU": "100", "CE": "112", "XE": "50", "DU": "375", "YB": "327",
        "HS": "387", "9M2": "299", "9M6": "46", "9V": "381", "VU": "324", "3W": "293",
        "VR": "321", "XX9": "152", "ZS": "462", "5H": "470", "TA": "390", "4X": "336",
        "A6": "391", "A7": "376", "A9": "304", "JT": "363", "T8": "22", "V6": "173",
        "FO": "175", "FK": "162", "3D2": "176", "ZK3": "270", "E5/S": "191", "HC": "120",
        "HK": "116", "YV": "148", "OA": "136", "CX": "144", "TI": "308", "HP": "88"
    ]

    /// Lightweight offline fallback covering major DXCC entities before `cty.dat` is downloaded.
    public static let builtInFallback: CTYDatabase = {
        let defs: [(country: String, prefix: String, dxcc: String, cont: String, cq: String, itu: String, aliases: [String])] = [
            ("Japan", "JA", "339", "AS", "25", "45", [
                "JA", "JB", "JC", "JD", "JE", "JF", "JG", "JH", "JI", "JJ", "JK", "JL", "JM", "JN", "JO", "JP", "JQ", "JR", "JS",
                "7J", "7K", "7L", "7M", "7N", "8J", "8K", "8L", "8M", "8N"
            ]),
            ("Minami Torishima", "JD/M", "177", "OC", "27", "90", ["JD1M"]),
            ("Ogasawara", "JD/O", "192", "AS", "27", "45", ["JD1O"]),
            ("United States", "K", "291", "NA", "05", "08", [
                "K", "W", "N", "AA", "AB", "AC", "AD", "AE", "AF", "AG", "AI", "AJ", "AK", "AL"
            ]),
            ("Hawaii", "KH6", "110", "OC", "31", "61", ["KH6", "KH7", "AH6", "NH6", "WH6"]),
            ("Alaska", "KL", "6", "NA", "01", "01", ["KL", "AL", "NL", "WL"]),
            ("Canada", "VE", "1", "NA", "05", "09", ["VE", "VA", "VO", "VY", "CF", "CG", "CJ", "CK"]),
            ("Australia", "VK", "150", "OC", "30", "59", ["VK", "AX", "VH", "VJ"]),
            ("New Zealand", "ZL", "170", "OC", "32", "60", ["ZL", "ZM"]),
            ("Republic of Korea", "HL", "137", "AS", "25", "44", ["HL", "DS", "DT", "6K", "6L", "6M", "6N", "D7", "D8", "D9"]),
            ("Taiwan", "BV", "386", "AS", "24", "44", ["BV", "BM", "BN", "BO", "BP", "BQ", "BU", "BX"]),
            ("China", "BY", "318", "AS", "24", "44", ["BY", "BA", "BD", "BG", "BH", "BI", "BL", "BZ", "XS"]),
            ("Hong Kong", "VR", "321", "AS", "24", "44", ["VR", "VR2"]),
            ("Philippines", "DU", "375", "OC", "27", "50", ["DU", "DV", "DW", "DX", "DY", "DZ", "4D", "4E", "4F", "4G", "4H", "4I"]),
            ("Indonesia", "YB", "327", "OC", "28", "54", ["YB", "YC", "YD", "YE", "YF", "YG", "YH"]),
            ("Thailand", "HS", "387", "AS", "26", "49", ["HS", "E2"]),
            ("West Malaysia", "9M2", "299", "AS", "28", "54", ["9M2", "9M4", "9W2", "9W4"]),
            ("East Malaysia", "9M6", "46", "OC", "28", "54", ["9M6", "9M8", "9W6", "9W8"]),
            ("Singapore", "9V", "381", "AS", "28", "54", ["9V", "S6"]),
            ("Vietnam", "3W", "293", "AS", "26", "49", ["3W", "XV"]),
            ("India", "VU", "324", "AS", "22", "41", ["VU", "AT", "AU", "AV", "AW"]),
            ("Germany", "DL", "230", "EU", "14", "28", ["DA", "DB", "DC", "DD", "DE", "DF", "DG", "DH", "DI", "DJ", "DK", "DL", "DM", "DN", "DO", "DP", "DQ", "DR"]),
            ("England", "G", "223", "EU", "14", "27", ["G", "M", "2E"]),
            ("France", "F", "227", "EU", "14", "27", ["F", "TM"]),
            ("Italy", "I", "248", "EU", "15", "28", ["I", "IK", "IZ", "IU", "IW"]),
            ("Spain", "EA", "281", "EU", "14", "37", ["EA", "EB", "EC", "ED", "EE", "EF", "EG", "EH"]),
            ("Netherlands", "PA", "263", "EU", "14", "27", ["PA", "PB", "PC", "PD", "PE", "PF", "PG", "PH", "PI"]),
            ("Poland", "SP", "269", "EU", "15", "28", ["SP", "SQ", "SO", "SN", "HF"]),
            ("Sweden", "SM", "284", "EU", "14", "18", ["SM", "SA", "SB", "SC", "SD", "SE", "SF", "SG", "SH", "SI", "SJ", "SK", "SL"]),
            ("Norway", "LA", "266", "EU", "14", "18", ["LA", "LB", "LC", "LD", "LE", "LF", "LG", "LH", "LI", "LJ", "LK", "LL", "LM", "LN"]),
            ("Finland", "OH", "224", "EU", "15", "18", ["OH", "OF", "OG", "OI"]),
            ("European Russia", "UA", "54", "EU", "16", "29", ["UA", "RA", "R1", "R2", "R3", "R4", "R5", "R6", "R7", "RK", "RN", "RU", "RV", "RW", "RX", "RY", "RZ"]),
            ("Asiatic Russia", "UA9", "15", "AS", "17", "30", ["UA0", "UA8", "UA9", "RA0", "RA8", "RA9", "R0", "R8", "R9", "RK0", "RK9", "RN0", "RN9", "RU0", "RU9"]),
            ("Brazil", "PY", "108", "SA", "11", "15", ["PY", "PP", "PQ", "PR", "PS", "PT", "PU", "PV", "PW"]),
            ("Argentina", "LU", "100", "SA", "13", "14", ["LU", "AY", "AZ"]),
            ("Chile", "CE", "112", "SA", "12", "14", ["CE", "CA", "CB", "CC", "CD", "XQ"]),
            ("South Africa", "ZS", "462", "AF", "38", "57", ["ZS", "ZR", "ZT", "ZU"]),
            ("Guam", "KH2", "103", "OC", "27", "64", ["KH2", "AH2", "NH2", "WH2"]),
            ("Mariana Islands", "KH0", "166", "OC", "27", "64", ["KH0", "AH0", "NH0", "WH0"]),
            ("Puerto Rico", "KP4", "202", "NA", "08", "11", ["KP4", "KP3", "WP4", "NP4"])
        ]

        var prefixMap: [String: CTYMatch] = [:]
        for def in defs {
            let match = CTYMatch(
                country: def.country,
                primaryPrefix: def.prefix,
                dxcc: def.dxcc,
                continent: def.cont,
                cqZone: def.cq,
                ituZone: def.itu
            )
            for alias in def.aliases {
                prefixMap[alias.uppercased()] = match
            }
        }
        return CTYDatabase(entityCount: defs.count, exactMatches: [:], prefixMatches: prefixMap)
    }()
}

public enum CallsignLookupParsers {
    /// Returns `true` when the callsign contains a portable/secondary-location slash (e.g. `/1`, `/P`, `/M`, `JD1/...`).
    public static func isPortableCallsign(_ callsign: String) -> Bool {
        callsign.trimmingCharacters(in: .whitespacesAndNewlines).contains("/")
    }

    // MARK: - QRZ.com XML API

    public static func parseQRZSessionResponse(_ xml: String) -> (key: String?, error: String?) {
        let scope = xmlBlock(xml, tag: "Session") ?? xml
        let key = xmlValue(scope, tag: "Key")
        let error = xmlValue(scope, tag: "Error")
        return (key, error)
    }

    public static func parseQRZCallsignXML(_ xml: String) -> (result: CallsignLookupResult?, error: String?, sessionInvalid: Bool) {
        let sessionScope = xmlBlock(xml, tag: "Session") ?? ""
        let sessionError = xmlValue(sessionScope, tag: "Error")
        let isInvalidSession = sessionError.map { err in
            let lower = err.lowercased()
            return lower.contains("session timeout") || lower.contains("invalid session key") || lower.contains("session invalid")
        } ?? false

        if isInvalidSession {
            return (nil, sessionError, true)
        }

        guard let callScope = xmlBlock(xml, tag: "Callsign") else {
            return (nil, sessionError, false)
        }

        let call = (xmlValue(callScope, tag: "call") ?? "").uppercased()
        let fname = xmlValue(callScope, tag: "fname") ?? ""
        let lname = xmlValue(callScope, tag: "name") ?? ""
        let fullName = [fname, lname].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        let addr2 = xmlValue(callScope, tag: "addr2") ?? ""
        let state = (xmlValue(callScope, tag: "state") ?? "").uppercased()
        let country = xmlValue(callScope, tag: "country") ?? ""
        let qthParts: [String] = {
            if country.lowercased().contains("united states") || country.lowercased() == "canada" {
                return [addr2, state, country].filter { !$0.isEmpty }
            }
            return [addr2, country].filter { !$0.isEmpty }
        }()

        let result = CallsignLookupResult(
            sources: ["QRZ.com"],
            callsign: call,
            name: fullName,
            qth: qthParts.joined(separator: ", "),
            gridSquare: (xmlValue(callScope, tag: "grid") ?? "").uppercased(),
            dxcc: xmlValue(callScope, tag: "dxcc") ?? "",
            country: country,
            continent: (xmlValue(callScope, tag: "cont") ?? "").uppercased(),
            cqZone: xmlValue(callScope, tag: "cqzone") ?? "",
            ituZone: xmlValue(callScope, tag: "ituzone") ?? "",
            iota: (xmlValue(callScope, tag: "iota") ?? "").uppercased(),
            state: state,
            qslVia: xmlValue(callScope, tag: "qslmgr") ?? "",
            usesLoTW: parseBoolFlag(xmlValue(callScope, tag: "lotw")),
            usesEQSL: parseBoolFlag(xmlValue(callScope, tag: "eqsl"))
        )
        return (result, sessionError, false)
    }

    // MARK: - HamQTH XML API

    public static func parseHamQTHSessionResponse(_ xml: String) -> (sessionID: String?, error: String?) {
        let scope = xmlBlock(xml, tag: "session") ?? xml
        let sid = xmlValue(scope, tag: "session_id")
        let err = xmlValue(scope, tag: "error")
        return (sid, err)
    }

    public static func parseHamQTHCallsignXML(_ xml: String) -> (result: CallsignLookupResult?, error: String?, sessionInvalid: Bool) {
        let sessionScope = xmlBlock(xml, tag: "session") ?? ""
        let error = xmlValue(sessionScope, tag: "error")
        let isInvalidSession = error.map { err in
            let lower = err.lowercased()
            return lower.contains("session does not exist") || lower.contains("session expired")
        } ?? false

        if isInvalidSession {
            return (nil, error, true)
        }

        guard let searchScope = xmlBlock(xml, tag: "search") else {
            return (nil, error, false)
        }

        let call = (xmlValue(searchScope, tag: "callsign") ?? "").uppercased()
        let nick = xmlValue(searchScope, tag: "nick") ?? ""
        let adrName = xmlValue(searchScope, tag: "adr_name") ?? ""
        let displayName = !nick.isEmpty ? nick : adrName

        let rawQTH = xmlValue(searchScope, tag: "qth") ?? ""
        let adrCity = xmlValue(searchScope, tag: "adr_city") ?? ""
        let country = xmlValue(searchScope, tag: "country") ?? ""
        let cityOrQTH = !rawQTH.isEmpty ? rawQTH : adrCity
        let qth = [cityOrQTH, country].filter { !$0.isEmpty }.joined(separator: ", ")

        let result = CallsignLookupResult(
            sources: ["HamQTH"],
            callsign: call,
            name: displayName,
            qth: qth,
            gridSquare: (xmlValue(searchScope, tag: "grid") ?? "").uppercased(),
            dxcc: xmlValue(searchScope, tag: "adif") ?? "",
            country: country,
            continent: (xmlValue(searchScope, tag: "continent") ?? "").uppercased(),
            cqZone: xmlValue(searchScope, tag: "cq") ?? "",
            ituZone: xmlValue(searchScope, tag: "itu") ?? "",
            iota: (xmlValue(searchScope, tag: "iota") ?? "").uppercased(),
            state: (xmlValue(searchScope, tag: "us_state") ?? "").uppercased(),
            qslVia: xmlValue(searchScope, tag: "qsl_via") ?? "",
            usesLoTW: parseBoolFlag(xmlValue(searchScope, tag: "lotw")),
            usesEQSL: parseBoolFlag(xmlValue(searchScope, tag: "eqsl"))
        )
        return (result, error, false)
    }

    // MARK: - MIC Japan (総務省 無線局等情報検索 Web-API)

    public static func parseMICJapanJSON(
        _ data: Data,
        requestedCallsign: String,
        overrides: [JCCJCGOverride] = []
    ) -> CallsignLookupResult? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return nil
        }

        let entries: [[String: Any]]
        if let array = root["musen"] as? [[String: Any]] {
            entries = array
        } else if let single = root["musen"] as? [String: Any] {
            entries = [single]
        } else {
            return nil
        }
        guard !entries.isEmpty else { return nil }

        let base = RadioHelpers.baseCallsign(requestedCallsign).uppercased()
        let chosen = entries.first(where: { entry in
            let listInfo = entry["listInfo"] as? [String: Any]
            let detailInfo = entry["detailInfo"] as? [String: Any]
            let name = ((listInfo?["name"] as? String) ?? (detailInfo?["name"] as? String) ?? "").uppercased()
            return !base.isEmpty && name.contains(base)
        }) ?? entries[0]

        let listInfo = chosen["listInfo"] as? [String: Any]
        let detailInfo = chosen["detailInfo"] as? [String: Any]

        // Note: MIC's official JSON contains the typo `radioEuipmentLocation`
        let rawLocation = firstNonEmpty([
            detailInfo?["radioEuipmentLocation"] as? String,
            detailInfo?["radioEquipmentLocation"] as? String,
            listInfo?["tdfkCd"] as? String,
            detailInfo?["address"] as? String
        ])

        let cleanedQTH = cleanMICLocationText(rawLocation)
        let jccJcg = resolveJCCJCGFromJapaneseLocation(cleanedQTH, overrides: overrides) ?? ""

        // Extract club station name (skip empty or generic personal labels)
        let rawName = firstNonEmpty([
            detailInfo?["name"] as? String,
            listInfo?["name"] as? String
        ])
        let clubName: String
        if !rawName.isEmpty && !rawName.contains("個人") && rawName.uppercased() != base {
            clubName = rawName
        } else {
            clubName = ""
        }

        var noteParts: [String] = []
        if !rawLocation.isEmpty { noteParts.append(rawLocation) }
        if let spec = detailInfo?["radioSpec1"] as? String, !spec.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            noteParts.append(spec.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let date = listInfo?["licenseDate"] as? String, !date.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            noteParts.append("免許日:\(date)")
        }

        return CallsignLookupResult(
            sources: ["総務省API"],
            callsign: requestedCallsign.uppercased(),
            name: clubName,
            qth: cleanedQTH,
            jccJcg: jccJcg,
            dxcc: "339",
            country: "Japan",
            continent: "AS",
            cqZone: "25",
            ituZone: "45",
            licenseNote: noteParts.joined(separator: " / ")
        )
    }

    // MARK: - LoTW / eQSL Membership Lists

    public static func parseLoTWUserActivityCSV(_ text: String) -> [String: String] {
        var map: [String: String] = [:]
        let lines = text.split(omittingEmptySubsequences: true, whereSeparator: \.isNewline)
        map.reserveCapacity(min(lines.count, 250_000))

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("#") else { continue }
            let parts = trimmed.split(separator: ",", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count >= 2 else { continue }
            let call = parts[0].trimmingCharacters(in: .whitespaces).uppercased()
            guard !call.isEmpty, call != "CALLSIGN", !call.contains(" ") else { continue }
            let dateRaw = parts[1].trimmingCharacters(in: .whitespaces)
            let dateOnly = String(dateRaw.prefix(10))
            guard dateOnly.count >= 7, dateOnly.first?.isASCII == true, dateOnly.first?.isNumber == true else { continue }
            map[call] = dateOnly
        }
        return map
    }

    public static func parseEQSLAGMemberList(_ text: String) -> Set<String> {
        var set: Set<String> = []
        let lines = text.split(omittingEmptySubsequences: true, whereSeparator: \.isNewline)
        set.reserveCapacity(min(lines.count, 200_000))

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("#") else { continue }
            let token = trimmed.split(separator: ",", maxSplits: 1).first.map(String.init) ?? trimmed
            let call = token.trimmingCharacters(in: .whitespaces).uppercased()
            guard call.count >= 3,
                  call != "CALLSIGN",
                  !call.contains(" "),
                  call.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "/") }) else {
                continue
            }
            set.insert(call)
        }
        return set
    }

    // MARK: - cty.dat (DXCC Prefix Dictionary)

    public static func parseCTYDat(_ text: String) -> CTYDatabase {
        var exactMap: [String: CTYMatch] = [:]
        var prefixMap: [String: CTYMatch] = [:]
        var entityCount = 0

        let lines = text.split(omittingEmptySubsequences: true, whereSeparator: \.isNewline)
        var currentHeader: (country: String, cq: String, itu: String, cont: String, primary: String)?
        var aliasBuffer = ""

        func flushCurrent() {
            guard let h = currentHeader else { return }
            let dxcc = CTYDatabase.dxccCodeByPrimaryPrefix[h.primary.uppercased()] ?? ""
            let baseMatch = CTYMatch(
                country: h.country,
                primaryPrefix: h.primary,
                dxcc: dxcc,
                continent: h.cont,
                cqZone: h.cq,
                ituZone: h.itu
            )
            let cleanedBuffer = aliasBuffer.replacingOccurrences(of: ";", with: "")
            for rawToken in cleanedBuffer.split(separator: ",") {
                var token = rawToken.trimmingCharacters(in: .whitespaces)
                guard !token.isEmpty else { continue }

                var cq = h.cq
                var itu = h.itu
                var cont = h.cont

                if let v = extractDelimitedValue(&token, open: "(", close: ")") { cq = v }
                if let v = extractDelimitedValue(&token, open: "[", close: "]") { itu = v }
                if let v = extractDelimitedValue(&token, open: "{", close: "}") { cont = v.uppercased() }
                _ = extractDelimitedValue(&token, open: "<", close: ">")
                _ = extractDelimitedValue(&token, open: "~", close: "~")

                token = token.trimmingCharacters(in: .whitespaces).uppercased()
                guard !token.isEmpty else { continue }

                let match = (cq == h.cq && itu == h.itu && cont == h.cont)
                    ? baseMatch
                    : CTYMatch(country: h.country, primaryPrefix: h.primary, dxcc: dxcc, continent: cont, cqZone: cq, ituZone: itu)

                if token.hasPrefix("=") {
                    let exact = String(token.dropFirst())
                    if !exact.isEmpty { exactMap[exact] = match }
                } else {
                    prefixMap[token] = match
                }
            }
            entityCount += 1
            currentHeader = nil
            aliasBuffer = ""
        }

        for rawLine in lines {
            let line = String(rawLine)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }

            // Header lines start at column 0 and have >= 8 colon-separated fields
            let isIndented = line.first == " " || line.first == "\t"
            if !isIndented && line.contains(":") {
                let parts = line.split(separator: ":", omittingEmptySubsequences: false)
                if parts.count >= 8 {
                    flushCurrent()
                    let country = parts[0].trimmingCharacters(in: .whitespaces)
                    let cq = normalizeZone(parts[1].trimmingCharacters(in: .whitespaces))
                    let itu = normalizeZone(parts[2].trimmingCharacters(in: .whitespaces))
                    let cont = parts[3].trimmingCharacters(in: .whitespaces).uppercased()
                    let primary = parts[7].trimmingCharacters(in: .whitespaces).uppercased().replacingOccurrences(of: "*", with: "")
                    currentHeader = (country, cq, itu, cont, primary)
                    if parts.count > 8 {
                        aliasBuffer = parts[8...].joined(separator: ":")
                        if line.contains(";") {
                            flushCurrent()
                        }
                    }
                    continue
                }
            }

            if currentHeader != nil {
                aliasBuffer += (aliasBuffer.isEmpty ? "" : ",") + trimmed
                if trimmed.contains(";") {
                    flushCurrent()
                }
            }
        }
        flushCurrent()

        return CTYDatabase(entityCount: entityCount, exactMatches: exactMap, prefixMatches: prefixMap)
    }

    public static func lookupCTY(callsign: String, database: CTYDatabase) -> CTYMatch? {
        let full = callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard full.count >= 2 else { return nil }
        let base = RadioHelpers.baseCallsign(full).uppercased()

        if let exact = database.exactMatches[full] ?? database.exactMatches[base] {
            return exact
        }

        // Handle leading slash prefix like "KH6/JA1..."
        if full.contains("/") {
            let parts = full.split(separator: "/").map(String.init)
            if parts.count >= 2 && parts[0].count <= 4 && parts[1].count >= 3 {
                if let match = longestPrefixMatch(parts[0], in: database) {
                    return match
                }
            }
        }

        return longestPrefixMatch(base, in: database)
    }

    private static func longestPrefixMatch(_ target: String, in database: CTYDatabase) -> CTYMatch? {
        let maxLen = min(target.count, database.maxPrefixLength)
        guard maxLen >= 1 else { return nil }
        for len in stride(from: maxLen, through: 1, by: -1) {
            let prefix = String(target.prefix(len))
            if let match = database.prefixMatches[prefix] {
                return match
            }
        }
        return nil
    }

    // MARK: - Helpers

    private static func xmlBlock(_ xml: String, tag: String) -> String? {
        let pattern = "<\(NSRegularExpression.escapedPattern(for: tag))(?:\\s[^>]*)?>(.*?)</\(NSRegularExpression.escapedPattern(for: tag))>"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]),
              let match = regex.firstMatch(in: xml, range: NSRange(xml.startIndex..., in: xml)),
              let range = Range(match.range(at: 1), in: xml) else {
            return nil
        }
        return String(xml[range])
    }

    private static func xmlValue(_ xml: String, tag: String) -> String? {
        guard var raw = xmlBlock(xml, tag: tag) else { return nil }
        raw = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.hasPrefix("<![CDATA["), raw.hasSuffix("]]>") {
            raw = String(raw.dropFirst(9).dropLast(3))
        }
        let unescaped = raw
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&apos;", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return unescaped.isEmpty ? nil : unescaped
    }

    private static func parseBoolFlag(_ raw: String?) -> Bool? {
        guard let raw else { return nil }
        let upper = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if upper == "1" || upper == "Y" || upper == "YES" || upper == "TRUE" { return true }
        if upper == "0" || upper == "N" || upper == "NO" || upper == "FALSE" { return false }
        return nil
    }

    private static func firstNonEmpty(_ candidates: [String?]) -> String {
        for c in candidates {
            if let t = c?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty {
                return t
            }
        }
        return ""
    }

    private static func cleanMICLocationText(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return "" }
        // Strip leading postal code or spaces
        if let postalRange = text.range(of: #"^〒?\d{3}-?\d{4}\s*"#, options: .regularExpression) {
            text.removeSubrange(postalRange)
        }
        // Keep up to prefecture + county/city/ward/town/village (drop trailing street numbers)
        if let match = text.range(
            of: #"^(北海道|東京都|京都府|大阪府|.{2,3}県)([^郡市区町村]{1,10}郡)?([^市区町村]{1,10}(市|区|町|村))([^区町村]{1,10}(区|町|村))?"#,
            options: .regularExpression
        ) {
            return String(text[match])
        }
        return text
    }

    private static func resolveJCCJCGFromJapaneseLocation(_ location: String, overrides: [JCCJCGOverride]) -> String? {
        guard !location.isEmpty else { return nil }
        var pref = ""
        var rest = location
        for p in JCCJCGResolver.allPrefectures {
            if location.hasPrefix(p.fullName) {
                pref = p.fullName
                rest = String(location.dropFirst(p.fullName.count))
                break
            }
        }
        guard !pref.isEmpty else { return nil }

        var subAdmin: String?
        if let gunIdx = rest.firstIndex(of: "郡") {
            subAdmin = String(rest[...gunIdx])
            rest = String(rest[rest.index(after: gunIdx)...])
        }

        // Designated city + ward (e.g., 横浜市港北区)
        if let cityIdx = rest.firstIndex(of: "市") {
            let city = String(rest[...cityIdx])
            let afterCity = String(rest[rest.index(after: cityIdx)...])
            let subLoc: String? = afterCity.contains("区") ? afterCity : nil
            return JCCJCGResolver.resolve(
                prefecture: pref,
                locality: city,
                subAdministrativeArea: subAdmin,
                subLocality: subLoc,
                overrides: overrides
            )
        }

        // Tokyo 23 special ward or town/village
        return JCCJCGResolver.resolve(
            prefecture: pref,
            locality: rest.isEmpty ? nil : rest,
            subAdministrativeArea: subAdmin,
            subLocality: nil,
            overrides: overrides
        )
    }

    private static func extractDelimitedValue(_ text: inout String, open: Character, close: Character) -> String? {
        guard let start = text.firstIndex(of: open),
              let end = text[text.index(after: start)...].firstIndex(of: close) else {
            return nil
        }
        let value = String(text[text.index(after: start)..<end]).trimmingCharacters(in: .whitespaces)
        text.removeSubrange(start...end)
        return value.isEmpty ? nil : value
    }

    private static func normalizeZone(_ raw: String) -> String {
        guard let num = Int(raw) else { return raw }
        return String(format: "%02d", num)
    }
}
