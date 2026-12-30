import Foundation

public enum ElectronicQSLServiceType: String, CaseIterable, Identifiable, Sendable {
    case eqsl
    case lotw
    case custom

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .eqsl: return "eQSL"
        case .lotw: return "LoTW"
        case .custom: return "汎用電子QSL (hQSL等)"
        }
    }

    public var exportProfile: ADIFExportProfile {
        switch self {
        case .eqsl: return .eqsl
        case .lotw: return .lotw
        case .custom: return .customElectronicQSL
        }
    }
}

public struct ElectronicQSLIssuanceBundle: Sendable {
    public let adifContent: String
    public let updatedQSOs: [QSORecord]
}

public struct ElectronicQSLConfirmationMatch: Identifiable, Sendable {
    public let id: UUID
    public let existing: QSORecord
    public let incoming: QSORecord
    public let confirmedDate: Date
    public let alreadyConfirmed: Bool

    public init(existing: QSORecord, incoming: QSORecord, confirmedDate: Date, alreadyConfirmed: Bool) {
        self.id = existing.id
        self.existing = existing
        self.incoming = incoming
        self.confirmedDate = confirmedDate
        self.alreadyConfirmed = alreadyConfirmed
    }
}

public struct ElectronicQSLConfirmationAnalysis: Sendable {
    public let newlyConfirmed: [ElectronicQSLConfirmationMatch]
    public let alreadyConfirmed: [ElectronicQSLConfirmationMatch]
    public let unmatchedIncoming: [QSORecord]

    public init(
        newlyConfirmed: [ElectronicQSLConfirmationMatch],
        alreadyConfirmed: [ElectronicQSLConfirmationMatch],
        unmatchedIncoming: [QSORecord]
    ) {
        self.newlyConfirmed = newlyConfirmed
        self.alreadyConfirmed = alreadyConfirmed
        self.unmatchedIncoming = unmatchedIncoming
    }
}

public enum ElectronicQSLService {
    public static func queuedQSOs(
        from qsos: [QSORecord],
        service: ElectronicQSLServiceType
    ) -> [QSORecord] {
        qsos.filter { qso in
            switch service {
            case .eqsl: return qso.eqslStatus == .queued
            case .lotw: return qso.lotwStatus == .queued
            case .custom: return qso.customEqslStatus == .queued
            }
        }
    }

    public static func unissuedQSOs(
        from qsos: [QSORecord],
        service: ElectronicQSLServiceType
    ) -> [QSORecord] {
        qsos.filter { qso in
            switch service {
            case .eqsl: return !qso.eqslSent
            case .lotw: return !qso.lotwSent
            case .custom: return !qso.customEqslSent
            }
        }
    }

    public static func prepareIssuanceExport(
        qsos: [QSORecord],
        service: ElectronicQSLServiceType,
        station: StationProfile,
        issuedDate: Date = Date()
    ) -> ElectronicQSLIssuanceBundle {
        let updated: [QSORecord] = qsos.map { original in
            var q = original
            switch service {
            case .eqsl:
                q.eqslStatus = .sent
                q.eqslSentDate = issuedDate
            case .lotw:
                q.lotwStatus = .sent
                q.lotwSentDate = issuedDate
            case .custom:
                q.customEqslStatus = .sent
                q.customEqslSentDate = issuedDate
            }
            q.updatedAt = Date()
            return q
        }

        let adif = ADIFExporter.export(qsos: updated, profile: service.exportProfile, station: station)
        return ElectronicQSLIssuanceBundle(adifContent: adif, updatedQSOs: updated)
    }

    public static func analyzeIncomingConfirmation(
        existing: [QSORecord],
        incomingADIF: String,
        service: ElectronicQSLServiceType,
        timeToleranceMinutes: Double = 30
    ) -> ElectronicQSLConfirmationAnalysis {
        let parsed = ADIFParser.parse(string: incomingADIF)
        return analyzeIncomingConfirmation(
            existing: existing,
            incomingRecords: parsed.records,
            service: service,
            timeToleranceMinutes: timeToleranceMinutes
        )
    }

    public static func analyzeIncomingConfirmation(
        existing: [QSORecord],
        incomingRecords: [QSORecord],
        service: ElectronicQSLServiceType,
        timeToleranceMinutes: Double = 30
    ) -> ElectronicQSLConfirmationAnalysis {
        let toleranceSeconds = max(0, timeToleranceMinutes) * 60
        var newlyConfirmed: [ElectronicQSLConfirmationMatch] = []
        var alreadyConfirmed: [ElectronicQSLConfirmationMatch] = []
        var unmatched: [QSORecord] = []
        var matchedIDs = Set<UUID>()

        for inc in incomingRecords {
            guard let matched = existing.first(where: {
                !matchedIDs.contains($0.id) &&
                QSOImportMerger.recordsMatch($0, inc, toleranceSeconds: toleranceSeconds, ignorePortable: true)
            }) else {
                unmatched.append(inc)
                continue
            }

            matchedIDs.insert(matched.id)
            let isAlready: Bool
            let incomingDate: Date?
            switch service {
            case .eqsl:
                isAlready = matched.eqslRcvd
                incomingDate = inc.eqslRcvdDate ?? inc.qsoDateTime
            case .lotw:
                isAlready = matched.lotwRcvd
                incomingDate = inc.lotwRcvdDate ?? inc.qsoDateTime
            case .custom:
                isAlready = matched.customEqslRcvd
                incomingDate = inc.customEqslRcvdDate ?? inc.qsoDateTime
            }

            let match = ElectronicQSLConfirmationMatch(
                existing: matched,
                incoming: inc,
                confirmedDate: incomingDate ?? Date(),
                alreadyConfirmed: isAlready
            )
            if isAlready {
                alreadyConfirmed.append(match)
            } else {
                newlyConfirmed.append(match)
            }
        }

        return ElectronicQSLConfirmationAnalysis(
            newlyConfirmed: newlyConfirmed,
            alreadyConfirmed: alreadyConfirmed,
            unmatchedIncoming: unmatched
        )
    }

    public static func applyConfirmations(
        matches: [ElectronicQSLConfirmationMatch],
        service: ElectronicQSLServiceType
    ) -> [QSORecord] {
        let now = Date()
        return matches.map { match in
            var q = match.existing
            switch service {
            case .eqsl:
                q.eqslRcvdStatus = .received
                q.eqslRcvdDate = match.confirmedDate
            case .lotw:
                q.lotwRcvdStatus = .received
                q.lotwRcvdDate = match.confirmedDate
            case .custom:
                q.customEqslRcvdStatus = .received
                q.customEqslRcvdDate = match.confirmedDate
            }
            q.updatedAt = now
            return q
        }
    }
}
