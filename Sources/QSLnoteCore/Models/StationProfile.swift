import Foundation

public enum DisplayTimezone: String, Codable, CaseIterable, Identifiable, Sendable {
    case jst
    case utc

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .jst: return "JST (日本標準時 +09:00)"
        case .utc: return "UTC (協定世界時)"
        }
    }

    public var shortLabel: String {
        switch self {
        case .jst: return "JST"
        case .utc: return "UTC"
        }
    }

    public var timeZone: TimeZone {
        switch self {
        case .jst: return TimeZone(secondsFromGMT: 9 * 3600)!
        case .utc: return TimeZone(secondsFromGMT: 0)!
        }
    }
}

public enum CallsignLookupProvider: String, Codable, CaseIterable, Identifiable, Sendable {
    case qrz
    case hamQTH
    case micJapan

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .qrz: return "QRZ.com"
        case .hamQTH: return "HamQTH"
        case .micJapan: return "総務省API"
        }
    }
}

public struct CallsignLookupSettings: Codable, Equatable, Sendable {
    public var autoLookupOnCallsignCommit: Bool
    public var showQRZWebButton: Bool
    public var enableQRZLookup: Bool
    public var qrzUsername: String
    public var enableHamQTHLookup: Bool
    public var hamQTHUsername: String
    public var enableMICJapanLookup: Bool
    public var skipMICForPortableCallsigns: Bool
    public var enableLoTWUserBadge: Bool
    public var enableEQSLMemberBadge: Bool
    public var autoAdjustQSLStatusFromBadges: Bool
    public var enableCTYAutoFill: Bool
    public var lookupPriority: [CallsignLookupProvider]

    public init(
        autoLookupOnCallsignCommit: Bool = false,
        showQRZWebButton: Bool = true,
        enableQRZLookup: Bool = false,
        qrzUsername: String = "",
        enableHamQTHLookup: Bool = false,
        hamQTHUsername: String = "",
        enableMICJapanLookup: Bool = true,
        skipMICForPortableCallsigns: Bool = true,
        enableLoTWUserBadge: Bool = true,
        enableEQSLMemberBadge: Bool = true,
        autoAdjustQSLStatusFromBadges: Bool = false,
        enableCTYAutoFill: Bool = true,
        lookupPriority: [CallsignLookupProvider] = [.qrz, .hamQTH, .micJapan]
    ) {
        self.autoLookupOnCallsignCommit = autoLookupOnCallsignCommit
        self.showQRZWebButton = showQRZWebButton
        self.enableQRZLookup = enableQRZLookup
        self.qrzUsername = qrzUsername
        self.enableHamQTHLookup = enableHamQTHLookup
        self.hamQTHUsername = hamQTHUsername
        self.enableMICJapanLookup = enableMICJapanLookup
        self.skipMICForPortableCallsigns = skipMICForPortableCallsigns
        self.enableLoTWUserBadge = enableLoTWUserBadge
        self.enableEQSLMemberBadge = enableEQSLMemberBadge
        self.autoAdjustQSLStatusFromBadges = autoAdjustQSLStatusFromBadges
        self.enableCTYAutoFill = enableCTYAutoFill
        self.lookupPriority = lookupPriority.isEmpty ? [.qrz, .hamQTH, .micJapan] : lookupPriority
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        autoLookupOnCallsignCommit = try c.decodeIfPresent(Bool.self, forKey: .autoLookupOnCallsignCommit) ?? false
        showQRZWebButton = try c.decodeIfPresent(Bool.self, forKey: .showQRZWebButton) ?? true
        enableQRZLookup = try c.decodeIfPresent(Bool.self, forKey: .enableQRZLookup) ?? false
        qrzUsername = try c.decodeIfPresent(String.self, forKey: .qrzUsername) ?? ""
        enableHamQTHLookup = try c.decodeIfPresent(Bool.self, forKey: .enableHamQTHLookup) ?? false
        hamQTHUsername = try c.decodeIfPresent(String.self, forKey: .hamQTHUsername) ?? ""
        enableMICJapanLookup = try c.decodeIfPresent(Bool.self, forKey: .enableMICJapanLookup) ?? true
        skipMICForPortableCallsigns = try c.decodeIfPresent(Bool.self, forKey: .skipMICForPortableCallsigns) ?? true
        enableLoTWUserBadge = try c.decodeIfPresent(Bool.self, forKey: .enableLoTWUserBadge) ?? true
        enableEQSLMemberBadge = try c.decodeIfPresent(Bool.self, forKey: .enableEQSLMemberBadge) ?? true
        autoAdjustQSLStatusFromBadges = try c.decodeIfPresent(Bool.self, forKey: .autoAdjustQSLStatusFromBadges) ?? false
        enableCTYAutoFill = try c.decodeIfPresent(Bool.self, forKey: .enableCTYAutoFill) ?? true
        let decodedPriority = try c.decodeIfPresent([CallsignLookupProvider].self, forKey: .lookupPriority) ?? [.qrz, .hamQTH, .micJapan]
        lookupPriority = decodedPriority.isEmpty ? [.qrz, .hamQTH, .micJapan] : decodedPriority
    }

