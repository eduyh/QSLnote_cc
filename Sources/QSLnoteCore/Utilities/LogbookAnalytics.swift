import Foundation

public enum AnalyticsPeriod: String, CaseIterable, Identifiable, Sendable {
    case thisWeek
    case thisMonth
    case thisYear
    case last30Days
    case all

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .all: return "全期間"
        case .thisWeek: return "今週"
        case .thisMonth: return "今月"
        case .thisYear: return "今年"
        case .last30Days: return "過去30日"
        }
    }
}

public enum QSLConfirmationCriteria: String, CaseIterable, Identifiable, Sendable {
    case any
    case paper
    case eqsl
    case lotw

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .any: return "いずれか受領"
        case .paper: return "紙QSL受領"
        case .eqsl: return "eQSL受領"
        case .lotw: return "LoTW受領"
        }
    }

    public func isConfirmed(_ qso: QSORecord) -> Bool {
        switch self {
        case .any:
            return qso.paperQslRcvd || qso.eqslRcvd || qso.lotwRcvd || qso.customEqslRcvd
        case .paper:
            return qso.paperQslRcvd
        case .eqsl:
            return qso.eqslRcvd
        case .lotw:
            return qso.lotwRcvd
        }
    }
}

public struct AnalyticsFilter: Equatable, Sendable {
    public var period: AnalyticsPeriod
    public var band: String
    public var mode: String
    public var cfmCriteria: QSLConfirmationCriteria
    public var timezone: DisplayTimezone
    public var referenceDate: Date

    public init(
        period: AnalyticsPeriod = .all,
        band: String = "すべて",
        mode: String = "すべて",
        cfmCriteria: QSLConfirmationCriteria = .any,
        timezone: DisplayTimezone = .jst,
        referenceDate: Date = Date()
    ) {
        self.period = period
        self.band = band
        self.mode = mode
        self.cfmCriteria = cfmCriteria
        self.timezone = timezone
        self.referenceDate = referenceDate
    }
}

public struct TimelineBucket: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let count: Int
}

public struct CategoryCountItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let count: Int
    public let confirmedCount: Int

    public init(id: String, label: String, count: Int, confirmedCount: Int = 0) {
        self.id = id
        self.label = label
        self.count = count
        self.confirmedCount = confirmedCount
    }
}

public struct CallsignRankItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let callsign: String
    public let qsoCount: Int
    public let bands: [String]
    public let lastQSO: Date
}

public struct BandModeMatrix: Equatable, Sendable {
    public let bands: [String]
    public let modes: [String]
    public let counts: [String: [String: Int]]
    public let bandTotals: [String: Int]
    public let modeTotals: [String: Int]
    public let grandTotal: Int

    public func count(band: String, mode: String) -> Int {
        counts[band]?[mode] ?? 0
    }
}

public struct GridLocatorStatRow: Identifiable, Equatable, Sendable {
    public let id: String
    public let grid: String
    public let qsoCount: Int
    public let confirmedCount: Int
    public let uniqueCallsigns: Int
    public let bands: [String]
    public let sampleQTH: String
    public let lastQSO: Date

    public var isConfirmed: Bool { confirmedCount > 0 }
}

public struct PeriodOverviewStats: Equatable, Sendable {
    public let thisWeekQSOs: Int
    public let thisWeekUniqueCalls: Int
    public let thisMonthQSOs: Int
    public let thisMonthUniqueCalls: Int
    public let thisYearQSOs: Int
    public let thisYearUniqueCalls: Int
    public let filteredTotalQSOs: Int
    public let filteredUniqueCalls: Int
    public let activeDays: Int
    public let timeline: [TimelineBucket]
    public let topCallsigns: [CallsignRankItem]
    public let areaCounts: [CategoryCountItem]
    public let prefectureCounts: [CategoryCountItem]
    public let prefixCounts: [CategoryCountItem]
    public let bandModeMatrix: BandModeMatrix
    public let grid4Counts: [CategoryCountItem]
    public let grid4UniqueCount: Int
    public let grid6UniqueCount: Int
}

public struct ActivationSessionRow: Identifiable, Equatable, Sendable {
    public let id: String
    public let program: AwardProgram
    public let reference: String
    public let utcDate: String
    public let qsoCount: Int
    public let requiredQSOs: Int
    public let name: String
    public let region: String
    public let altitudeMeters: Int?
    public let points: Int?
    public let bonusPoints: Int?

    public var isValid: Bool { qsoCount >= requiredQSOs }
    public var remainingQSOs: Int { max(0, requiredQSOs - qsoCount) }

    public var primaryWebURL: URL? {
        switch program {
        case .pota: return URL(string: "https://pota.app/#/park/\(reference)")
        case .sota: return URL(string: "https://sotl.as/summits/\(reference)")
        }
    }
}

public struct AwardEntityCountRow: Identifiable, Equatable, Sendable {
    public let id: String
    public let program: AwardProgram?
    public let key: String
    public let name: String
    public let region: String
    public let qsoCount: Int
    public let confirmedCount: Int
    public let altitudeMeters: Int?
    public let points: Int?
    public let lastQSO: Date

    public var primaryWebURL: URL? {
        guard let program else { return nil }
        switch program {
        case .pota: return URL(string: "https://pota.app/#/park/\(key)")
        case .sota: return URL(string: "https://sotl.as/summits/\(key)")
        }
    }
}

public struct POTASOTAStats: Equatable, Sendable {
    public let potaActivatorSessions: [ActivationSessionRow]
    public let potaUniqueActivatedParks: Int
    public let potaValidActivationCount: Int
    public let potaActivatorQSOs: Int
    public let potaHunterRows: [AwardEntityCountRow]
    public let potaHunterQSOs: Int
    public let potaP2PCount: Int

    public let sotaActivatorSessions: [ActivationSessionRow]
    public let sotaUniqueActivatedSummits: Int
    public let sotaValidActivationCount: Int
    public let sotaActivatorQSOs: Int
    public let sotaActivatorPointsTotal: Int
    public let sotaChaserRows: [AwardEntityCountRow]
    public let sotaChaserQSOs: Int
    public let sotaChaserPointsTotal: Int
    public let sotaS2SCount: Int

    public let otherAwardRows: [AwardEntityCountRow]
}

