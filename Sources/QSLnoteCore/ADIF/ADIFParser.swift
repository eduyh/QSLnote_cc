import Foundation

public struct ADIFParseResult: Sendable {
    public let records: [QSORecord]
    public let headerFields: [String: String]
    public let encodingUsed: String
    public let warnings: [String]

    public init(records: [QSORecord], headerFields: [String: String], encodingUsed: String, warnings: [String]) {
        self.records = records
        self.headerFields = headerFields
        self.encodingUsed = encodingUsed
        self.warnings = warnings
    }
}

public enum ADIFParser {
    private static let knownKeys: Set<String> = [
        "CALL", "QSO_DATE", "TIME_ON", "QSO_DATE_OFF", "TIME_OFF",
        "FREQ", "BAND", "MODE", "SUBMODE", "RST_SENT", "RST_RCVD",
        "TX_PWR", "NAME", "QTH", "GRIDSQUARE", "CNTY", "APP_HAMLOG_JCC",
        "RIG", "MY_RIG", "MY_ANTENNA", "MY_CITY", "MY_CNTY", "APP_HAMLOG_MY_JCC",
        "MY_GRIDSQUARE", "STATION_CALLSIGN",
        "POTA_REF", "MY_POTA_REF", "SIG", "SIG_INFO", "MY_SIG", "MY_SIG_INFO",
        "SOTA_REF", "MY_SOTA_REF", "CONTEST_ID", "STX_STRING", "SRX_STRING", "STX", "SRX",
        "DXCC", "COUNTRY", "CONT", "ITUZ", "CQZ", "IOTA", "STATE", "SAT_NAME",
        "APP_QSLNOTE_AWARD", "APP_HAMLOGMAC_AWARD",
        "QSL_VIA", "QSLMSG", "COMMENT", "NOTES",
        "APP_QSLNOTE_SOURCE", "APP_HAMLOGMAC_SOURCE",
        "QSL_SENT", "QSLSDATE", "QSL_RCVD", "QSLRDATE", "QSL_SENT_VIA",
        "EQSL_QSL_SENT", "EQSL_QSLSDATE", "EQSL_QSL_RCVD", "EQSL_QSLRDATE",
        "LOTW_QSL_SENT", "LOTW_QSLSDATE", "LOTW_QSL_RCVD", "LOTW_QSLRDATE",
        "APP_QSLNOTE_ELQSL_SENT", "APP_QSLNOTE_ELQSL_SDATE",
        "APP_QSLNOTE_ELQSL_RCVD", "APP_QSLNOTE_ELQSL_RDATE",
        "APP_HAMLOGMAC_ELQSL_SENT", "APP_HAMLOGMAC_ELQSL_SDATE",
        "APP_HAMLOGMAC_ELQSL_RCVD", "APP_HAMLOGMAC_ELQSL_RDATE"
    ]

    public static func parse(data: Data) -> ADIFParseResult {
        if let utf8 = String(data: data, encoding: .utf8) {
            return parse(string: utf8, encodingName: "UTF-8")
        }
        if let sjis = String(data: data, encoding: .shiftJIS) {
            return parse(string: sjis, encodingName: "Shift-JIS", isLegacyShiftJIS: true)
        }
        let latin = String(decoding: data, as: UTF8.self)
        return parse(string: latin, encodingName: "UTF-8 (lossy)")
    }

    public static func parse(url: URL) throws -> ADIFParseResult {
        let data = try Data(contentsOf: url)
        return parse(data: data)
    }