    public var hasAnyOnlineProviderEnabled: Bool {
        enableQRZLookup || enableHamQTHLookup || enableMICJapanLookup
    }
}

public struct WSJTXIntegrationSettings: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var udpPort: Int
    public var bindAllInterfaces: Bool
    public var autoFillFromProfile: Bool
    public var applyDefaultQSLFlags: Bool

    public init(
        enabled: Bool = false,
        udpPort: Int = 2237,
        bindAllInterfaces: Bool = false,
        autoFillFromProfile: Bool = true,
        applyDefaultQSLFlags: Bool = true
    ) {
        self.enabled = enabled
        self.udpPort = udpPort
        self.bindAllInterfaces = bindAllInterfaces
        self.autoFillFromProfile = autoFillFromProfile
        self.applyDefaultQSLFlags = applyDefaultQSLFlags
    }
}

public struct StationProfile: Codable, Equatable, Sendable {
    public var myCallsign: String
    public var operatorName: String
    public var myQth: String
    public var myJccJcg: String
    public var myGridSquare: String
    public var defaultRig: String
    public var defaultAntenna: String
    public var defaultPowerWatts: Double?
    public var defaultPotaRef: String
    public var defaultSotaRef: String
    public var defaultQslMessage: String
    public var displayTimezone: DisplayTimezone
    public var defaultBand: String
    public var defaultMode: String
    public var lastBand: String?
    public var lastFrequencyMHz: Double?
    public var lastMode: String?
    public var defaultPaperQslMethod: PaperQSLMethod
    public var defaultPaperQslStatus: QSLSendStatus
    public var defaultPaperQslRcvdStatus: QSLReceiveStatus
    public var defaultEqslStatus: QSLSendStatus
    public var defaultEqslRcvdStatus: QSLReceiveStatus
    public var defaultLotwStatus: QSLSendStatus
    public var defaultLotwRcvdStatus: QSLReceiveStatus
    public var defaultCustomEqslStatus: QSLSendStatus
    public var defaultCustomEqslRcvdStatus: QSLReceiveStatus
    public var lookupSettings: CallsignLookupSettings
    public var wsjtxSettings: WSJTXIntegrationSettings