public struct AwardSlotStatus: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let sublabel: String
    public let qsoCount: Int
    public let confirmedCount: Int

    public var isWorked: Bool { qsoCount > 0 }
    public var isConfirmed: Bool { confirmedCount > 0 }
}

public struct AwardCodeStatusRow: Identifiable, Equatable, Sendable {
    public let id: String
    public let code: String
    public let areaName: String
    public let qsoCount: Int
    public let confirmedCount: Int

    public var isConfirmed: Bool { confirmedCount > 0 }
}

public struct DomesticAwardStats: Equatable, Sendable {
    public let ajdAreas: [AwardSlotStatus]
    public let ajdWorkedCount: Int
    public let ajdConfirmedCount: Int

    public let wajaPrefectures: [AwardSlotStatus]
    public let wajaWorkedCount: Int
    public let wajaConfirmedCount: Int

    public let jccRows: [AwardCodeStatusRow]
    public let jccWorkedCount: Int
    public let jccConfirmedCount: Int

    public let jcgRows: [AwardCodeStatusRow]
    public let jcgWorkedCount: Int
    public let jcgConfirmedCount: Int

    public let grid4WorkedCount: Int
    public let grid4ConfirmedCount: Int
    public let grid6WorkedCount: Int
    public let grid6ConfirmedCount: Int
    public let grid4Rows: [GridLocatorStatRow]
    public let grid6Rows: [GridLocatorStatRow]
}

public struct DXAwardStats: Equatable, Sendable {
    public let wacContinents: [AwardSlotStatus]
    public let wacWorkedCount: Int
    public let wacConfirmedCount: Int

    public let dxccRows: [CategoryCountItem]
    public let dxccWorkedCount: Int
    public let dxccConfirmedCount: Int

    public let cqZoneWorkedCount: Int
    public let cqZoneConfirmedCount: Int
    public let ituZoneWorkedCount: Int
    public let ituZoneConfirmedCount: Int

    public let iotaRows: [CategoryCountItem]
    public let iotaWorkedCount: Int
    public let iotaConfirmedCount: Int

    public let stateWorkedCount: Int
    public let stateConfirmedCount: Int

    public let satelliteRows: [CategoryCountItem]
    public let satelliteQSOs: Int
}

public struct ContestSummaryRow: Identifiable, Equatable, Sendable {
    public let id: String
    public let contestId: String
    public let firstQSO: Date
    public let lastQSO: Date
    public let totalQSOs: Int
    public let uniqueCalls: Int
    public let duplicateCount: Int
    public let multiplierCount: Int
    public let bandCounts: [CategoryCountItem]
    public let qsoIDs: [UUID]
}

public struct LogbookAnalyticsReport: Equatable, Sendable {
    public let overview: PeriodOverviewStats
    public let potaSota: POTASOTAStats
    public let domestic: DomesticAwardStats
    public let dx: DXAwardStats
    public let contests: [ContestSummaryRow]
}

public enum LogbookAnalytics {
    public static let wacOrder: [(code: String, name: String)] = [
        ("AS", "アジア"),
        ("EU", "ヨーロッパ"),
        ("NA", "北米"),
        ("SA", "南米"),
        ("OC", "オセアニア"),
        ("AF", "アフリカ")
    ]

    public static func compute(
        qsos: [QSORecord],
        filter: AnalyticsFilter = AnalyticsFilter(),
        awardCatalogByKey: [String: AwardReferenceItem] = [:]
    ) -> LogbookAnalyticsReport {
        // 1. Apply band / mode filter first (used for fixed Week / Month / Year KPIs)
        let bandModeFiltered = qsos.filter { qso in
            if filter.band != "すべて" && qso.band.lowercased() != filter.band.lowercased() {
                return false
            }
            if filter.mode != "すべて" && qso.displayMode.uppercased() != filter.mode.uppercased() && qso.mode.uppercased() != filter.mode.uppercased() {
                return false
            }
            return true
        }

        // Fixed Week / Month / Year KPIs in user's display timezone
        let weekQSOs = filterByPeriod(bandModeFiltered, period: .thisWeek, timezone: filter.timezone, referenceDate: filter.referenceDate)
        let monthQSOs = filterByPeriod(bandModeFiltered, period: .thisMonth, timezone: filter.timezone, referenceDate: filter.referenceDate)
        let yearQSOs = filterByPeriod(bandModeFiltered, period: .thisYear, timezone: filter.timezone, referenceDate: filter.referenceDate)

        // 2. Apply selected period filter for rankings, charts, awards, and contests
        let scoped = filterByPeriod(bandModeFiltered, period: filter.period, timezone: filter.timezone, referenceDate: filter.referenceDate)

        let overview = computeOverview(
            scoped: scoped,
            weekQSOs: weekQSOs,
            monthQSOs: monthQSOs,
            yearQSOs: yearQSOs,
            filter: filter
        )
        let potaSota = computePOTASOTA(scoped: scoped, cfm: filter.cfmCriteria, catalog: awardCatalogByKey)
        let domestic = computeDomestic(scoped: scoped, cfm: filter.cfmCriteria)
        let dx = computeDX(scoped: scoped, cfm: filter.cfmCriteria)
        let contests = computeContests(scoped: scoped)

        return LogbookAnalyticsReport(
            overview: overview,
            potaSota: potaSota,
            domestic: domestic,
            dx: dx,
            contests: contests
        )
    }

    /// Extracts the callsign prefix through the last digit before the trailing suffix (e.g. `JA1*YZ/P` -> `JA1`, `7K1*AA` -> `7K1`, `W6*BC` -> `W6`).
    public static func extractPrefix(forCallsign callsign: String) -> String {
        let base = RadioHelpers.baseCallsign(callsign)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        guard !base.isEmpty else { return "" }
        if let lastDigitIdx = base.lastIndex(where: { $0.isASCII && $0.isNumber }) {
            return String(base[...lastDigitIdx])
        }
        return base
    }