    public static func parse(string rawInput: String, encodingName: String = "UTF-8", isLegacyShiftJIS: Bool = false) -> ADIFParseResult {
        var input = rawInput
        if input.hasPrefix("\u{FEFF}") {
            input.removeFirst()
        }

        let utf8Bytes = Array(input.utf8)
        let tokens = tokenizeHybrid(text: input, utf8Bytes: utf8Bytes, isLegacyShiftJIS: isLegacyShiftJIS)

        var headerFields: [String: String] = [:]
        var records: [QSORecord] = []
        var warnings: [String] = []

        var inHeader = false
        // Determine if <EOH> appears before first <EOR>
        for token in tokens {
            switch token {
            case .eoh:
                inHeader = true
                break
            case .eor:
                break
            case .field:
                continue
            }
            break
        }
        if tokens.contains(where: { if case .eoh = $0 { return true }; return false }) {
            inHeader = true
        }

        var currentFields: [String: String] = [:]
        for token in tokens {
            switch token {
            case .eoh:
                if inHeader {
                    headerFields = currentFields
                    currentFields = [:]
                    inHeader = false
                }
            case .eor:
                if !inHeader && !currentFields.isEmpty {
                    if let record = buildRecord(from: currentFields, headerFields: headerFields) {
                        records.append(record)
                    } else {
                        warnings.append("CALLまたはQSO_DATEが不足しているレコードをスキップしました。")
                    }
                    currentFields = [:]
                }
            case .field(let name, let value):
                currentFields[name] = value
            }
        }

        // Flush trailing record if EOF without <EOR>
        if !inHeader && !currentFields.isEmpty && currentFields["CALL"] != nil {
            if let record = buildRecord(from: currentFields, headerFields: headerFields) {
                records.append(record)
            }
        }

        return ADIFParseResult(
            records: records,
            headerFields: headerFields,
            encodingUsed: encodingName,
            warnings: warnings
        )
    }

    private enum Token {
        case eoh
        case eor
        case field(name: String, value: String)
    }

    /// Hybrid ADIF tokenizer: accepts both ADIF character-length semantics and UTF-8 byte-length semantics
    /// (common in Japanese log software such as Turbo HAMLOG exports and mobile apps).
    private static func tokenizeHybrid(text: String, utf8Bytes: [UInt8], isLegacyShiftJIS: Bool) -> [Token] {
        var tokens: [Token] = []
        let count = utf8Bytes.count
        var i = 0

        while i < count {
            // Find next '<'
            guard utf8Bytes[i] == 0x3C else {
                i += 1
                continue
            }
            // Find matching '>'
            var close = i + 1
            while close < count && utf8Bytes[close] != 0x3E {
                close += 1
            }
            guard close < count else { break }

            let headerSlice = utf8Bytes[(i + 1)..<close]
            guard let tagContent = String(bytes: headerSlice, encoding: .utf8) else {
                i = close + 1
                continue
            }

            let trimmed = tagContent.trimmingCharacters(in: .whitespacesAndNewlines)
            let upper = trimmed.uppercased()
            if upper == "EOH" {
                tokens.append(.eoh)
                i = close + 1
                continue
            }
            if upper == "EOR" {
                tokens.append(.eor)
                i = close + 1
                continue
            }

            let parts = trimmed.split(separator: ":", omittingEmptySubsequences: false)
            guard parts.count >= 2, let length = Int(parts[1].trimmingCharacters(in: .whitespaces)) else {
                i = close + 1
                continue
            }

            let fieldName = parts[0].trimmingCharacters(in: .whitespaces).uppercased()
            let valueStartByte = close + 1
            guard length >= 0, valueStartByte <= count else {
                i = close + 1
                continue
            }

            let (value, nextByte) = readFieldValue(
                utf8Bytes: utf8Bytes,
                startByte: valueStartByte,
                declaredLength: length,
                isLegacyShiftJIS: isLegacyShiftJIS
            )
            tokens.append(.field(name: fieldName, value: value))
            i = nextByte
        }

        return tokens
    }

