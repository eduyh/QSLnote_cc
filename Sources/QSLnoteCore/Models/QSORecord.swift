import Foundation

public enum PaperQSLMethod: String, Codable, CaseIterable, Identifiable, Sendable {
    case bureau
    case direct
    case none

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .bureau: return "JARLビューロー"
        case .direct: return "ダイレクト"
        case .none: return "ノーカード"
        }
    }

    public var shortLabel: String {
        switch self {
        case .bureau: return "B"
        case .direct: return "D"
        case .none: return "-"
        }
    }

    public var adifCode: String {
        switch self {
        case .bureau: return "B"
        case .direct: return "D"
        case .none: return ""
        }
    }

    public static func fromADIF(_ value: String) -> PaperQSLMethod {
        switch value.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() {
        case "B": return .bureau
        case "D": return .direct
        case "E", "N": return .none
        default: return .bureau
        }
    }
}

public enum QSLSendStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case none
    case queued
    case sent

    public var id: String { rawValue }

    public var shortLabel: String {
        switch self {
        case .none: return "—"
        case .queued: return "予"
        case .sent: return "送"
        }
    }

    public var displayName: String {
        switch self {
        case .none: return "なし / 不要"
        case .queued: return "予定 (予)"
        case .sent: return "送信済 (送)"
        }
    }

    public var adifCode: String {
        switch self {
        case .none: return "N"
        case .queued: return "Q"
        case .sent: return "Y"
        }
    }

    public var next: QSLSendStatus {
        switch self {
        case .none: return .queued
        case .queued: return .sent
        case .sent: return .none
        }
    }

    public var rank: Int {
        switch self {
        case .none: return 0
        case .queued: return 1
        case .sent: return 2
        }
    }

    public static func fromADIF(_ raw: String?) -> QSLSendStatus {
        guard let v = raw?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() else {
            return .none
        }
        switch v {
        case "Y", "V": return .sent
        case "Q", "R": return .queued
        default: return .none
        }
    }
}

public enum QSLReceiveStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case none
    case pending
    case received

    public var id: String { rawValue }

    public var shortLabel: String {
        switch self {
        case .none: return "—"
        case .pending: return "未"
        case .received: return "受"
        }
    }

    public var displayName: String {
        switch self {
        case .none: return "なし / 不要"
        case .pending: return "未受領 (未)"
        case .received: return "受領済 (受)"
        }
    }

    public var adifCode: String {
        switch self {
        case .none: return "N"
        case .pending: return "R"
        case .received: return "Y"
        }
    }

    public var next: QSLReceiveStatus {
        switch self {
        case .none: return .pending
        case .pending: return .received
        case .received: return .none
        }
    }

    public var rank: Int {
        switch self {
        case .none: return 0
        case .pending: return 1
        case .received: return 2
        }
    }

    public static func fromADIF(_ raw: String?) -> QSLReceiveStatus {
        guard let v = raw?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() else {
            return .none
        }
        switch v {
        case "Y", "V": return .received
        case "R", "Q": return .pending
        default: return .none
        }
    }
}