    /// Resolves the JARL prefecture code (`01`..`47`) from `jccJcg` first, falling back to `qth`.
    /// Checks full prefecture names (e.g. `東京都`) before short names (`京都`) to avoid substring collisions.
    public static func extractPrefectureCode(from qso: QSORecord) -> String? {
        let normalized = RadioHelpers.normalizeJCCJCG(qso.jccJcg)
        if normalized.hasPrefix("JCC ") || normalized.hasPrefix("JCG ") {
            let code = String(normalized.dropFirst(4)).trimmingCharacters(in: .whitespaces)
            if code.count >= 2 {
                let prefix = String(code.prefix(2))
                if JCCJCGResolver.prefectureShortNameByCode[prefix] != nil {
                    return prefix
                }
            }
        }

        let qth = qso.qth.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !qth.isEmpty else { return nil }

        // Pass 1: full names ("東京都", "京都府", "大阪府", "北海道", "〇〇県")
        for pref in JCCJCGResolver.allPrefectures {
            if qth.contains(pref.fullName) {
                return pref.code
            }
        }

        // Pass 2: prefix match with short names (avoid "東京都" containing "京都")
        for pref in JCCJCGResolver.allPrefectures {
            if qth.hasPrefix(pref.shortName) {
                return pref.code
            }
        }

        return nil
    }

    public static func exportContestCSV(qsos: [QSORecord], timezone: DisplayTimezone) -> String {
        let sorted = qsos.sorted { $0.qsoDateTime < $1.qsoDateTime }
        var lines: [String] = []
        lines.append("Date,Time,Callsign,Band,FreqMHz,Mode,RSTSent,RSTRcvd,STX,SRX,ContestID,QTH,GridSquare,Remarks")

        let dateFmt = DateFormatter()
        dateFmt.locale = Locale(identifier: "en_US_POSIX")
        dateFmt.timeZone = timezone.timeZone
        dateFmt.dateFormat = "yyyy-MM-dd"

        let timeFmt = DateFormatter()
        timeFmt.locale = Locale(identifier: "en_US_POSIX")
        timeFmt.timeZone = timezone.timeZone
        timeFmt.dateFormat = "HH:mm"

        for q in sorted {
            let freq = q.frequencyMHz.map { String(format: "%.3f", $0) } ?? ""
            let cols = [
                dateFmt.string(from: q.qsoDateTime),
                timeFmt.string(from: q.qsoDateTime),
                q.callsign,
                q.band,
                freq,
                q.displayMode,
                q.rstSent,
                q.rstRcvd,
                q.stxString,
                q.srxString,
                q.contestId,
                q.qth,
                q.gridSquare,
                q.remarks
            ]
            lines.append(cols.map(csvEscape).joined(separator: ","))
        }
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    // MARK: - Private Computation Helpers

    private static func filterByPeriod(
        _ qsos: [QSORecord],
        period: AnalyticsPeriod,
        timezone: DisplayTimezone,
        referenceDate: Date
    ) -> [QSORecord] {
        guard period != .all else { return qsos }

        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = timezone.timeZone
        calendar.firstWeekday = 2 // Monday

        let start: Date
        let end: Date
        switch period {
        case .all:
            return qsos
        case .thisWeek:
            guard let interval = calendar.dateInterval(of: .weekOfYear, for: referenceDate) else { return qsos }
            start = interval.start
            end = interval.end
        case .thisMonth:
            guard let interval = calendar.dateInterval(of: .month, for: referenceDate) else { return qsos }
            start = interval.start
            end = interval.end
        case .thisYear:
            guard let interval = calendar.dateInterval(of: .year, for: referenceDate) else { return qsos }
            start = interval.start
            end = interval.end
        case .last30Days:
            let todayStart = calendar.startOfDay(for: referenceDate)
            start = calendar.date(byAdding: .day, value: -29, to: todayStart) ?? todayStart
            end = calendar.date(byAdding: .day, value: 1, to: todayStart) ?? referenceDate
        }

        return qsos.filter { $0.qsoDateTime >= start && $0.qsoDateTime < end }
    }

    private static func computeOverview(
        scoped: [QSORecord],
        weekQSOs: [QSORecord],
        monthQSOs: [QSORecord],
        yearQSOs: [QSORecord],
        filter: AnalyticsFilter
    ) -> PeriodOverviewStats {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = filter.timezone.timeZone

        let uniqueDays: Set<String> = Set(scoped.map { formatLocalDay($0.qsoDateTime, timeZone: filter.timezone.timeZone) })
        let timeline = buildTimeline(scoped: scoped, period: filter.period, timezone: filter.timezone, referenceDate: filter.referenceDate)

        // Top 5 callsigns (grouped by base callsign)
        var callGroups: [String: (display: String, count: Int, bands: Set<String>, lastDate: Date)] = [:]
        for q in scoped {
            let base = RadioHelpers.baseCallsign(q.callsign).uppercased()
            guard !base.isEmpty else { continue }
            var entry = callGroups[base] ?? (display: base, count: 0, bands: [], lastDate: q.qsoDateTime)
            entry.count += 1
            if !q.band.isEmpty { entry.bands.insert(q.band) }
            if q.qsoDateTime > entry.lastDate { entry.lastDate = q.qsoDateTime }
            callGroups[base] = entry
        }
        let topCallsigns = callGroups.values
            .sorted {
                if $0.count != $1.count { return $0.count > $1.count }
                return $0.lastDate > $1.lastDate
            }
            .prefix(5)
            .map {
                CallsignRankItem(
                    id: $0.display,
                    callsign: $0.display,
                    qsoCount: $0.count,
                    bands: Array($0.bands).sorted { bandRank($0) < bandRank($1) },
                    lastQSO: $0.lastDate
                )
            }

        // Regional breakdown: JA areas + DX
        var areaCountsMap: [String: (count: Int, cfm: Int)] = [:]
        var prefCountsMap: [String: (count: Int, cfm: Int)] = [:]
        var prefixCountsMap: [String: (count: Int, cfm: Int)] = [:]
        var grid4CountsMap: [String: (count: Int, cfm: Int)] = [:]
        var grid6Set: Set<String> = []

        for q in scoped {
            let isCFM = filter.cfmCriteria.isConfirmed(q)
            let areaKey = areaBucketLabel(forCallsign: q.callsign)
            var a = areaCountsMap[areaKey] ?? (0, 0)
            a.count += 1
            if isCFM { a.cfm += 1 }
            areaCountsMap[areaKey] = a

            if let prefCode = extractPrefectureCode(from: q) {
                var p = prefCountsMap[prefCode] ?? (0, 0)
                p.count += 1
                if isCFM { p.cfm += 1 }
                prefCountsMap[prefCode] = p
            }

            let prefix = extractPrefix(forCallsign: q.callsign)
            if !prefix.isEmpty {
                var pr = prefixCountsMap[prefix] ?? (0, 0)
                pr.count += 1
                if isCFM { pr.cfm += 1 }
                prefixCountsMap[prefix] = pr
            }

            let gridParts = normalizedGridParts(from: q.gridSquare)
            if let g4 = gridParts.grid4 {
                var g = grid4CountsMap[g4] ?? (0, 0)
                g.count += 1
                if isCFM { g.cfm += 1 }
                grid4CountsMap[g4] = g
            }
            if let g6 = gridParts.grid6 {
                grid6Set.insert(g6)
            }
        }

        let areaCounts = areaCountsMap.map {
            CategoryCountItem(id: $0.key, label: $0.key, count: $0.value.count, confirmedCount: $0.value.cfm)
        }.sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            return $0.label < $1.label
        }

        let prefNameByCode = Dictionary(uniqueKeysWithValues: JCCJCGResolver.allPrefectures.map { ($0.code, $0.fullName) })
        let prefectureCounts = prefCountsMap.map {
            CategoryCountItem(
                id: $0.key,
                label: prefNameByCode[$0.key] ?? $0.key,
                count: $0.value.count,
                confirmedCount: $0.value.cfm
            )
        }.sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            return $0.id < $1.id
        }