    private static func readFieldValue(
        utf8Bytes: [UInt8],
        startByte: Int,
        declaredLength: Int,
        isLegacyShiftJIS: Bool
    ) -> (value: String, nextByteIndex: Int) {
        let count = utf8Bytes.count
        if declaredLength == 0 {
            return ("", startByte)
        }

        // Candidate 1: exact UTF-8 byte length
        let byteEnd = min(count, startByte + declaredLength)
        let byteAligned = isValidNextBoundary(utf8Bytes: utf8Bytes, index: byteEnd)

        // Candidate 2: exact Unicode character (scalar) length
        let charEnd = advanceCharacters(in: utf8Bytes, from: startByte, characterCount: declaredLength)
        let charAligned = charEnd.map { isValidNextBoundary(utf8Bytes: utf8Bytes, index: $0) } ?? false

        // Candidate 3: Shift-JIS byte length (Turbo HAMLOG & legacy Japanese ADIF files)
        if isLegacyShiftJIS,
           let sjisEnd = advanceShiftJISBytes(in: utf8Bytes, from: startByte, targetBytes: declaredLength),
           isValidNextBoundary(utf8Bytes: utf8Bytes, index: sjisEnd) {
            let value = String(decoding: utf8Bytes[startByte..<sjisEnd], as: UTF8.self)
            return (value, sjisEnd)
        }

        if let cEnd = charEnd, cEnd != byteEnd {
            if charAligned && !byteAligned {
                let value = String(decoding: utf8Bytes[startByte..<cEnd], as: UTF8.self)
                return (value, cEnd)
            }
            if byteAligned && !charAligned {
                let value = String(decoding: utf8Bytes[startByte..<byteEnd], as: UTF8.self)
                return (value, byteEnd)
            }
            // Prefer valid UTF-8 character decoding if byteEnd splits a multi-byte sequence
            if String(bytes: utf8Bytes[startByte..<byteEnd], encoding: .utf8) == nil {
                let value = String(decoding: utf8Bytes[startByte..<cEnd], as: UTF8.self)
                return (value, cEnd)
            }
            // Prefer character count (ADIF spec for UTF-8) if both align
            let value = String(decoding: utf8Bytes[startByte..<cEnd], as: UTF8.self)
            return (value, cEnd)
        }

        let end = min(count, max(startByte, byteEnd))
        let value = String(decoding: utf8Bytes[startByte..<end], as: UTF8.self)
        return (value, end)
    }

    private static func advanceShiftJISBytes(
        in utf8Bytes: [UInt8],
        from startByte: Int,
        targetBytes: Int
    ) -> Int? {
        var idx = startByte
        var remaining = targetBytes
        let count = utf8Bytes.count

        while remaining > 0 {
            guard idx < count else { return nil }
            let lead = utf8Bytes[idx]
            let step: Int
            if lead < 0x80 {
                step = 1
            } else if lead & 0xE0 == 0xC0 {
                step = 2
            } else if lead & 0xF0 == 0xE0 {
                step = 3
            } else if lead & 0xF8 == 0xF0 {
                step = 4
            } else {
                return nil
            }
            guard idx + step <= count else { return nil }
            let charStr = String(decoding: utf8Bytes[idx..<(idx + step)], as: UTF8.self)
            let sjisLen = charStr.data(using: .shiftJIS)?.count ?? 1
            guard sjisLen <= remaining else { return nil }
            remaining -= sjisLen
            idx += step
        }
        return idx
    }

    private static func advanceCharacters(
        in utf8Bytes: [UInt8],
        from startByte: Int,
        characterCount: Int
    ) -> Int? {
        var idx = startByte
        var remaining = characterCount
        let count = utf8Bytes.count

        while remaining > 0 {
            guard idx < count else { return nil }
            let lead = utf8Bytes[idx]
            let step: Int
            if lead < 0x80 {
                step = 1
            } else if lead & 0xE0 == 0xC0 {
                step = 2
            } else if lead & 0xF0 == 0xE0 {
                step = 3
            } else if lead & 0xF8 == 0xF0 {
                step = 4
            } else {
                return nil
            }
            guard idx + step <= count else { return nil }
            idx += step
            remaining -= 1
        }
        return idx
    }

    private static func isValidNextBoundary(utf8Bytes: [UInt8], index: Int) -> Bool {
        var i = index
        while i < utf8Bytes.count {
            let b = utf8Bytes[i]
            if b == 0x20 || b == 0x09 || b == 0x0D || b == 0x0A {
                i += 1
                continue
            }
            return b == 0x3C // '<'
        }
        return true // EOF
    }