public struct QSORecord: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var callsign: String
    public var qsoDateTime: Date
    public var qsoEndDateTime: Date?
    public var frequencyMHz: Double?
    public var band: String
    public var mode: String
    public var submode: String
    public var rstSent: String
    public var rstRcvd: String
    public var txPowerWatts: Double?

    // Operation & Japan-specific fields
    public var operatorName: String
    public var qth: String
    public var gridSquare: String
    public var jccJcg: String
    public var myRig: String
    public var myAntenna: String
    public var myQth: String
    public var myJccJcg: String
    public var myGridSquare: String
    public var myCallsign: String
    public var myPotaRef: String
    public var theirPotaRef: String
    public var theirRig: String
    public var sotaRef: String
    public var mySotaRef: String
    public var contestId: String
    public var stxString: String
    public var srxString: String
    public var dxcc: String
    public var country: String
    public var continent: String
    public var ituZone: String
    public var cqZone: String
    public var iota: String
    public var state: String
    public var satName: String
    public var otherAward: String
    public var qslVia: String
    public var qslMessage: String
    public var remarks: String
    public var sourceApp: String

    // Paper QSL tracking
    public var paperQslQueued: Bool
    public var paperQslSent: Bool
    public var paperQslSentDate: Date?
    public var paperQslRcvdPending: Bool
    public var paperQslRcvd: Bool
    public var paperQslRcvdDate: Date?
    public var paperQslMethod: PaperQSLMethod

    // Electronic QSL tracking
    public var eqslQueued: Bool
    public var eqslSent: Bool
    public var eqslSentDate: Date?
    public var eqslRcvdPending: Bool
    public var eqslRcvd: Bool
    public var eqslRcvdDate: Date?

    public var lotwQueued: Bool
    public var lotwSent: Bool
    public var lotwSentDate: Date?
    public var lotwRcvdPending: Bool
    public var lotwRcvd: Bool
    public var lotwRcvdDate: Date?

    public var customEqslQueued: Bool
    public var customEqslSent: Bool
    public var customEqslSentDate: Date?
    public var customEqslRcvdPending: Bool
    public var customEqslRcvd: Bool
    public var customEqslRcvdDate: Date?

    // Preserved unknown ADIF tags for round-trip fidelity
    public var extraAdifFields: [String: String]

    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        callsign: String = "",
        qsoDateTime: Date = Date(),
        qsoEndDateTime: Date? = nil,
        frequencyMHz: Double? = nil,
        band: String = "70cm",
        mode: String = "FM",
        submode: String = "",
        rstSent: String = "59",
        rstRcvd: String = "59",
        txPowerWatts: Double? = 50,
        operatorName: String = "",
        qth: String = "",
        gridSquare: String = "",
        jccJcg: String = "",
        myRig: String = "",
        myAntenna: String = "",
        myQth: String = "",
        myJccJcg: String = "",
        myGridSquare: String = "",
        myCallsign: String = "",
        myPotaRef: String = "",
        theirPotaRef: String = "",
        theirRig: String = "",
        sotaRef: String = "",
        mySotaRef: String = "",
        contestId: String = "",
        stxString: String = "",
        srxString: String = "",
        dxcc: String = "",
        country: String = "",
        continent: String = "",
        ituZone: String = "",
        cqZone: String = "",
        iota: String = "",
        state: String = "",
        satName: String = "",
        otherAward: String = "",
        qslVia: String = "",
        qslMessage: String = "",
        remarks: String = "",
        sourceApp: String = "QSLnote",
        paperQslQueued: Bool = false,
        paperQslSent: Bool = false,
        paperQslSentDate: Date? = nil,
        paperQslRcvdPending: Bool = false,
        paperQslRcvd: Bool = false,
        paperQslRcvdDate: Date? = nil,
        paperQslMethod: PaperQSLMethod = .bureau,
        eqslQueued: Bool = false,
        eqslSent: Bool = false,
        eqslSentDate: Date? = nil,
        eqslRcvdPending: Bool = false,
        eqslRcvd: Bool = false,
        eqslRcvdDate: Date? = nil,
        lotwQueued: Bool = false,
        lotwSent: Bool = false,
        lotwSentDate: Date? = nil,
        lotwRcvdPending: Bool = false,
        lotwRcvd: Bool = false,
        lotwRcvdDate: Date? = nil,
        customEqslQueued: Bool = false,
        customEqslSent: Bool = false,
        customEqslSentDate: Date? = nil,
        customEqslRcvdPending: Bool = false,
        customEqslRcvd: Bool = false,
        customEqslRcvdDate: Date? = nil,
        extraAdifFields: [String: String] = [:],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.callsign = callsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.qsoDateTime = qsoDateTime
        self.qsoEndDateTime = qsoEndDateTime
        self.frequencyMHz = frequencyMHz
        self.band = band.isEmpty ? (frequencyMHz.flatMap { RadioHelpers.band(forFrequencyMHz: $0) } ?? "") : band.lowercased()
        self.mode = mode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.submode = submode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.rstSent = rstSent
        self.rstRcvd = rstRcvd
        self.txPowerWatts = txPowerWatts
        self.operatorName = operatorName
        self.qth = qth
        self.gridSquare = gridSquare.uppercased()
        self.jccJcg = jccJcg
        self.myRig = myRig
        self.myAntenna = myAntenna
        self.myQth = myQth
        self.myJccJcg = myJccJcg
        self.myGridSquare = myGridSquare.uppercased()
        self.myCallsign = myCallsign.uppercased()
        self.myPotaRef = myPotaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.theirPotaRef = theirPotaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.theirRig = theirRig
        self.sotaRef = sotaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.mySotaRef = mySotaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.contestId = contestId
        self.stxString = stxString
        self.srxString = srxString
        self.dxcc = dxcc.trimmingCharacters(in: .whitespacesAndNewlines)
        self.country = country
        self.continent = continent.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.ituZone = ituZone.trimmingCharacters(in: .whitespacesAndNewlines)
        self.cqZone = cqZone.trimmingCharacters(in: .whitespacesAndNewlines)
        self.iota = iota.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.state = state.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.satName = satName.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.otherAward = otherAward.trimmingCharacters(in: .whitespacesAndNewlines)
        self.qslVia = qslVia
        self.qslMessage = qslMessage
        self.remarks = remarks
        self.sourceApp = sourceApp
        self.paperQslQueued = paperQslSent ? false : paperQslQueued
        self.paperQslSent = paperQslSent
        self.paperQslSentDate = paperQslSentDate
        self.paperQslRcvdPending = paperQslRcvd ? false : paperQslRcvdPending
        self.paperQslRcvd = paperQslRcvd
        self.paperQslRcvdDate = paperQslRcvdDate
        self.paperQslMethod = paperQslMethod
        self.eqslQueued = eqslSent ? false : eqslQueued
        self.eqslSent = eqslSent
        self.eqslSentDate = eqslSentDate
        self.eqslRcvdPending = eqslRcvd ? false : eqslRcvdPending
        self.eqslRcvd = eqslRcvd
        self.eqslRcvdDate = eqslRcvdDate
        self.lotwQueued = lotwSent ? false : lotwQueued
        self.lotwSent = lotwSent
        self.lotwSentDate = lotwSentDate
        self.lotwRcvdPending = lotwRcvd ? false : lotwRcvdPending
        self.lotwRcvd = lotwRcvd
        self.lotwRcvdDate = lotwRcvdDate
        self.customEqslQueued = customEqslSent ? false : customEqslQueued
        self.customEqslSent = customEqslSent
        self.customEqslSentDate = customEqslSentDate
        self.customEqslRcvdPending = customEqslRcvd ? false : customEqslRcvdPending
        self.customEqslRcvd = customEqslRcvd
        self.customEqslRcvdDate = customEqslRcvdDate
        self.extraAdifFields = extraAdifFields
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// Backward-compatible decoder so existing SQLite JSON payloads missing newer fields still decode cleanly.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        callsign = try c.decode(String.self, forKey: .callsign)
        qsoDateTime = try c.decode(Date.self, forKey: .qsoDateTime)
        qsoEndDateTime = try c.decodeIfPresent(Date.self, forKey: .qsoEndDateTime)
        frequencyMHz = try c.decodeIfPresent(Double.self, forKey: .frequencyMHz)
        band = try c.decodeIfPresent(String.self, forKey: .band) ?? ""
        mode = try c.decodeIfPresent(String.self, forKey: .mode) ?? "SSB"
        submode = try c.decodeIfPresent(String.self, forKey: .submode) ?? ""
        rstSent = try c.decodeIfPresent(String.self, forKey: .rstSent) ?? ""
        rstRcvd = try c.decodeIfPresent(String.self, forKey: .rstRcvd) ?? ""
        txPowerWatts = try c.decodeIfPresent(Double.self, forKey: .txPowerWatts)
        operatorName = try c.decodeIfPresent(String.self, forKey: .operatorName) ?? ""
        qth = try c.decodeIfPresent(String.self, forKey: .qth) ?? ""
        gridSquare = try c.decodeIfPresent(String.self, forKey: .gridSquare) ?? ""
        jccJcg = try c.decodeIfPresent(String.self, forKey: .jccJcg) ?? ""
        myRig = try c.decodeIfPresent(String.self, forKey: .myRig) ?? ""
        myAntenna = try c.decodeIfPresent(String.self, forKey: .myAntenna) ?? ""
        myQth = try c.decodeIfPresent(String.self, forKey: .myQth) ?? ""
        myJccJcg = try c.decodeIfPresent(String.self, forKey: .myJccJcg) ?? ""
        myGridSquare = try c.decodeIfPresent(String.self, forKey: .myGridSquare) ?? ""
        myCallsign = try c.decodeIfPresent(String.self, forKey: .myCallsign) ?? ""
        myPotaRef = try c.decodeIfPresent(String.self, forKey: .myPotaRef) ?? ""
        theirPotaRef = try c.decodeIfPresent(String.self, forKey: .theirPotaRef) ?? ""
        theirRig = try c.decodeIfPresent(String.self, forKey: .theirRig) ?? ""
        sotaRef = try c.decodeIfPresent(String.self, forKey: .sotaRef) ?? ""
        mySotaRef = try c.decodeIfPresent(String.self, forKey: .mySotaRef) ?? ""
        contestId = try c.decodeIfPresent(String.self, forKey: .contestId) ?? ""
        stxString = try c.decodeIfPresent(String.self, forKey: .stxString) ?? ""
        srxString = try c.decodeIfPresent(String.self, forKey: .srxString) ?? ""
        dxcc = try c.decodeIfPresent(String.self, forKey: .dxcc) ?? ""
        country = try c.decodeIfPresent(String.self, forKey: .country) ?? ""
        continent = try c.decodeIfPresent(String.self, forKey: .continent) ?? ""
        ituZone = try c.decodeIfPresent(String.self, forKey: .ituZone) ?? ""
        cqZone = try c.decodeIfPresent(String.self, forKey: .cqZone) ?? ""
        iota = try c.decodeIfPresent(String.self, forKey: .iota) ?? ""
        state = try c.decodeIfPresent(String.self, forKey: .state) ?? ""
        satName = try c.decodeIfPresent(String.self, forKey: .satName) ?? ""
        otherAward = try c.decodeIfPresent(String.self, forKey: .otherAward) ?? ""
        qslVia = try c.decodeIfPresent(String.self, forKey: .qslVia) ?? ""
        qslMessage = try c.decodeIfPresent(String.self, forKey: .qslMessage) ?? ""
        remarks = try c.decodeIfPresent(String.self, forKey: .remarks) ?? ""
        sourceApp = try c.decodeIfPresent(String.self, forKey: .sourceApp) ?? "QSLnote"
        paperQslSent = try c.decodeIfPresent(Bool.self, forKey: .paperQslSent) ?? false
        paperQslQueued = paperQslSent ? false : (try c.decodeIfPresent(Bool.self, forKey: .paperQslQueued) ?? false)
        paperQslSentDate = try c.decodeIfPresent(Date.self, forKey: .paperQslSentDate)
        paperQslRcvd = try c.decodeIfPresent(Bool.self, forKey: .paperQslRcvd) ?? false
        paperQslRcvdPending = paperQslRcvd ? false : (try c.decodeIfPresent(Bool.self, forKey: .paperQslRcvdPending) ?? false)
        paperQslRcvdDate = try c.decodeIfPresent(Date.self, forKey: .paperQslRcvdDate)
        paperQslMethod = try c.decodeIfPresent(PaperQSLMethod.self, forKey: .paperQslMethod) ?? .bureau
        eqslSent = try c.decodeIfPresent(Bool.self, forKey: .eqslSent) ?? false
        eqslQueued = eqslSent ? false : (try c.decodeIfPresent(Bool.self, forKey: .eqslQueued) ?? false)
        eqslSentDate = try c.decodeIfPresent(Date.self, forKey: .eqslSentDate)
        eqslRcvd = try c.decodeIfPresent(Bool.self, forKey: .eqslRcvd) ?? false
        eqslRcvdPending = eqslRcvd ? false : (try c.decodeIfPresent(Bool.self, forKey: .eqslRcvdPending) ?? false)
        eqslRcvdDate = try c.decodeIfPresent(Date.self, forKey: .eqslRcvdDate)
        lotwSent = try c.decodeIfPresent(Bool.self, forKey: .lotwSent) ?? false
        lotwQueued = lotwSent ? false : (try c.decodeIfPresent(Bool.self, forKey: .lotwQueued) ?? false)
        lotwSentDate = try c.decodeIfPresent(Date.self, forKey: .lotwSentDate)
        lotwRcvd = try c.decodeIfPresent(Bool.self, forKey: .lotwRcvd) ?? false
        lotwRcvdPending = lotwRcvd ? false : (try c.decodeIfPresent(Bool.self, forKey: .lotwRcvdPending) ?? false)
        lotwRcvdDate = try c.decodeIfPresent(Date.self, forKey: .lotwRcvdDate)
        customEqslSent = try c.decodeIfPresent(Bool.self, forKey: .customEqslSent) ?? false
        customEqslQueued = customEqslSent ? false : (try c.decodeIfPresent(Bool.self, forKey: .customEqslQueued) ?? false)
        customEqslSentDate = try c.decodeIfPresent(Date.self, forKey: .customEqslSentDate)
        customEqslRcvd = try c.decodeIfPresent(Bool.self, forKey: .customEqslRcvd) ?? false
        customEqslRcvdPending = customEqslRcvd ? false : (try c.decodeIfPresent(Bool.self, forKey: .customEqslRcvdPending) ?? false)
        customEqslRcvdDate = try c.decodeIfPresent(Date.self, forKey: .customEqslRcvdDate)
        extraAdifFields = try c.decodeIfPresent([String: String].self, forKey: .extraAdifFields) ?? [:]
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
    }

    public var paperQslStatus: QSLSendStatus {
        get { paperQslSent ? .sent : (paperQslQueued ? .queued : .none) }
        set {
            switch newValue {
            case .none:
                paperQslQueued = false
                paperQslSent = false
                paperQslSentDate = nil
            case .queued:
                paperQslQueued = true
                paperQslSent = false
                paperQslSentDate = nil
            case .sent:
                paperQslQueued = false
                paperQslSent = true
                paperQslSentDate = paperQslSentDate ?? Date()
            }
        }
    }

    public var eqslStatus: QSLSendStatus {
        get { eqslSent ? .sent : (eqslQueued ? .queued : .none) }
        set {
            switch newValue {
            case .none:
                eqslQueued = false
                eqslSent = false
                eqslSentDate = nil
            case .queued:
                eqslQueued = true
                eqslSent = false
                eqslSentDate = nil
            case .sent:
                eqslQueued = false
                eqslSent = true
                eqslSentDate = eqslSentDate ?? Date()
            }
        }
    }

    public var lotwStatus: QSLSendStatus {
        get { lotwSent ? .sent : (lotwQueued ? .queued : .none) }
        set {
            switch newValue {
            case .none:
                lotwQueued = false
                lotwSent = false
                lotwSentDate = nil
            case .queued:
                lotwQueued = true
                lotwSent = false
                lotwSentDate = nil
            case .sent:
                lotwQueued = false
                lotwSent = true
                lotwSentDate = lotwSentDate ?? Date()
            }
        }
    }

    public var customEqslStatus: QSLSendStatus {
        get { customEqslSent ? .sent : (customEqslQueued ? .queued : .none) }
        set {
            switch newValue {
            case .none:
                customEqslQueued = false
                customEqslSent = false
                customEqslSentDate = nil
            case .queued:
                customEqslQueued = true
                customEqslSent = false
                customEqslSentDate = nil
            case .sent:
                customEqslQueued = false
                customEqslSent = true
                customEqslSentDate = customEqslSentDate ?? Date()
            }
        }
    }

    public var paperQslRcvdStatus: QSLReceiveStatus {
        get { paperQslRcvd ? .received : (paperQslRcvdPending ? .pending : .none) }
        set {
            switch newValue {
            case .none:
                paperQslRcvdPending = false
                paperQslRcvd = false
                paperQslRcvdDate = nil
            case .pending:
                paperQslRcvdPending = true
                paperQslRcvd = false
                paperQslRcvdDate = nil
            case .received:
                paperQslRcvdPending = false
                paperQslRcvd = true
                paperQslRcvdDate = paperQslRcvdDate ?? Date()
            }
        }
    }

    public var eqslRcvdStatus: QSLReceiveStatus {
        get { eqslRcvd ? .received : (eqslRcvdPending ? .pending : .none) }
        set {
            switch newValue {
            case .none:
                eqslRcvdPending = false
                eqslRcvd = false
                eqslRcvdDate = nil
            case .pending:
                eqslRcvdPending = true
                eqslRcvd = false
                eqslRcvdDate = nil
            case .received:
                eqslRcvdPending = false
                eqslRcvd = true
                eqslRcvdDate = eqslRcvdDate ?? Date()
            }
        }
    }

    public var lotwRcvdStatus: QSLReceiveStatus {
        get { lotwRcvd ? .received : (lotwRcvdPending ? .pending : .none) }
        set {
            switch newValue {
            case .none:
                lotwRcvdPending = false
                lotwRcvd = false
                lotwRcvdDate = nil
            case .pending:
                lotwRcvdPending = true
                lotwRcvd = false
                lotwRcvdDate = nil
            case .received:
                lotwRcvdPending = false
                lotwRcvd = true
                lotwRcvdDate = lotwRcvdDate ?? Date()
            }
        }
    }

    public var customEqslRcvdStatus: QSLReceiveStatus {
        get { customEqslRcvd ? .received : (customEqslRcvdPending ? .pending : .none) }
        set {
            switch newValue {
            case .none:
                customEqslRcvdPending = false
                customEqslRcvd = false
                customEqslRcvdDate = nil
            case .pending:
                customEqslRcvdPending = true
                customEqslRcvd = false
                customEqslRcvdDate = nil
            case .received:
                customEqslRcvdPending = false
                customEqslRcvd = true
                customEqslRcvdDate = customEqslRcvdDate ?? Date()
            }
        }
    }

    public var anyElectronicQslRcvdPending: Bool {
        eqslRcvdStatus == .pending || lotwRcvdStatus == .pending || customEqslRcvdStatus == .pending
    }

    public var anyElectronicQslQueued: Bool {
        eqslStatus == .queued || lotwStatus == .queued || customEqslStatus == .queued
    }

    public var anyElectronicQslSent: Bool {
        eqslSent || lotwSent || customEqslSent
    }

    public var anyElectronicQslRcvd: Bool {
        eqslRcvd || lotwRcvd || customEqslRcvd
    }

    public var canonicalMode: String {
        let m = mode.uppercased()
        let sm = submode.uppercased()
        if !sm.isEmpty {
            if sm == "USB" || sm == "LSB" { return "SSB" }
            return sm
        }
        if m == "USB" || m == "LSB" { return "SSB" }
        return m
    }

    public var displayMode: String {
        if !submode.isEmpty {
            return submode
        }
        return mode
    }

    public var normalizedBaseCallsign: String {
        RadioHelpers.baseCallsign(callsign)
    }

    public var formattedFrequency: String {
        guard let freq = frequencyMHz else { return "" }
        return String(format: "%.3f", freq)
    }

    public var formattedPower: String {
        guard let p = txPowerWatts else { return "" }
        if p.rounded() == p {
            return "\(Int(p))W"
        }
        return String(format: "%.1fW", p)
    }

    public var qslSummaryLine: String {
        var parts: [String] = []
        if paperQslSent || paperQslRcvd {
            parts.append("紙:\(paperQslSent ? "発" : "-")/\(paperQslRcvd ? "着" : "-")")
        }
        if eqslSent || eqslRcvd {
            parts.append("eQSL:\(eqslSent ? "発" : "-")/\(eqslRcvd ? "着" : "-")")
        }
        if lotwSent || lotwRcvd {
            parts.append("LoTW:\(lotwSent ? "発" : "-")/\(lotwRcvd ? "着" : "-")")
        }
        if customEqslSent || customEqslRcvd {
            parts.append("電子:\(customEqslSent ? "発" : "-")/\(customEqslRcvd ? "着" : "-")")
        }
        return parts.isEmpty ? "未処理" : parts.joined(separator: " ")
    }
}