        let prefixCounts = prefixCountsMap.map {
            CategoryCountItem(id: $0.key, label: $0.key, count: $0.value.count, confirmedCount: $0.value.cfm)
        }.sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            return $0.label < $1.label
        }

        let grid4Counts = grid4CountsMap.map {
            CategoryCountItem(id: $0.key, label: $0.key, count: $0.value.count, confirmedCount: $0.value.cfm)
        }.sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            return $0.label < $1.label
        }

        // Band x Mode Matrix
        var matrixCounts: [String: [String: Int]] = [:]
        var bandTotals: [String: Int] = [:]
        var modeTotals: [String: Int] = [:]
        var bandSet: Set<String> = []
        var modeSet: Set<String> = []

        for q in scoped {
            let b = q.band.isEmpty ? "不明" : q.band
            let m = q.displayMode.isEmpty ? "不明" : q.displayMode
            bandSet.insert(b)
            modeSet.insert(m)
            matrixCounts[b, default: [:]][m, default: 0] += 1
            bandTotals[b, default: 0] += 1
            modeTotals[m, default: 0] += 1
        }

        let sortedBands = bandSet.sorted {
            let r0 = bandRank($0)
            let r1 = bandRank($1)
            if r0 != r1 { return r0 < r1 }
            return $0 < $1
        }
        let sortedModes = modeSet.sorted { a, b in
            let ia = RadioHelpers.commonModes.firstIndex(of: a) ?? 999
            let ib = RadioHelpers.commonModes.firstIndex(of: b) ?? 999
            if ia != ib { return ia < ib }
            return a < b
        }

        let matrix = BandModeMatrix(
            bands: sortedBands,
            modes: sortedModes,
            counts: matrixCounts,
            bandTotals: bandTotals,
            modeTotals: modeTotals,
            grandTotal: scoped.count
        )

        return PeriodOverviewStats(
            thisWeekQSOs: weekQSOs.count,
            thisWeekUniqueCalls: uniqueBaseCallCount(weekQSOs),
            thisMonthQSOs: monthQSOs.count,
            thisMonthUniqueCalls: uniqueBaseCallCount(monthQSOs),
            thisYearQSOs: yearQSOs.count,
            thisYearUniqueCalls: uniqueBaseCallCount(yearQSOs),
            filteredTotalQSOs: scoped.count,
            filteredUniqueCalls: uniqueBaseCallCount(scoped),
            activeDays: uniqueDays.count,
            timeline: timeline,
            topCallsigns: Array(topCallsigns),
            areaCounts: areaCounts,
            prefectureCounts: prefectureCounts,
            prefixCounts: prefixCounts,
            bandModeMatrix: matrix,
            grid4Counts: grid4Counts,
            grid4UniqueCount: grid4CountsMap.count,
            grid6UniqueCount: grid6Set.count
        )
    }

    private static func buildTimeline(
        scoped: [QSORecord],
        period: AnalyticsPeriod,
        timezone: DisplayTimezone,
        referenceDate: Date
    ) -> [TimelineBucket] {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = timezone.timeZone
        cal.firstWeekday = 2

        let dayFmt = DateFormatter()
        dayFmt.locale = Locale(identifier: "en_US_POSIX")
        dayFmt.timeZone = timezone.timeZone

        switch period {
        case .thisWeek:
            guard let interval = cal.dateInterval(of: .weekOfYear, for: referenceDate) else { return [] }
            let dayLabels = ["月", "火", "水", "木", "金", "土", "日"]
            var counts = Array(repeating: 0, count: 7)
            for q in scoped {
                let offset = cal.dateComponents([.day], from: interval.start, to: cal.startOfDay(for: q.qsoDateTime)).day ?? -1
                if (0..<7).contains(offset) { counts[offset] += 1 }
            }
            return (0..<7).map { i in
                TimelineBucket(id: "w-\(i)", label: dayLabels[i], count: counts[i])
            }

        case .thisMonth:
            guard let range = cal.range(of: .day, in: .month, for: referenceDate) else { return [] }
            var countsByDay: [Int: Int] = [:]
            for q in scoped {
                let d = cal.component(.day, from: q.qsoDateTime)
                countsByDay[d, default: 0] += 1
            }
            return range.map { day in
                TimelineBucket(id: "m-\(day)", label: "\(day)", count: countsByDay[day] ?? 0)
            }

        case .thisYear:
            var countsByMonth: [Int: Int] = [:]
            for q in scoped {
                let m = cal.component(.month, from: q.qsoDateTime)
                countsByMonth[m, default: 0] += 1
            }
            return (1...12).map { m in
                TimelineBucket(id: "y-\(m)", label: "\(m)月", count: countsByMonth[m] ?? 0)
            }

        case .last30Days:
            let todayStart = cal.startOfDay(for: referenceDate)
            dayFmt.dateFormat = "M/d"
            var countsByKey: [String: Int] = [:]
            for q in scoped {
                let k = formatLocalDay(q.qsoDateTime, timeZone: timezone.timeZone)
                countsByKey[k, default: 0] += 1
            }
            return (0..<30).reversed().compactMap { ago in
                guard let day = cal.date(byAdding: .day, value: -ago, to: todayStart) else { return nil }
                let k = formatLocalDay(day, timeZone: timezone.timeZone)
                return TimelineBucket(id: k, label: dayFmt.string(from: day), count: countsByKey[k] ?? 0)
            }

        case .all:
            dayFmt.dateFormat = "yyyy-MM"
            var countsByYM: [String: Int] = [:]
            for q in scoped {
                let k = dayFmt.string(from: q.qsoDateTime)
                countsByYM[k, default: 0] += 1
            }
            let sortedKeys = countsByYM.keys.sorted().suffix(12)
            return sortedKeys.map { k in
                TimelineBucket(id: k, label: k.replacingOccurrences(of: "-", with: "/"), count: countsByYM[k] ?? 0)
            }
        }
    }

    private static func computePOTASOTA(
        scoped: [QSORecord],
        cfm: QSLConfirmationCriteria,
        catalog: [String: AwardReferenceItem]
    ) -> POTASOTAStats {
        struct SessionAccum {
            let ref: String
            let utcDate: String
            var count: Int = 0
        }
        struct EntityAccum {
            let ref: String
            var count: Int = 0
            var confirmed: Int = 0
            var lastDate: Date
        }

        var potaSessions: [String: SessionAccum] = [:]
        var potaActQSOs = 0
        var potaActParks: Set<String> = []
        var potaHunter: [String: EntityAccum] = [:]
        var potaHunterQSOs = 0
        var potaP2P = 0

        var sotaSessions: [String: SessionAccum] = [:]
        var sotaActQSOs = 0
        var sotaActSummits: Set<String> = []
        var sotaChaser: [String: EntityAccum] = [:]
        var sotaChaserQSOs = 0
        var sotaS2S = 0

        var otherAwards: [String: EntityAccum] = [:]

        for q in scoped {
            let utcDay = formatUTCDay(q.qsoDateTime)
            let isCFM = cfm.isConfirmed(q)

            let myPota = q.myPotaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            let theirPota = q.theirPotaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            if !myPota.isEmpty {
                potaActQSOs += 1
                potaActParks.insert(myPota)
                let key = "\(myPota)|\(utcDay)"
                var s = potaSessions[key] ?? SessionAccum(ref: myPota, utcDate: utcDay)
                s.count += 1
                potaSessions[key] = s
            }
            if !theirPota.isEmpty {
                potaHunterQSOs += 1
                var e = potaHunter[theirPota] ?? EntityAccum(ref: theirPota, lastDate: q.qsoDateTime)
                e.count += 1
                if isCFM { e.confirmed += 1 }
                if q.qsoDateTime > e.lastDate { e.lastDate = q.qsoDateTime }
                potaHunter[theirPota] = e
            }
            if !myPota.isEmpty && !theirPota.isEmpty {
                potaP2P += 1
            }

            let mySota = q.mySotaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            let theirSota = q.sotaRef.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            if !mySota.isEmpty {
                sotaActQSOs += 1
                sotaActSummits.insert(mySota)
                let key = "\(mySota)|\(utcDay)"
                var s = sotaSessions[key] ?? SessionAccum(ref: mySota, utcDate: utcDay)
                s.count += 1
                sotaSessions[key] = s
            }
            if !theirSota.isEmpty {
                sotaChaserQSOs += 1
                var e = sotaChaser[theirSota] ?? EntityAccum(ref: theirSota, lastDate: q.qsoDateTime)
                e.count += 1
                if isCFM { e.confirmed += 1 }
                if q.qsoDateTime > e.lastDate { e.lastDate = q.qsoDateTime }
                sotaChaser[theirSota] = e
            }
            if !mySota.isEmpty && !theirSota.isEmpty {
                sotaS2S += 1
            }

            let other = q.otherAward.trimmingCharacters(in: .whitespacesAndNewlines)
            if !other.isEmpty {
                var e = otherAwards[other] ?? EntityAccum(ref: other, lastDate: q.qsoDateTime)
                e.count += 1
                if isCFM { e.confirmed += 1 }
                if q.qsoDateTime > e.lastDate { e.lastDate = q.qsoDateTime }
                otherAwards[other] = e
            }
        }

        let potaSessionRows = potaSessions.values.map { s -> ActivationSessionRow in
            let meta = catalog["pota:\(s.ref)"]
            return ActivationSessionRow(
                id: "pota-\(s.ref)-\(s.utcDate)",
                program: .pota,
                reference: s.ref,
                utcDate: s.utcDate,
                qsoCount: s.count,
                requiredQSOs: 10,
                name: meta?.name ?? "",
                region: meta?.region ?? "",
                altitudeMeters: nil,
                points: nil,
                bonusPoints: nil
            )
        }.sorted {
            if $0.utcDate != $1.utcDate { return $0.utcDate > $1.utcDate }
            return $0.reference < $1.reference
        }

        let sotaSessionRows = sotaSessions.values.map { s -> ActivationSessionRow in
            let meta = catalog["sota:\(s.ref)"]
            return ActivationSessionRow(
                id: "sota-\(s.ref)-\(s.utcDate)",
                program: .sota,
                reference: s.ref,
                utcDate: s.utcDate,
                qsoCount: s.count,
                requiredQSOs: 4,
                name: meta?.name ?? "",
                region: meta?.region ?? "",
                altitudeMeters: meta?.altitudeMeters,
                points: meta?.points,
                bonusPoints: meta?.bonusPoints
            )
        }.sorted {
            if $0.utcDate != $1.utcDate { return $0.utcDate > $1.utcDate }
            return $0.reference < $1.reference
        }

        let potaHunterRows = potaHunter.values.map { e -> AwardEntityCountRow in
            let meta = catalog["pota:\(e.ref)"]
            return AwardEntityCountRow(
                id: "ph-\(e.ref)",
                program: .pota,
                key: e.ref,
                name: meta?.name ?? "",
                region: meta?.region ?? "",
                qsoCount: e.count,
                confirmedCount: e.confirmed,
                altitudeMeters: nil,
                points: nil,
                lastQSO: e.lastDate
            )
        }.sorted {
            if $0.qsoCount != $1.qsoCount { return $0.qsoCount > $1.qsoCount }
            return $0.key < $1.key
        }

        let sotaChaserRows = sotaChaser.values.map { e -> AwardEntityCountRow in
            let meta = catalog["sota:\(e.ref)"]
            return AwardEntityCountRow(
                id: "sc-\(e.ref)",
                program: .sota,
                key: e.ref,
                name: meta?.name ?? "",
                region: meta?.region ?? "",
                qsoCount: e.count,
                confirmedCount: e.confirmed,
                altitudeMeters: meta?.altitudeMeters,
                points: meta?.points,
                lastQSO: e.lastDate
            )
        }.sorted {
            if $0.qsoCount != $1.qsoCount { return $0.qsoCount > $1.qsoCount }
            return $0.key < $1.key
        }

        let otherAwardRows = otherAwards.values.map { e in
            AwardEntityCountRow(
                id: "oa-\(e.ref)",
                program: nil,
                key: e.ref,
                name: "",
                region: "",
                qsoCount: e.count,
                confirmedCount: e.confirmed,
                altitudeMeters: nil,
                points: nil,
                lastQSO: e.lastDate
            )
        }.sorted {
            if $0.qsoCount != $1.qsoCount { return $0.qsoCount > $1.qsoCount }
            return $0.key < $1.key
        }

        let sotaActValid = sotaSessionRows.filter(\.isValid)
        let sotaActPoints = sotaActValid.compactMap(\.points).reduce(0, +)
        let sotaChaserPoints = sotaChaserRows.compactMap(\.points).reduce(0, +)

        return POTASOTAStats(
            potaActivatorSessions: potaSessionRows,
            potaUniqueActivatedParks: potaActParks.count,
            potaValidActivationCount: potaSessionRows.filter(\.isValid).count,
            potaActivatorQSOs: potaActQSOs,
            potaHunterRows: potaHunterRows,
            potaHunterQSOs: potaHunterQSOs,
            potaP2PCount: potaP2P,
            sotaActivatorSessions: sotaSessionRows,
            sotaUniqueActivatedSummits: sotaActSummits.count,
            sotaValidActivationCount: sotaActValid.count,
            sotaActivatorQSOs: sotaActQSOs,
            sotaActivatorPointsTotal: sotaActPoints,
            sotaChaserRows: sotaChaserRows,
            sotaChaserQSOs: sotaChaserQSOs,
            sotaChaserPointsTotal: sotaChaserPoints,
            sotaS2SCount: sotaS2S,
            otherAwardRows: otherAwardRows
        )
    }

    private static func computeDomestic(scoped: [QSORecord], cfm: QSLConfirmationCriteria) -> DomesticAwardStats {
        struct GridAccum {
            var qso: Int = 0
            var cfm: Int = 0
            var calls: Set<String> = []
            var bands: Set<String> = []
            var sampleQTH: String = ""
            var lastQSO: Date
        }

        var ajdCounts: [Int: (qso: Int, cfm: Int)] = [:]
        var wajaCounts: [String: (qso: Int, cfm: Int)] = [:]
        var jccCounts: [String: (qso: Int, cfm: Int)] = [:]
        var jcgCounts: [String: (qso: Int, cfm: Int)] = [:]
        var gl4Map: [String: GridAccum] = [:]
        var gl6Map: [String: GridAccum] = [:]

        for q in scoped {
            let isCFM = cfm.isConfirmed(q)

            if let areaDigit = domesticAreaDigit(forCallsign: q.callsign) {
                var a = ajdCounts[areaDigit] ?? (0, 0)
                a.qso += 1
                if isCFM { a.cfm += 1 }
                ajdCounts[areaDigit] = a
            }

            if let prefCode = extractPrefectureCode(from: q) {
                var w = wajaCounts[prefCode] ?? (0, 0)
                w.qso += 1
                if isCFM { w.cfm += 1 }
                wajaCounts[prefCode] = w
            }

            let normCode = RadioHelpers.normalizeJCCJCG(q.jccJcg)
            if normCode.hasPrefix("JCC ") {
                let code = String(normCode.dropFirst(4)).trimmingCharacters(in: .whitespaces)
                if !code.isEmpty {
                    var c = jccCounts[code] ?? (0, 0)
                    c.qso += 1
                    if isCFM { c.cfm += 1 }
                    jccCounts[code] = c
                }
            } else if normCode.hasPrefix("JCG ") {
                let code = String(normCode.dropFirst(4)).trimmingCharacters(in: .whitespaces)
                if !code.isEmpty {
                    var g = jcgCounts[code] ?? (0, 0)
                    g.qso += 1
                    if isCFM { g.cfm += 1 }
                    jcgCounts[code] = g
                }
            }

            let gridParts = normalizedGridParts(from: q.gridSquare)
            let baseCall = RadioHelpers.baseCallsign(q.callsign).uppercased()
            let band = q.band.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedQTH = q.qth.trimmingCharacters(in: .whitespacesAndNewlines)

            if let k4 = gridParts.grid4 {
                var acc = gl4Map[k4] ?? GridAccum(lastQSO: q.qsoDateTime)
                acc.qso += 1
                if isCFM { acc.cfm += 1 }
                if !baseCall.isEmpty { acc.calls.insert(baseCall) }
                if !band.isEmpty { acc.bands.insert(band) }
                if !trimmedQTH.isEmpty && (acc.sampleQTH.isEmpty || q.qsoDateTime >= acc.lastQSO) {
                    acc.sampleQTH = trimmedQTH
                }
                if q.qsoDateTime > acc.lastQSO { acc.lastQSO = q.qsoDateTime }
                gl4Map[k4] = acc
            }
            if let k6 = gridParts.grid6 {
                var acc = gl6Map[k6] ?? GridAccum(lastQSO: q.qsoDateTime)
                acc.qso += 1
                if isCFM { acc.cfm += 1 }
                if !baseCall.isEmpty { acc.calls.insert(baseCall) }
                if !band.isEmpty { acc.bands.insert(band) }
                if !trimmedQTH.isEmpty && (acc.sampleQTH.isEmpty || q.qsoDateTime >= acc.lastQSO) {
                    acc.sampleQTH = trimmedQTH
                }
                if q.qsoDateTime > acc.lastQSO { acc.lastQSO = q.qsoDateTime }
                gl6Map[k6] = acc
            }
        }

        let ajdOrder = [1, 2, 3, 4, 5, 6, 7, 8, 9, 0]
        let ajdAreas: [AwardSlotStatus] = ajdOrder.map { digit in
            let ref = RadioHelpers.japanCallAreas.first(where: { $0.id == digit })
            let counts = ajdCounts[digit] ?? (0, 0)
            return AwardSlotStatus(
                id: "\(digit)",
                label: "\(digit)エリア",
                sublabel: ref?.regionName ?? "",
                qsoCount: counts.qso,
                confirmedCount: counts.cfm
            )
        }

        let wajaPrefectures = JCCJCGResolver.allPrefectures.map { pref -> AwardSlotStatus in
            let counts = wajaCounts[pref.code] ?? (0, 0)
            return AwardSlotStatus(
                id: pref.code,
                label: pref.fullName,
                sublabel: pref.code,
                qsoCount: counts.qso,
                confirmedCount: counts.cfm
            )
        }

        let jccRows = jccCounts.keys.sorted().map { code -> AwardCodeStatusRow in
            let info = JCCJCGResolver.lookupByCode("JCC \(code)")
            let counts = jccCounts[code] ?? (0, 0)
            return AwardCodeStatusRow(
                id: "JCC-\(code)",
                code: "JCC \(code)",
                areaName: info?.fullDisplayName ?? "",
                qsoCount: counts.qso,
                confirmedCount: counts.cfm
            )
        }

        let jcgRows = jcgCounts.keys.sorted().map { code -> AwardCodeStatusRow in
            let info = JCCJCGResolver.lookupByCode("JCG \(code)")
            let counts = jcgCounts[code] ?? (0, 0)
            return AwardCodeStatusRow(
                id: "JCG-\(code)",
                code: "JCG \(code)",
                areaName: info?.fullDisplayName ?? "",
                qsoCount: counts.qso,
                confirmedCount: counts.cfm
            )
        }

        let grid4Rows = gl4Map.map { key, acc in
            GridLocatorStatRow(
                id: "gl4-\(key)",
                grid: key,
                qsoCount: acc.qso,
                confirmedCount: acc.cfm,
                uniqueCallsigns: acc.calls.count,
                bands: Array(acc.bands).sorted { bandRank($0) < bandRank($1) },
                sampleQTH: acc.sampleQTH,
                lastQSO: acc.lastQSO
            )
        }.sorted {
            if $0.qsoCount != $1.qsoCount { return $0.qsoCount > $1.qsoCount }
            return $0.grid < $1.grid
        }

        let grid6Rows = gl6Map.map { key, acc in
            GridLocatorStatRow(
                id: "gl6-\(key)",
                grid: key,
                qsoCount: acc.qso,
                confirmedCount: acc.cfm,
                uniqueCallsigns: acc.calls.count,
                bands: Array(acc.bands).sorted { bandRank($0) < bandRank($1) },
                sampleQTH: acc.sampleQTH,
                lastQSO: acc.lastQSO
            )
        }.sorted {
            if $0.qsoCount != $1.qsoCount { return $0.qsoCount > $1.qsoCount }
            return $0.grid < $1.grid
        }

        return DomesticAwardStats(
            ajdAreas: ajdAreas,
            ajdWorkedCount: ajdAreas.filter(\.isWorked).count,
            ajdConfirmedCount: ajdAreas.filter(\.isConfirmed).count,
            wajaPrefectures: wajaPrefectures,
            wajaWorkedCount: wajaPrefectures.filter(\.isWorked).count,
            wajaConfirmedCount: wajaPrefectures.filter(\.isConfirmed).count,
            jccRows: jccRows,
            jccWorkedCount: jccRows.count,
            jccConfirmedCount: jccRows.filter(\.isConfirmed).count,
            jcgRows: jcgRows,
            jcgWorkedCount: jcgRows.count,
            jcgConfirmedCount: jcgRows.filter(\.isConfirmed).count,
            grid4WorkedCount: grid4Rows.count,
            grid4ConfirmedCount: grid4Rows.filter(\.isConfirmed).count,
            grid6WorkedCount: grid6Rows.count,
            grid6ConfirmedCount: grid6Rows.filter(\.isConfirmed).count,
            grid4Rows: grid4Rows,
            grid6Rows: grid6Rows
        )
    }

    private static func computeDX(scoped: [QSORecord], cfm: QSLConfirmationCriteria) -> DXAwardStats {
        var contCounts: [String: (qso: Int, cfm: Int)] = [:]
        var dxccCounts: [String: (label: String, qso: Int, cfm: Int)] = [:]
        var cqZones: [String: Bool] = [:]
        var ituZones: [String: Bool] = [:]
        var iotaCounts: [String: (qso: Int, cfm: Int)] = [:]
        var states: [String: Bool] = [:]
        var satCounts: [String: (qso: Int, cfm: Int)] = [:]
        var satTotal = 0

        for q in scoped {
            let isCFM = cfm.isConfirmed(q)

            let cont = q.continent.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            if !cont.isEmpty {
                var c = contCounts[cont] ?? (0, 0)
                c.qso += 1
                if isCFM { c.cfm += 1 }
                contCounts[cont] = c
            }

            let dxcc = q.dxcc.trimmingCharacters(in: .whitespacesAndNewlines)
            let country = q.country.trimmingCharacters(in: .whitespacesAndNewlines)
            let entityKey = !dxcc.isEmpty ? dxcc : country.uppercased()
            if !entityKey.isEmpty {
                let label: String
                if !country.isEmpty && !dxcc.isEmpty {
                    label = "\(country) (\(dxcc))"
                } else if !country.isEmpty {
                    label = country
                } else {
                    label = "DXCC \(dxcc)"
                }
                var d = dxccCounts[entityKey] ?? (label: label, qso: 0, cfm: 0)
                if d.label.hasPrefix("DXCC ") && !country.isEmpty {
                    d.label = "\(country) (\(dxcc))"
                }
                d.qso += 1
                if isCFM { d.cfm += 1 }
                dxccCounts[entityKey] = d
            }

            let cq = q.cqZone.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cq.isEmpty { cqZones[cq] = (cqZones[cq] ?? false) || isCFM }

            let itu = q.ituZone.trimmingCharacters(in: .whitespacesAndNewlines)
            if !itu.isEmpty { ituZones[itu] = (ituZones[itu] ?? false) || isCFM }

            let iota = q.iota.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            if !iota.isEmpty {
                var i = iotaCounts[iota] ?? (0, 0)
                i.qso += 1
                if isCFM { i.cfm += 1 }
                iotaCounts[iota] = i
            }

            let state = q.state.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            if !state.isEmpty { states[state] = (states[state] ?? false) || isCFM }

            let sat = q.satName.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            if !sat.isEmpty {
                satTotal += 1
                var s = satCounts[sat] ?? (0, 0)
                s.qso += 1
                if isCFM { s.cfm += 1 }
                satCounts[sat] = s
            }
        }

        let wacSlots = wacOrder.map { entry -> AwardSlotStatus in
            let counts = contCounts[entry.code] ?? (0, 0)
            return AwardSlotStatus(
                id: entry.code,
                label: entry.code,
                sublabel: entry.name,
                qsoCount: counts.qso,
                confirmedCount: counts.cfm
            )
        }

        let dxccRows = dxccCounts.map {
            CategoryCountItem(id: $0.key, label: $0.value.label, count: $0.value.qso, confirmedCount: $0.value.cfm)
        }.sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            return $0.label < $1.label
        }

        let iotaRows = iotaCounts.map {
            CategoryCountItem(id: $0.key, label: $0.key, count: $0.value.qso, confirmedCount: $0.value.cfm)
        }.sorted { $0.label < $1.label }

        let satRows = satCounts.map {
            CategoryCountItem(id: $0.key, label: $0.key, count: $0.value.qso, confirmedCount: $0.value.cfm)
        }.sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            return $0.label < $1.label
        }

        return DXAwardStats(
            wacContinents: wacSlots,
            wacWorkedCount: wacSlots.filter(\.isWorked).count,
            wacConfirmedCount: wacSlots.filter(\.isConfirmed).count,
            dxccRows: dxccRows,
            dxccWorkedCount: dxccRows.count,
            dxccConfirmedCount: dxccRows.filter { $0.confirmedCount > 0 }.count,
            cqZoneWorkedCount: cqZones.count,
            cqZoneConfirmedCount: cqZones.values.filter { $0 }.count,
            ituZoneWorkedCount: ituZones.count,
            ituZoneConfirmedCount: ituZones.values.filter { $0 }.count,
            iotaRows: iotaRows,
            iotaWorkedCount: iotaRows.count,
            iotaConfirmedCount: iotaRows.filter { $0.confirmedCount > 0 }.count,
            stateWorkedCount: states.count,
            stateConfirmedCount: states.values.filter { $0 }.count,
            satelliteRows: satRows,
            satelliteQSOs: satTotal
        )
    }

    private static func computeContests(scoped: [QSORecord]) -> [ContestSummaryRow] {
        var groups: [String: [QSORecord]] = [:]
        for q in scoped {
            let cid = q.contestId.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cid.isEmpty else { continue }
            groups[cid, default: []].append(q)
        }

        return groups.map { (cid, records) -> ContestSummaryRow in
            let sorted = records.sorted { $0.qsoDateTime < $1.qsoDateTime }
            let first = sorted.first!.qsoDateTime
            let last = sorted.last!.qsoDateTime

            var uniqueCalls: Set<String> = []
            var seenKeys: Set<String> = []
            var dupes = 0
            var mults: Set<String> = []
            var bandMap: [String: Int] = [:]

            for q in sorted {
                let base = RadioHelpers.baseCallsign(q.callsign).uppercased()
                if !base.isEmpty { uniqueCalls.insert(base) }
                let dupKey = "\(base)|\(q.band.lowercased())|\(q.displayMode.uppercased())"
                if !seenKeys.insert(dupKey).inserted {
                    dupes += 1
                }
                let srx = q.srxString.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                if !srx.isEmpty { mults.insert(srx) }
                let band = q.band.isEmpty ? "不明" : q.band
                bandMap[band, default: 0] += 1
            }

            let bandCounts = bandMap.map { CategoryCountItem(id: $0.key, label: $0.key, count: $0.value) }
                .sorted { bandRank($0.label) < bandRank($1.label) }

            return ContestSummaryRow(
                id: cid,
                contestId: cid,
                firstQSO: first,
                lastQSO: last,
                totalQSOs: sorted.count,
                uniqueCalls: uniqueCalls.count,
                duplicateCount: dupes,
                multiplierCount: mults.count,
                bandCounts: bandCounts,
                qsoIDs: sorted.map(\.id)
            )
        }.sorted {
            if $0.lastQSO != $1.lastQSO { return $0.lastQSO > $1.lastQSO }
            return $0.contestId < $1.contestId
        }
    }

    private static func normalizedGridParts(from raw: String) -> (grid4: String?, grid6: String?) {
        let chars = Array(raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased())
        guard chars.count >= 4 else { return (nil, nil) }
        guard ("A"..."R").contains(chars[0]),
              ("A"..."R").contains(chars[1]),
              ("0"..."9").contains(chars[2]),
              ("0"..."9").contains(chars[3]) else {
            return (nil, nil)
        }
        let g4 = String(chars[0..<4])
        var g6: String? = nil
        if chars.count >= 6,
           ("A"..."X").contains(chars[4]),
           ("A"..."X").contains(chars[5]) {
            g6 = String(chars[0..<6])
        }
        return (g4, g6)
    }

    private static func bandRank(_ band: String) -> Int {
        RadioHelpers.bandNames.firstIndex(where: { $0.lowercased() == band.lowercased() }) ?? Int.max
    }

    private static func domesticAreaDigit(forCallsign callsign: String) -> Int? {
        let key = RadioHelpers.jarlBureauSortKey(forCallsign: callsign)
        guard !key.isOverseas else { return nil }
        return key.areaRank == 10 ? 0 : key.areaRank
    }

    private static func areaBucketLabel(forCallsign callsign: String) -> String {
        if let d = domesticAreaDigit(forCallsign: callsign) {
            return "\(d)エリア"
        }
        return "DX (海外)"
    }

    private static func uniqueBaseCallCount(_ qsos: [QSORecord]) -> Int {
        var set: Set<String> = []
        for q in qsos {
            let base = RadioHelpers.baseCallsign(q.callsign).uppercased()
            if !base.isEmpty { set.insert(base) }
        }
        return set.count
    }

    private static func formatLocalDay(_ date: Date, timeZone: TimeZone) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = timeZone
        df.dateFormat = "yyyy-MM-dd"
        return df.string(from: date)
    }

    private static func formatUTCDay(_ date: Date) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    private static func csvEscape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}