    private static func buildRecord(
        from fields: [String: String],
        headerFields: [String: String]
    ) -> QSORecord? {
        guard let call = fields["CALL"]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !call.isEmpty else {
            return nil
        }

        let dateStr = fields["QSO_DATE"] ?? ""
        let timeStr = fields["TIME_ON"] ?? "000000"
        guard let qsoDate = RadioHelpers.parseADIFDateUTC(dateStr, timeStr: timeStr) else {
            return nil
        }

        let endDate: Date? = {
            let dOff = fields["QSO_DATE_OFF"] ?? dateStr
            guard let tOff = fields["TIME_OFF"], !tOff.isEmpty else { return nil }
            return RadioHelpers.parseADIFDateUTC(dOff, timeStr: tOff)
        }()

        let freq = fields["FREQ"].flatMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        let rawBand = fields["BAND"]?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        let band = !rawBand.isEmpty ? rawBand : (freq.flatMap { RadioHelpers.band(forFrequencyMHz: $0) } ?? "")

        var mode = fields["MODE"]?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? "SSB"
        var submode = fields["SUBMODE"]?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? ""
        if mode == "FT4" && submode.isEmpty {
            mode = "MFSK"
            submode = "FT4"
        }

        let rstSent = fields["RST_SENT"] ?? RadioHelpers.defaultRST(forMode: submode.isEmpty ? mode : submode)
        let rstRcvd = fields["RST_RCVD"] ?? RadioHelpers.defaultRST(forMode: submode.isEmpty ? mode : submode)
        let power = fields["TX_PWR"].flatMap { Double($0.trimmingCharacters(in: .whitespaces)) }

        let paperSentStatus = QSLSendStatus.fromADIF(fields["QSL_SENT"])
        let paperRcvdStatus = QSLReceiveStatus.fromADIF(fields["QSL_RCVD"])
        let eqslSentStatus = QSLSendStatus.fromADIF(fields["EQSL_QSL_SENT"])
        let eqslRcvdStatus = QSLReceiveStatus.fromADIF(fields["EQSL_QSL_RCVD"])
        let lotwSentStatus = QSLSendStatus.fromADIF(fields["LOTW_QSL_SENT"])
        let lotwRcvdStatus = QSLReceiveStatus.fromADIF(fields["LOTW_QSL_RCVD"])
        let customSentStatus = QSLSendStatus.fromADIF(fields["APP_QSLNOTE_ELQSL_SENT"] ?? fields["APP_HAMLOGMAC_ELQSL_SENT"])
        let customRcvdStatus = QSLReceiveStatus.fromADIF(fields["APP_QSLNOTE_ELQSL_RCVD"] ?? fields["APP_HAMLOGMAC_ELQSL_RCVD"])

        let jcc = fields["APP_HAMLOG_JCC"] ?? fields["CNTY"] ?? ""
        let myJcc = fields["APP_HAMLOG_MY_JCC"] ?? fields["MY_CNTY"] ?? ""
        let theirPota: String = {
            if let p = fields["POTA_REF"], !p.isEmpty { return p }
            if fields["SIG"]?.uppercased() == "POTA", let info = fields["SIG_INFO"] { return info }
            return ""
        }()
        let myPota: String = {
            if let p = fields["MY_POTA_REF"], !p.isEmpty { return p }
            if fields["MY_SIG"]?.uppercased() == "POTA", let info = fields["MY_SIG_INFO"] { return info }
            return ""
        }()
        let otherAward: String = {
            if let a = fields["APP_QSLNOTE_AWARD"], !a.isEmpty { return a }
            if let a = fields["APP_HAMLOGMAC_AWARD"], !a.isEmpty { return a }
            let sig = fields["SIG"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let info = fields["SIG_INFO"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if sig.uppercased() != "POTA" && !info.isEmpty {
                return (sig.isEmpty || sig.uppercased() == "AWARD") ? info : "\(sig) \(info)"
            }
            return ""
        }()
        let remarks = fields["COMMENT"] ?? fields["NOTES"] ?? ""
        let source = fields["APP_QSLNOTE_SOURCE"] ?? fields["APP_HAMLOGMAC_SOURCE"] ?? headerFields["PROGRAMID"] ?? "ADIF Import"

        var extra: [String: String] = [:]
        for (k, v) in fields where !knownKeys.contains(k) {
            extra[k] = v
        }

        return QSORecord(
            callsign: call,
            qsoDateTime: qsoDate,
            qsoEndDateTime: endDate,
            frequencyMHz: freq,
            band: band,
            mode: mode,
            submode: submode,
            rstSent: rstSent,
            rstRcvd: rstRcvd,
            txPowerWatts: power,
            operatorName: fields["NAME"] ?? "",
            qth: fields["QTH"] ?? "",
            gridSquare: fields["GRIDSQUARE"] ?? "",
            jccJcg: jcc,
            myRig: fields["MY_RIG"] ?? "",
            myAntenna: fields["MY_ANTENNA"] ?? "",
            myQth: fields["MY_CITY"] ?? "",
            myJccJcg: myJcc,
            myGridSquare: fields["MY_GRIDSQUARE"] ?? "",
            myCallsign: fields["STATION_CALLSIGN"] ?? "",
            myPotaRef: myPota,
            theirPotaRef: theirPota,
            theirRig: fields["RIG"] ?? "",
            sotaRef: fields["SOTA_REF"] ?? "",
            mySotaRef: fields["MY_SOTA_REF"] ?? "",
            contestId: fields["CONTEST_ID"] ?? "",
            stxString: fields["STX_STRING"] ?? fields["STX"] ?? "",
            srxString: fields["SRX_STRING"] ?? fields["SRX"] ?? "",
            dxcc: fields["DXCC"] ?? "",
            country: fields["COUNTRY"] ?? "",
            continent: fields["CONT"] ?? "",
            ituZone: fields["ITUZ"] ?? "",
            cqZone: fields["CQZ"] ?? "",
            iota: fields["IOTA"] ?? "",
            state: fields["STATE"] ?? "",
            satName: fields["SAT_NAME"] ?? "",
            otherAward: otherAward,
            qslVia: fields["QSL_VIA"] ?? "",
            qslMessage: fields["QSLMSG"] ?? "",
            remarks: remarks,
            sourceApp: source,
            paperQslQueued: paperSentStatus == .queued,
            paperQslSent: paperSentStatus == .sent,
            paperQslSentDate: fields["QSLSDATE"].flatMap { RadioHelpers.parseADIFDateUTC($0) },
            paperQslRcvdPending: paperRcvdStatus == .pending,
            paperQslRcvd: paperRcvdStatus == .received,
            paperQslRcvdDate: fields["QSLRDATE"].flatMap { RadioHelpers.parseADIFDateUTC($0) },
            paperQslMethod: fields["QSL_SENT_VIA"].map { PaperQSLMethod.fromADIF($0) } ?? (paperSentStatus == .none ? .none : .bureau),
            eqslQueued: eqslSentStatus == .queued,
            eqslSent: eqslSentStatus == .sent,
            eqslSentDate: fields["EQSL_QSLSDATE"].flatMap { RadioHelpers.parseADIFDateUTC($0) },
            eqslRcvdPending: eqslRcvdStatus == .pending,
            eqslRcvd: eqslRcvdStatus == .received,
            eqslRcvdDate: fields["EQSL_QSLRDATE"].flatMap { RadioHelpers.parseADIFDateUTC($0) },
            lotwQueued: lotwSentStatus == .queued,
            lotwSent: lotwSentStatus == .sent,
            lotwSentDate: fields["LOTW_QSLSDATE"].flatMap { RadioHelpers.parseADIFDateUTC($0) },
            lotwRcvdPending: lotwRcvdStatus == .pending,
            lotwRcvd: lotwRcvdStatus == .received,
            lotwRcvdDate: fields["LOTW_QSLRDATE"].flatMap { RadioHelpers.parseADIFDateUTC($0) },
            customEqslQueued: customSentStatus == .queued,
            customEqslSent: customSentStatus == .sent,
            customEqslSentDate: (fields["APP_QSLNOTE_ELQSL_SDATE"] ?? fields["APP_HAMLOGMAC_ELQSL_SDATE"]).flatMap { RadioHelpers.parseADIFDateUTC($0) },
            customEqslRcvdPending: customRcvdStatus == .pending,
            customEqslRcvd: customRcvdStatus == .received,
            customEqslRcvdDate: (fields["APP_QSLNOTE_ELQSL_RDATE"] ?? fields["APP_HAMLOGMAC_ELQSL_RDATE"]).flatMap { RadioHelpers.parseADIFDateUTC($0) },
            extraAdifFields: extra
        )
    }

    private static func parseYesFlag(_ raw: String?) -> Bool {
        guard let v = raw?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() else {
            return false
        }
        return v == "Y" || v == "V"
    }
}
