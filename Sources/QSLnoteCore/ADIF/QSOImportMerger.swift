import Foundation

public enum DuplicatePolicy: String, CaseIterable, Identifiable, Sendable {
    case fillBlanks
    case overwrite
    case skip

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .fillBlanks: return "空欄のみ補完 + QSL昇格 (推奨)"
        case .overwrite: return "インポート側で上書き"
        case .skip: return "重複はスキップ"
        }
    }
}

public struct MergeOptions: Sendable {
    public var timeToleranceMinutes: Double
    public var ignorePortableSuffix: Bool
    public var duplicatePolicy: DuplicatePolicy
    public var sourceLabel: String

    public init(
        timeToleranceMinutes: Double = 10,
        ignorePortableSuffix: Bool = false,
        duplicatePolicy: DuplicatePolicy = .fillBlanks,
        sourceLabel: String = "iPhone / ADIF"
    ) {
        self.timeToleranceMinutes = timeToleranceMinutes
        self.ignorePortableSuffix = ignorePortableSuffix
        self.duplicatePolicy = duplicatePolicy
        self.sourceLabel = sourceLabel
    }
}

public struct EnrichedMergePair: Identifiable, Sendable {
    public let id: UUID
    public let existing: QSORecord
    public let incoming: QSORecord
    public let merged: QSORecord
    public let changedFields: [String]

    public init(existing: QSORecord, incoming: QSORecord, merged: QSORecord, changedFields: [String]) {
        self.id = existing.id
        self.existing = existing
        self.incoming = incoming
        self.merged = merged
        self.changedFields = changedFields
    }
}

public struct ExactDuplicatePair: Identifiable, Sendable {
    public let id: UUID
    public let existing: QSORecord
    public let incoming: QSORecord

    public init(existing: QSORecord, incoming: QSORecord) {
        self.id = existing.id
        self.existing = existing
        self.incoming = incoming
    }
}

public struct MergePlan: Sendable {
    public let newRecords: [QSORecord]
    public let enrichedPairs: [EnrichedMergePair]
    public let exactDuplicates: [ExactDuplicatePair]

    public init(
        newRecords: [QSORecord],
        enrichedPairs: [EnrichedMergePair],
        exactDuplicates: [ExactDuplicatePair]
    ) {
        self.newRecords = newRecords
        self.enrichedPairs = enrichedPairs
        self.exactDuplicates = exactDuplicates
    }
}

public enum QSOImportMerger {
    public static func analyze(
        existing: [QSORecord],
        incoming: [QSORecord],
        options: MergeOptions = MergeOptions()
    ) -> MergePlan {
        var newRecords: [QSORecord] = []
        var enrichedPairs: [EnrichedMergePair] = []
        var exactDuplicates: [ExactDuplicatePair] = []

        var pool = existing
        let toleranceSeconds = max(0, options.timeToleranceMinutes) * 60

        for var inc in incoming {
            if !options.sourceLabel.isEmpty && (inc.sourceApp.isEmpty || inc.sourceApp == "ADIF Import") {
                inc.sourceApp = options.sourceLabel
            }

            if let matchIndex = findBestMatch(for: inc, in: pool, toleranceSeconds: toleranceSeconds, ignorePortable: options.ignorePortableSuffix) {
                let ex = pool[matchIndex]
                let (merged, changes) = mergeRecord(existing: ex, incoming: inc, policy: options.duplicatePolicy)
                if changes.isEmpty || options.duplicatePolicy == .skip {
                    exactDuplicates.append(ExactDuplicatePair(existing: ex, incoming: inc))
                } else {
                    enrichedPairs.append(EnrichedMergePair(existing: ex, incoming: inc, merged: merged, changedFields: changes))
                    pool[matchIndex] = merged
                }
            } else {
                newRecords.append(inc)
                pool.append(inc)
            }
        }

        return MergePlan(
            newRecords: newRecords,
            enrichedPairs: enrichedPairs,
            exactDuplicates: exactDuplicates
        )
    }

