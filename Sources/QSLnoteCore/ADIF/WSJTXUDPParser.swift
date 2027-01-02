import Foundation

public struct WSJTXStatusInfo: Equatable, Sendable {
    public let clientId: String
    public let dialFrequencyHz: UInt64
    public let mode: String
    public let dxCall: String
    public let dxGrid: String
    public let deCall: String
    public let deGrid: String
    public let transmitting: Bool
    public let decoding: Bool

    public var frequencyMHz: Double {
        Double(dialFrequencyHz) / 1_000_000.0
    }

    public init(
        clientId: String,
        dialFrequencyHz: UInt64,
        mode: String,
        dxCall: String,
        dxGrid: String,
        deCall: String,
        deGrid: String,
        transmitting: Bool,
        decoding: Bool
    ) {
        self.clientId = clientId
        self.dialFrequencyHz = dialFrequencyHz
        self.mode = mode
        self.dxCall = dxCall
        self.dxGrid = dxGrid
        self.deCall = deCall
        self.deGrid = deGrid
        self.transmitting = transmitting
        self.decoding = decoding
    }
}

public enum WSJTXMessage: Equatable, Sendable {
    case heartbeat(clientId: String, version: String)
    case status(WSJTXStatusInfo)
    case qsoLogged(clientId: String, record: QSORecord)
    case loggedADIF(clientId: String, records: [QSORecord])
    case other(type: UInt32, clientId: String)
}

/// Pure-Foundation decoder for the WSJT-X / JTDX binary UDP protocol (Qt QDataStream big-endian)
/// as well as raw plain-text ADIF UDP datagrams.
public enum WSJTXUDPParser {
    public static let magicNumber: UInt32 = 0xadbccbda