    public init(
        myCallsign: String = "",
        operatorName: String = "",
        myQth: String = "",
        myJccJcg: String = "",
        myGridSquare: String = "",
        defaultRig: String = "",
        defaultAntenna: String = "",
        defaultPowerWatts: Double? = nil,
        defaultPotaRef: String = "",
        defaultSotaRef: String = "",
        defaultQslMessage: String = "",
        displayTimezone: DisplayTimezone = .jst,
        defaultBand: String = "70cm",
        defaultMode: String = "FM",
        lastBand: String? = nil,
        lastFrequencyMHz: Double? = nil,
        lastMode: String? = nil,
        defaultPaperQslMethod: PaperQSLMethod = .bureau,
        defaultPaperQslStatus: QSLSendStatus = .queued,
        defaultPaperQslRcvdStatus: QSLReceiveStatus = .pending,
        defaultEqslStatus: QSLSendStatus = .queued,
        defaultEqslRcvdStatus: QSLReceiveStatus = .pending,
        defaultLotwStatus: QSLSendStatus = .queued,
        defaultLotwRcvdStatus: QSLReceiveStatus = .pending,
        defaultCustomEqslStatus: QSLSendStatus = .none,
        defaultCustomEqslRcvdStatus: QSLReceiveStatus = .none,
        lookupSettings: CallsignLookupSettings = CallsignLookupSettings(),
        wsjtxSettings: WSJTXIntegrationSettings = WSJTXIntegrationSettings()
    ) {
        self.myCallsign = myCallsign
        self.operatorName = operatorName
        self.myQth = myQth
        self.myJccJcg = myJccJcg
        self.myGridSquare = myGridSquare
        self.defaultRig = defaultRig
        self.defaultAntenna = defaultAntenna
        self.defaultPowerWatts = defaultPowerWatts
        self.defaultPotaRef = defaultPotaRef
        self.defaultSotaRef = defaultSotaRef
        self.defaultQslMessage = defaultQslMessage
        self.displayTimezone = displayTimezone
        self.defaultBand = defaultBand
        self.defaultMode = defaultMode
        self.lastBand = lastBand
        self.lastFrequencyMHz = lastFrequencyMHz
        self.lastMode = lastMode
        self.defaultPaperQslMethod = defaultPaperQslMethod
        self.defaultPaperQslStatus = defaultPaperQslStatus
        self.defaultPaperQslRcvdStatus = defaultPaperQslRcvdStatus
        self.defaultEqslStatus = defaultEqslStatus
        self.defaultEqslRcvdStatus = defaultEqslRcvdStatus
        self.defaultLotwStatus = defaultLotwStatus
        self.defaultLotwRcvdStatus = defaultLotwRcvdStatus
        self.defaultCustomEqslStatus = defaultCustomEqslStatus
        self.defaultCustomEqslRcvdStatus = defaultCustomEqslRcvdStatus
        self.lookupSettings = lookupSettings
        self.wsjtxSettings = wsjtxSettings
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        myCallsign = try c.decodeIfPresent(String.self, forKey: .myCallsign) ?? ""
        operatorName = try c.decodeIfPresent(String.self, forKey: .operatorName) ?? ""
        myQth = try c.decodeIfPresent(String.self, forKey: .myQth) ?? ""
        myJccJcg = try c.decodeIfPresent(String.self, forKey: .myJccJcg) ?? ""
        myGridSquare = try c.decodeIfPresent(String.self, forKey: .myGridSquare) ?? ""
        defaultRig = try c.decodeIfPresent(String.self, forKey: .defaultRig) ?? ""
        defaultAntenna = try c.decodeIfPresent(String.self, forKey: .defaultAntenna) ?? ""
        defaultPowerWatts = try c.decodeIfPresent(Double.self, forKey: .defaultPowerWatts)
        defaultPotaRef = try c.decodeIfPresent(String.self, forKey: .defaultPotaRef) ?? ""
        defaultSotaRef = try c.decodeIfPresent(String.self, forKey: .defaultSotaRef) ?? ""
        defaultQslMessage = try c.decodeIfPresent(String.self, forKey: .defaultQslMessage) ?? ""
        displayTimezone = try c.decodeIfPresent(DisplayTimezone.self, forKey: .displayTimezone) ?? .jst
        defaultBand = try c.decodeIfPresent(String.self, forKey: .defaultBand) ?? "70cm"
        defaultMode = try c.decodeIfPresent(String.self, forKey: .defaultMode) ?? "FM"
        lastBand = try c.decodeIfPresent(String.self, forKey: .lastBand)
        lastFrequencyMHz = try c.decodeIfPresent(Double.self, forKey: .lastFrequencyMHz)
        lastMode = try c.decodeIfPresent(String.self, forKey: .lastMode)
        defaultPaperQslMethod = try c.decodeIfPresent(PaperQSLMethod.self, forKey: .defaultPaperQslMethod) ?? .bureau
        defaultPaperQslStatus = try c.decodeIfPresent(QSLSendStatus.self, forKey: .defaultPaperQslStatus) ?? .queued
        defaultPaperQslRcvdStatus = try c.decodeIfPresent(QSLReceiveStatus.self, forKey: .defaultPaperQslRcvdStatus) ?? .pending
        defaultEqslStatus = try c.decodeIfPresent(QSLSendStatus.self, forKey: .defaultEqslStatus) ?? .queued
        defaultEqslRcvdStatus = try c.decodeIfPresent(QSLReceiveStatus.self, forKey: .defaultEqslRcvdStatus) ?? .pending
        defaultLotwStatus = try c.decodeIfPresent(QSLSendStatus.self, forKey: .defaultLotwStatus) ?? .queued
        defaultLotwRcvdStatus = try c.decodeIfPresent(QSLReceiveStatus.self, forKey: .defaultLotwRcvdStatus) ?? .pending
        defaultCustomEqslStatus = try c.decodeIfPresent(QSLSendStatus.self, forKey: .defaultCustomEqslStatus) ?? .none
        defaultCustomEqslRcvdStatus = try c.decodeIfPresent(QSLReceiveStatus.self, forKey: .defaultCustomEqslRcvdStatus) ?? .none
        lookupSettings = try c.decodeIfPresent(CallsignLookupSettings.self, forKey: .lookupSettings) ?? CallsignLookupSettings()
        wsjtxSettings = try c.decodeIfPresent(WSJTXIntegrationSettings.self, forKey: .wsjtxSettings) ?? WSJTXIntegrationSettings()
    }
}

public struct StationPreset: Identifiable, Codable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var myCallsign: String
    public var myGridSquare: String
    public var myQth: String
    public var myJccJcg: String
    public var rig: String
    public var antenna: String
    public var powerWatts: Double?
    public var potaRef: String
    public var sotaRef: String
    public var defaultBand: String
    public var defaultMode: String
    public var qslMessage: String

    public init(
        id: UUID = UUID(),
        name: String,
        myCallsign: String = "",
        myGridSquare: String = "",
        myQth: String = "",
        myJccJcg: String = "",
        rig: String = "",
        antenna: String = "",
        powerWatts: Double? = nil,
        potaRef: String = "",
        sotaRef: String = "",
        defaultBand: String = "70cm",
        defaultMode: String = "FM",
        qslMessage: String = ""
    ) {
        self.id = id
        self.name = name
        self.myCallsign = myCallsign
        self.myGridSquare = myGridSquare
        self.myQth = myQth
        self.myJccJcg = myJccJcg
        self.rig = rig
        self.antenna = antenna
        self.powerWatts = powerWatts
        self.potaRef = potaRef
        self.sotaRef = sotaRef
        self.defaultBand = defaultBand
        self.defaultMode = defaultMode
        self.qslMessage = qslMessage
    }
}