    public static func apply(plan: MergePlan, policy: DuplicatePolicy) -> [QSORecord] {
        var toUpsert: [QSORecord] = plan.newRecords
        switch policy {
        case .fillBlanks:
            toUpsert.append(contentsOf: plan.enrichedPairs.map(\.merged))
        case .overwrite:
            for pair in plan.enrichedPairs {
                var replaced = pair.incoming
                replaced.id = pair.existing.id
                replaced.createdAt = pair.existing.createdAt
                replaced.updatedAt = Date()
                toUpsert.append(replaced)
            }
            for dup in plan.exactDuplicates {
                var replaced = dup.incoming
                replaced.id = dup.existing.id
                replaced.createdAt = dup.existing.createdAt
                replaced.updatedAt = Date()
                toUpsert.append(replaced)
            }
        case .skip:
            break
        }
        return toUpsert
    }

    public static func recordsMatch(
        _ a: QSORecord,
        _ b: QSORecord,
        toleranceSeconds: TimeInterval,
        ignorePortable: Bool
    ) -> Bool {
        let callA = ignorePortable ? a.normalizedBaseCallsign : a.callsign.uppercased()
        let callB = ignorePortable ? b.normalizedBaseCallsign : b.callsign.uppercased()
        guard callA == callB else { return false }
        guard a.band.lowercased() == b.band.lowercased() else { return false }
        guard a.canonicalMode == b.canonicalMode else { return false }
        return abs(a.qsoDateTime.timeIntervalSince(b.qsoDateTime)) <= toleranceSeconds
    }

    private static func findBestMatch(
        for incoming: QSORecord,
        in existing: [QSORecord],
        toleranceSeconds: TimeInterval,
        ignorePortable: Bool
    ) -> Int? {
        var bestIdx: Int?
        var bestDiff = TimeInterval.greatestFiniteMagnitude
        for (idx, ex) in existing.enumerated() {
            if recordsMatch(ex, incoming, toleranceSeconds: toleranceSeconds, ignorePortable: ignorePortable) {
                let diff = abs(ex.qsoDateTime.timeIntervalSince(incoming.qsoDateTime))
                if diff < bestDiff {
                    bestDiff = diff
                    bestIdx = idx
                }
            }
        }
        return bestIdx
    }