    public static func parse(
        datagram data: Data,
        bands: [RadioHelpers.BandDefinition] = RadioHelpers.bands
    ) -> WSJTXMessage? {
        if data.count >= 12 {
            var reader = QDataStreamReader(data: data)
            if let magic = reader.readUInt32(), magic == magicNumber {
                guard let _ = reader.readUInt32(), // schema version
                      let type = reader.readUInt32(),
                      let clientId = reader.readUTF8String() else {
                    return nil
                }
                return parseBinaryMessage(type: type, clientId: clientId, reader: &reader, bands: bands)
            }
        }

        // Plain-text ADIF UDP fallback
        if let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .shiftJIS) {
            let lower = text.lowercased()
            if lower.contains("<eor>") || lower.contains("<call:") {
                let parsed = ADIFParser.parse(string: text)
                if !parsed.records.isEmpty {
                    let stamped = parsed.records.map { rec -> QSORecord in
                        var r = rec
                        if r.sourceApp.isEmpty || r.sourceApp == "QSLnote" {
                            r.sourceApp = "UDP-ADIF"
                        }
                        return r
                    }
                    return .loggedADIF(clientId: "UDP-ADIF", records: stamped)
                }
            }
        }
        return nil
    }

    private static func parseBinaryMessage(
        type: UInt32,
        clientId: String,
        reader: inout QDataStreamReader,
        bands: [RadioHelpers.BandDefinition]
    ) -> WSJTXMessage? {
        switch type {
        case 0: // Heartbeat
            _ = reader.readUInt32() // maxSchema
            let version = reader.readUTF8String() ?? ""
            _ = reader.readUTF8String() // revision
            return .heartbeat(clientId: clientId, version: version)

        case 1: // Status
            guard let dialFreq = reader.readUInt64(),
                  let mode = reader.readUTF8String(),
                  let dxCall = reader.readUTF8String(),
                  let _ = reader.readUTF8String(), // report
                  let _ = reader.readUTF8String(), // txMode
                  let _ = reader.readBool(),       // txEnabled
                  let transmitting = reader.readBool(),
                  let decoding = reader.readBool() else {
                return nil
            }
            _ = reader.readUInt32() // rxDF
            _ = reader.readUInt32() // txDF
            let deCall = reader.readUTF8String() ?? ""
            let deGrid = reader.readUTF8String() ?? ""
            let dxGrid = reader.readUTF8String() ?? ""
            return .status(WSJTXStatusInfo(
                clientId: clientId,
                dialFrequencyHz: dialFreq,
                mode: mode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
                dxCall: dxCall.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
                dxGrid: dxGrid.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
                deCall: deCall.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
                deGrid: deGrid.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
                transmitting: transmitting,
                decoding: decoding
            ))

        case 5: // QSO Logged
            guard let dateTimeOff = reader.readQDateTime(),
                  let dxCall = reader.readUTF8String(),
                  let dxGrid = reader.readUTF8String(),
                  let txFreqHz = reader.readUInt64(),
                  let rawMode = reader.readUTF8String(),
                  let reportSent = reader.readUTF8String(),
                  let reportReceived = reader.readUTF8String(),
                  let txPower = reader.readUTF8String(),
                  let comments = reader.readUTF8String(),
                  let name = reader.readUTF8String(),
                  let dateTimeOn = reader.readQDateTime() else {
                return nil
            }

            // Optional schema >= 3 fields
            let _ = reader.readUTF8String() // operatorCall
            let myCall = reader.readUTF8String() ?? ""
            let myGrid = reader.readUTF8String() ?? ""
            let exchangeSent = reader.readUTF8String() ?? ""
            let exchangeReceived = reader.readUTF8String() ?? ""

            let trimmedCall = dxCall.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard !trimmedCall.isEmpty else { return nil }

            let freqMHz: Double? = txFreqHz > 0 ? Double(txFreqHz) / 1_000_000.0 : nil
            let detectedBand = freqMHz.flatMap { RadioHelpers.band(forFrequencyMHz: $0, bands: bands) } ?? ""
            let (mode, submode) = mapMode(rawMode)

            let record = QSORecord(
                callsign: trimmedCall,
                qsoDateTime: dateTimeOn,
                qsoEndDateTime: dateTimeOff,
                frequencyMHz: freqMHz,
                band: detectedBand,
                mode: mode,
                submode: submode,
                rstSent: RadioHelpers.normalizeRST(reportSent, forMode: rawMode),
                rstRcvd: RadioHelpers.normalizeRST(reportReceived, forMode: rawMode),
                txPowerWatts: parseWatts(from: txPower),
                operatorName: name.trimmingCharacters(in: .whitespacesAndNewlines),
                gridSquare: dxGrid.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
                myGridSquare: myGrid.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
                myCallsign: myCall.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
                stxString: exchangeSent.trimmingCharacters(in: .whitespacesAndNewlines),
                srxString: exchangeReceived.trimmingCharacters(in: .whitespacesAndNewlines),
                remarks: comments.trimmingCharacters(in: .whitespacesAndNewlines),
                sourceApp: clientId.isEmpty ? "WSJT-X" : clientId
            )
            return .qsoLogged(clientId: clientId, record: record)

        case 12: // Logged ADIF
            guard let adifText = reader.readUTF8String(), !adifText.isEmpty else {
                return nil
            }
            let parsed = ADIFParser.parse(string: adifText)
            guard !parsed.records.isEmpty else { return nil }
            let appName = clientId.isEmpty ? "WSJT-X" : clientId
            let stamped = parsed.records.map { rec -> QSORecord in
                var r = rec
                if r.sourceApp.isEmpty || r.sourceApp == "QSLnote" {
                    r.sourceApp = appName
                }
                return r
            }
            return .loggedADIF(clientId: clientId, records: stamped)

        default:
            return .other(type: type, clientId: clientId)
        }
    }

    private static func mapMode(_ raw: String) -> (mode: String, submode: String) {
        let upper = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        switch upper {
        case "FT4": return ("MFSK", "FT4")
        case "JS8": return ("MFSK", "JS8")
        case "USB", "LSB": return ("SSB", upper)
        case "": return ("FT8", "")
        default: return (upper, "")
        }
    }

    private static func parseWatts(from raw: String) -> Double? {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
            .replacingOccurrences(of: "WATTS", with: "")
            .replacingOccurrences(of: "W", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, let value = Double(cleaned), value > 0 else { return nil }
        return value
    }

    // MARK: - Big-Endian Qt QDataStream Reader

    private struct QDataStreamReader {
        private let bytes: [UInt8]
        private var offset: Int = 0

        init(data: Data) {
            self.bytes = Array(data)
        }

        mutating func readUInt8() -> UInt8? {
            guard offset + 1 <= bytes.count else { return nil }
            let val = bytes[offset]
            offset += 1
            return val
        }

        mutating func readBool() -> Bool? {
            guard let b = readUInt8() else { return nil }
            return b != 0
        }

        mutating func readUInt32() -> UInt32? {
            guard offset + 4 <= bytes.count else { return nil }
            let v = (UInt32(bytes[offset]) << 24)
                | (UInt32(bytes[offset + 1]) << 16)
                | (UInt32(bytes[offset + 2]) << 8)
                | UInt32(bytes[offset + 3])
            offset += 4
            return v
        }

        mutating func readInt32() -> Int32? {
            readUInt32().map { Int32(bitPattern: $0) }
        }

        mutating func readUInt64() -> UInt64? {
            guard offset + 8 <= bytes.count else { return nil }
            var v: UInt64 = 0
            for i in 0..<8 {
                v = (v << 8) | UInt64(bytes[offset + i])
            }
            offset += 8
            return v
        }

        mutating func readInt64() -> Int64? {
            readUInt64().map { Int64(bitPattern: $0) }
        }

        mutating func readUTF8String() -> String? {
            guard let len = readUInt32() else { return nil }
            if len == 0xFFFF_FFFF {
                return ""
            }
            let count = Int(len)
            guard count >= 0, offset + count <= bytes.count else { return nil }
            let slice = bytes[offset..<(offset + count)]
            offset += count
            return String(bytes: slice, encoding: .utf8) ?? String(bytes: slice, encoding: .isoLatin1) ?? ""
        }

        mutating func readQDateTime() -> Date? {
            guard let julianDay = readInt64(),
                  let msSinceMidnight = readUInt32(),
                  let timespec = readUInt8() else {
                return nil
            }
            var offsetSeconds: Int32 = 0
            if timespec == 2 {
                guard let off = readInt32() else { return nil }
                offsetSeconds = off
            } else if timespec == 3 {
                _ = readUTF8String() // IANA timezone id
            }
            // Julian Day 2440588 == 1970-01-01 00:00:00 UTC
            let unixSeconds = Double(julianDay - 2_440_588) * 86_400.0
                + (Double(msSinceMidnight) / 1000.0)
                - Double(offsetSeconds)
            return Date(timeIntervalSince1970: unixSeconds)
        }
    }
}