    private static func mergeRecord(
        existing: QSORecord,
        incoming: QSORecord,
        policy: DuplicatePolicy
    ) -> (QSORecord, [String]) {
        if policy == .skip {
            return (existing, [])
        }
        if policy == .overwrite {
            var replaced = incoming
            replaced.id = existing.id
            replaced.createdAt = existing.createdAt
            replaced.updatedAt = Date()
            return (replaced, ["全項目上書き"])
        }

        // .fillBlanks: fill empty metadata and monotonically promote QSL flags false -> true
        var m = existing
        var changes: [String] = []

        func fillString(_ keyPath: WritableKeyPath<QSORecord, String>, label: String) {
            let cur = m[keyPath: keyPath].trimmingCharacters(in: .whitespacesAndNewlines)
            let inc = incoming[keyPath: keyPath].trimmingCharacters(in: .whitespacesAndNewlines)
            if cur.isEmpty && !inc.isEmpty {
                m[keyPath: keyPath] = incoming[keyPath: keyPath]
                changes.append(label)
            }
        }

        if m.frequencyMHz == nil, let f = incoming.frequencyMHz {
            m.frequencyMHz = f
            changes.append("周波数")
        }
        if m.txPowerWatts == nil, let p = incoming.txPowerWatts {
            m.txPowerWatts = p
            changes.append("出力")
        }

        fillString(\.operatorName, label: "名前")
        fillString(\.qth, label: "QTH")
        fillString(\.gridSquare, label: "GL")
        fillString(\.jccJcg, label: "JCC/JCG")
        fillString(\.myRig, label: "リグ")
        fillString(\.myAntenna, label: "アンテナ")
        fillString(\.myQth, label: "自局QTH")
        fillString(\.myJccJcg, label: "自局JCC/JCG")
        fillString(\.myGridSquare, label: "自局GL")
        fillString(\.myCallsign, label: "自局コール")
        fillString(\.myPotaRef, label: "自局POTA")
        fillString(\.theirPotaRef, label: "相手POTA")
        fillString(\.theirRig, label: "相手リグ")
        fillString(\.sotaRef, label: "相手SOTA")
        fillString(\.mySotaRef, label: "自局SOTA")
        fillString(\.contestId, label: "コンテスト")
        fillString(\.stxString, label: "送信No")
        fillString(\.srxString, label: "受信No")
        fillString(\.dxcc, label: "DXCC")
        fillString(\.country, label: "国名")
        fillString(\.continent, label: "大陸")
        fillString(\.ituZone, label: "ITUzone")
        fillString(\.cqZone, label: "CQzone")
        fillString(\.iota, label: "IOTA")
        fillString(\.state, label: "STATE")
        fillString(\.satName, label: "衛星")
        fillString(\.otherAward, label: "その他アワード")
        fillString(\.qslVia, label: "QSL Via")
        fillString(\.qslMessage, label: "QSL付記")
        fillString(\.remarks, label: "備考")
        fillString(\.rstSent, label: "RST(S)")
        fillString(\.rstRcvd, label: "RST(R)")

        if incoming.paperQslStatus.rank > m.paperQslStatus.rank {
            m.paperQslStatus = incoming.paperQslStatus
            if incoming.paperQslStatus == .sent {
                m.paperQslSentDate = incoming.paperQslSentDate ?? m.paperQslSentDate
                changes.append("紙QSL送")
            } else {
                changes.append("紙QSL予")
            }
        }
        if incoming.paperQslRcvdStatus.rank > m.paperQslRcvdStatus.rank {
            m.paperQslRcvdStatus = incoming.paperQslRcvdStatus
            if incoming.paperQslRcvdStatus == .received {
                m.paperQslRcvdDate = incoming.paperQslRcvdDate ?? m.paperQslRcvdDate
                changes.append("紙QSL受")
            } else {
                changes.append("紙QSL未")
            }
        }
        if incoming.eqslStatus.rank > m.eqslStatus.rank {
            m.eqslStatus = incoming.eqslStatus
            if incoming.eqslStatus == .sent {
                m.eqslSentDate = incoming.eqslSentDate ?? m.eqslSentDate
                changes.append("eQSL送")
            } else {
                changes.append("eQSL予")
            }
        }
        if incoming.eqslRcvdStatus.rank > m.eqslRcvdStatus.rank {
            m.eqslRcvdStatus = incoming.eqslRcvdStatus
            if incoming.eqslRcvdStatus == .received {
                m.eqslRcvdDate = incoming.eqslRcvdDate ?? m.eqslRcvdDate
                changes.append("eQSL受")
            } else {
                changes.append("eQSL未")
            }
        }
        if incoming.lotwStatus.rank > m.lotwStatus.rank {
            m.lotwStatus = incoming.lotwStatus
            if incoming.lotwStatus == .sent {
                m.lotwSentDate = incoming.lotwSentDate ?? m.lotwSentDate
                changes.append("LoTW送")
            } else {
                changes.append("LoTW予")
            }
        }
        if incoming.lotwRcvdStatus.rank > m.lotwRcvdStatus.rank {
            m.lotwRcvdStatus = incoming.lotwRcvdStatus
            if incoming.lotwRcvdStatus == .received {
                m.lotwRcvdDate = incoming.lotwRcvdDate ?? m.lotwRcvdDate
                changes.append("LoTW受")
            } else {
                changes.append("LoTW未")
            }
        }
        if incoming.customEqslStatus.rank > m.customEqslStatus.rank {
            m.customEqslStatus = incoming.customEqslStatus
            if incoming.customEqslStatus == .sent {
                m.customEqslSentDate = incoming.customEqslSentDate ?? m.customEqslSentDate
                changes.append("汎用電子QSL送")
            } else {
                changes.append("汎用電子QSL予")
            }
        }
        if incoming.customEqslRcvdStatus.rank > m.customEqslRcvdStatus.rank {
            m.customEqslRcvdStatus = incoming.customEqslRcvdStatus
            if incoming.customEqslRcvdStatus == .received {
                m.customEqslRcvdDate = incoming.customEqslRcvdDate ?? m.customEqslRcvdDate
                changes.append("汎用電子QSL受")
            } else {
                changes.append("汎用電子QSL未")
            }
        }

        // Extra ADIF fields
        for (k, v) in incoming.extraAdifFields where m.extraAdifFields[k] == nil {
            m.extraAdifFields[k] = v
            changes.append("拡張:\(k)")
        }

        if !changes.isEmpty {
            m.updatedAt = Date()
        }
        return (m, changes)
    }
}
