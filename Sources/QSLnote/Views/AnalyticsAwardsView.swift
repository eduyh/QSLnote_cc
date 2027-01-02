import SwiftUI
import AppKit
import UniformTypeIdentifiers
import QSLnoteCore
import QSLnoteShared

public struct AnalyticsAwardsView: View {
    @Bindable var store: LogbookStore

    @ViewState private var selectedTab: Int = 0
    @ViewState private var period: AnalyticsPeriod = .thisMonth
    @ViewState private var selectedBand: String = "すべて"
    @ViewState private var selectedMode: String = "すべて"
    @ViewState private var cfmCriteria: QSLConfirmationCriteria = .any

    public init(store: LogbookStore) {
        self.store = store
    }

    private var report: LogbookAnalyticsReport {
        _ = store.jarlJCCUpdateService.datasetVersion
        let filter = AnalyticsFilter(
            period: period,
            band: selectedBand,
            mode: selectedMode,
            cfmCriteria: cfmCriteria,
            timezone: store.stationProfile.displayTimezone,
            referenceDate: Date()
        )
        return LogbookAnalytics.compute(
            qsos: store.qsos,
            filter: filter,
            awardCatalogByKey: store.awardCatalogService.catalogByKey
        )
    }

    public var body: some View {
        let currentReport = report
        VStack(spacing: 0) {
            // Header tabs
            HStack(spacing: 12) {
                Picker("集計種別", selection: $selectedTab) {
                    Text("概要・ランキング").tag(0)
                    Text("POTA・SOTA").tag(1)
                    Text("国内アワード").tag(2)
                    Text("DX・海外").tag(3)
                    Text("コンテスト").tag(4)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 680)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.bar)

            Divider()

            // Shared filter bar
            HStack(spacing: 10) {
                Picker("期間", selection: $period) {
                    ForEach(AnalyticsPeriod.allCases) { p in
                        Text(p.displayName).tag(p)
                    }
                }
                .frame(width: 150)

                Picker("バンド", selection: $selectedBand) {
                    ForEach(store.availableBands, id: \.self) { b in
                        Text(b).tag(b)
                    }
                }
                .frame(width: 120)

                Picker("モード", selection: $selectedMode) {
                    ForEach(store.availableModes, id: \.self) { m in
                        Text(m).tag(m)
                    }
                }
                .frame(width: 120)

                Picker("CFM(確認)", selection: $cfmCriteria) {
                    ForEach(QSLConfirmationCriteria.allCases) { c in
                        Text(c.displayName).tag(c)
                    }
                }
                .frame(width: 175)
                .help("CFM (Confirmed) = QSLカードや電子QSL（eQSL / LoTW等）で受領確認が取れた交信数。WKD (Worked) = 交信済みの数。")

                Spacer()

                Text("対象: \(currentReport.overview.filteredTotalQSOs) QSO / \(currentReport.overview.filteredUniqueCalls) 局")
                    .appFont(.caption, monospacedDigit: true)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)

            Divider()

            if store.qsos.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "chart.bar.xaxis")
                        .appFont(size: 42)
                        .foregroundStyle(.secondary)
                    Text("交信ログがまだありません")
                        .appFont(.headline)
                    Text("「ログ入力」から交信を記録するか、サンプルデータを読み込むと各種集計・アワード進捗が表示されます。")
                        .appFont(.callout)
                        .foregroundStyle(.secondary)
                    Button("サンプルデータを読み込む") {
                        store.loadSampleData()
                    }
                    .buttonStyle(.bordered)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                switch selectedTab {
                case 0:
                    OverviewRankingTab(overview: currentReport.overview, period: period)
                case 1:
                    POTASOTASummaryTab(store: store, stats: currentReport.potaSota)
                case 2:
                    DomesticAwardsTab(stats: currentReport.domestic)
                case 3:
                    DXAwardsTab(stats: currentReport.dx)
                default:
                    ContestSummaryTab(store: store, contests: currentReport.contests)
                }
            }
        }
        .navigationTitle("アワード・集計")
        .onAppear {
            store.awardCatalogService.loadFromDiskCacheIfNeeded()
        }
    }
}

// MARK: - Shared UI Components

private struct AnalyticsKPICard: View {
    let title: String
    let value: String
    let subtitle: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .appFont(.caption2, weight: .bold)
                .foregroundStyle(.secondary)
            Text(value)
                .appFont(.title2, weight: .bold, design: .monospaced)
                .foregroundStyle(color)
            Text(subtitle)
                .appFont(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - Tab 0: Overview & Rankings

private struct OverviewRankingTab: View {
    let overview: PeriodOverviewStats
    let period: AnalyticsPeriod

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Period KPI Strip
                HStack(spacing: 10) {
                    AnalyticsKPICard(
                        title: "今週の交信 (月〜日)",
                        value: "\(overview.thisWeekQSOs)",
                        subtitle: "ユニーク \(overview.thisWeekUniqueCalls) 局",
                        color: .blue
                    )
                    AnalyticsKPICard(
                        title: "今月の交信",
                        value: "\(overview.thisMonthQSOs)",
                        subtitle: "ユニーク \(overview.thisMonthUniqueCalls) 局",
                        color: .green
                    )
                    AnalyticsKPICard(
                        title: "今年の交信",
                        value: "\(overview.thisYearQSOs)",
                        subtitle: "ユニーク \(overview.thisYearUniqueCalls) 局",
                        color: .orange
                    )
                    AnalyticsKPICard(
                        title: "選択期間 (\(period.displayName))",
                        value: "\(overview.filteredTotalQSOs)",
                        subtitle: "ユニーク \(overview.filteredUniqueCalls) 局 / 運用 \(overview.activeDays) 日",
                        color: .primary
                    )
                }

                // Trend Bar Chart
                GroupBox("交信数推移 (\(period.displayName))") {
                    TrendBarChartView(buckets: overview.timeline)
                        .frame(height: 150)
                        .padding(.vertical, 4)
                }

                // Rankings 2x2 grid: Top 5 Callsigns / Regions / Prefixes / GL
                HStack(alignment: .top, spacing: 12) {
                    GroupBox("交信トップ5 (コールサイン)") {
                        if overview.topCallsigns.isEmpty {
                            Text("該当データなし").appFont(.caption).foregroundStyle(.secondary).padding(8)
                        } else {
                            VStack(spacing: 6) {
                                ForEach(Array(overview.topCallsigns.enumerated()), id: \.element.id) { idx, item in
                                    HStack(spacing: 8) {
                                        Text("\(idx + 1)")
                                            .appFont(.caption, weight: .bold, monospacedDigit: true)
                                            .frame(width: 20)
                                            .foregroundStyle(idx == 0 ? .orange : .secondary)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(item.callsign)
                                                .appFont(.callout, weight: .bold, design: .monospaced)
                                            if !item.bands.isEmpty {
                                                Text(item.bands.joined(separator: " "))
                                                    .appFont(.caption2)
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(1)
                                            }
                                        }
                                        Spacer()
                                        Text("\(item.qsoCount) QSO")
                                            .appFont(.caption, weight: .bold, design: .monospaced)
                                    }
                                    if idx < overview.topCallsigns.count - 1 {
                                        Divider()
                                    }
                                }
                            }
                            .padding(4)
                        }
                    }
                    .frame(maxWidth: .infinity)

                    GroupBox("地域別集計 (エリア / 都道府県)") {
                        VStack(alignment: .leading, spacing: 8) {
                            let maxArea = max(1, overview.areaCounts.map(\.count).max() ?? 1)
                            ForEach(overview.areaCounts.prefix(11)) { item in
                                countBarRow(label: item.label, count: item.count, cfm: item.confirmedCount, maxCount: maxArea, color: .blue)
                            }
                            if !overview.prefectureCounts.isEmpty {
                                Divider().padding(.vertical, 2)
                                Text("都道府県 トップ10")
                                    .appFont(.caption2, weight: .bold)
                                    .foregroundStyle(.secondary)
                                let maxPref = max(1, overview.prefectureCounts.map(\.count).max() ?? 1)
                                ForEach(overview.prefectureCounts.prefix(10)) { item in
                                    countBarRow(label: item.label, count: item.count, cfm: item.confirmedCount, maxCount: maxPref, color: .teal)
                                }
                            }
                        }
                        .padding(4)
                    }
                    .frame(maxWidth: .infinity)
                }

                HStack(alignment: .top, spacing: 12) {
                    GroupBox("プレフィックス別集計 (トップ12)") {
                        if overview.prefixCounts.isEmpty {
                            Text("該当データなし").appFont(.caption).foregroundStyle(.secondary).padding(8)
                        } else {
                            let maxPre = max(1, overview.prefixCounts.map(\.count).max() ?? 1)
                            VStack(spacing: 5) {
                                ForEach(overview.prefixCounts.prefix(12)) { item in
                                    countBarRow(label: item.label, count: item.count, cfm: item.confirmedCount, maxCount: maxPre, color: .indigo, monospacedLabel: true)
                                }
                            }
                            .padding(4)
                        }
                    }
                    .frame(maxWidth: .infinity)

                    GroupBox("GL別集計 (4桁 トップ12)") {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("ユニーク: 4桁 \(overview.grid4UniqueCount) / 6桁 \(overview.grid6UniqueCount)")
                                .appFont(.caption2)
                                .foregroundStyle(.secondary)
                            if overview.grid4Counts.isEmpty {
                                Text("GLが記録された交信がありません")
                                    .appFont(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 6)
                            } else {
                                let maxGL = max(1, overview.grid4Counts.map(\.count).max() ?? 1)
                                ForEach(overview.grid4Counts.prefix(12)) { item in
                                    countBarRow(label: item.label, count: item.count, cfm: item.confirmedCount, maxCount: maxGL, color: .purple, monospacedLabel: true)
                                }
                            }
                        }
                        .padding(4)
                    }
                    .frame(maxWidth: .infinity)
                }

                // Band x Mode Matrix
                GroupBox("バンド × モード 交信数マトリクス") {
                    BandModeMatrixView(matrix: overview.bandModeMatrix)
                        .padding(4)
                }
            }
            .padding(14)
        }
    }

    private func countBarRow(label: String, count: Int, cfm: Int, maxCount: Int, color: Color, monospacedLabel: Bool = false) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .appFont(.caption, weight: monospacedLabel ? .bold : .regular, design: monospacedLabel ? .monospaced : .default)
                .frame(width: 68, alignment: .leading)
                .lineLimit(1)
            GeometryReader { geo in
                let ratio = CGFloat(count) / CGFloat(max(1, maxCount))
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.secondary.opacity(0.12))
                    RoundedRectangle(cornerRadius: 3)
                        .fill(color.opacity(0.7))
                        .frame(width: max(3, geo.size.width * ratio))
                }
            }
            .frame(height: 10)
            Text("\(count) (CFM \(cfm))")
                .appFont(size: 10, design: .monospaced)
                .foregroundStyle(.secondary)
                .frame(width: 78, alignment: .trailing)
        }
    }
}

private struct TrendBarChartView: View {
    let buckets: [TimelineBucket]

    var body: some View {
        if buckets.isEmpty {
            Text("表示するデータがありません")
                .appFont(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let maxCount = max(1, buckets.map(\.count).max() ?? 1)
            HStack(alignment: .bottom, spacing: buckets.count > 20 ? 3 : 6) {
                ForEach(buckets) { bucket in
                    VStack(spacing: 3) {
                        Text(bucket.count > 0 ? "\(bucket.count)" : "")
                            .appFont(size: 9, design: .monospaced)
                            .foregroundStyle(.secondary)
                            .frame(height: 12)
                        GeometryReader { geo in
                            let barHeight = bucket.count > 0
                                ? max(4, geo.size.height * CGFloat(bucket.count) / CGFloat(maxCount))
                                : 2
                            VStack {
                                Spacer()
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(bucket.count > 0 ? Color.accentColor : Color.secondary.opacity(0.18))
                                    .frame(height: barHeight)
                            }
                        }
                        Text(bucket.label)
                            .appFont(size: buckets.count > 20 ? 8 : 10)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    .frame(maxWidth: .infinity)
                    .help("\(bucket.label): \(bucket.count) QSO")
                }
            }
            .padding(.horizontal, 4)
        }
    }
}

private struct BandModeMatrixView: View {
    let matrix: BandModeMatrix

    var body: some View {
        if matrix.bands.isEmpty || matrix.modes.isEmpty {
            Text("該当データなし").appFont(.caption).foregroundStyle(.secondary).padding(6)
        } else {
            ScrollView(.horizontal, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 0) {
                    // Header
                    HStack(spacing: 0) {
                        Text("バンド")
                            .appFont(.caption2, weight: .bold)
                            .frame(width: 72, alignment: .leading)
                        ForEach(matrix.modes, id: \.self) { m in
                            Text(m)
                                .appFont(.caption2, weight: .bold)
                                .frame(width: 58, alignment: .trailing)
                        }
                        Text("合計")
                            .appFont(.caption2, weight: .bold)
                            .frame(width: 60, alignment: .trailing)
                    }
                    .padding(.vertical, 5)
                    .padding(.horizontal, 6)
                    .background(.quaternary.opacity(0.5))

                    ForEach(matrix.bands, id: \.self) { b in
                        HStack(spacing: 0) {
                            Text(b)
                                .appFont(.caption, weight: .bold, design: .monospaced)
                                .frame(width: 72, alignment: .leading)
                            ForEach(matrix.modes, id: \.self) { m in
                                let cnt = matrix.count(band: b, mode: m)
                                Text(cnt > 0 ? "\(cnt)" : "·")
                                    .appFont(.caption, design: .monospaced)
                                    .foregroundStyle(cnt > 0 ? .primary : .tertiary)
                                    .frame(width: 58, alignment: .trailing)
                            }
                            Text("\(matrix.bandTotals[b] ?? 0)")
                                .appFont(.caption, weight: .bold, design: .monospaced)
                                .foregroundStyle(.blue)
                                .frame(width: 60, alignment: .trailing)
                        }
                        .padding(.vertical, 4)
                        .padding(.horizontal, 6)
                        Divider()
                    }

                    // Grand total row
                    HStack(spacing: 0) {
                        Text("合計")
                            .appFont(.caption2, weight: .bold)
                            .frame(width: 72, alignment: .leading)
                        ForEach(matrix.modes, id: \.self) { m in
                            Text("\(matrix.modeTotals[m] ?? 0)")
                                .appFont(.caption, weight: .bold, design: .monospaced)
                                .foregroundStyle(.blue)
                                .frame(width: 58, alignment: .trailing)
                        }
                        Text("\(matrix.grandTotal)")
                            .appFont(.caption, weight: .bold, design: .monospaced)
                            .frame(width: 60, alignment: .trailing)
                    }
                    .padding(.vertical, 5)
                    .padding(.horizontal, 6)
                    .background(.quaternary.opacity(0.3))
                }
            }
        }
    }
}

// MARK: - Tab 1: POTA / SOTA Summary

private struct POTASOTASummaryTab: View {
    @Bindable var store: LogbookStore
    let stats: POTASOTAStats
    @ViewState private var subTab: Int = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                AnalyticsKPICard(
                    title: "POTA アクティベーター",
                    value: "\(stats.potaValidActivationCount) / \(stats.potaActivatorSessions.count)",
                    subtitle: "公園 \(stats.potaUniqueActivatedParks) ・ \(stats.potaActivatorQSOs) QSO (10局で有効)",
                    color: .green
                )
                AnalyticsKPICard(
                    title: "POTA ハンター / P2P",
                    value: "\(stats.potaHunterRows.count)",
                    subtitle: "\(stats.potaHunterQSOs) QSO ・ P2P \(stats.potaP2PCount) 件",
                    color: .teal
                )
                AnalyticsKPICard(
                    title: "SOTA アクティベーター",
                    value: "\(stats.sotaValidActivationCount) / \(stats.sotaActivatorSessions.count)",
                    subtitle: "山頂 \(stats.sotaUniqueActivatedSummits) ・ \(stats.sotaActivatorPointsTotal)pt (4局で有効)",
                    color: .orange
                )
                AnalyticsKPICard(
                    title: "SOTA チェイサー / S2S",
                    value: "\(stats.sotaChaserRows.count)",
                    subtitle: "\(stats.sotaChaserQSOs) QSO ・ \(stats.sotaChaserPointsTotal)pt ・ S2S \(stats.sotaS2SCount)",
                    color: .brown
                )
            }
            .padding(14)

            HStack(spacing: 10) {
                Picker("内訳", selection: $subTab) {
                    Text("POTA アクティベーター (\(stats.potaActivatorSessions.count))").tag(0)
                    Text("POTA ハンター (\(stats.potaHunterRows.count))").tag(1)
                    Text("SOTA アクティベーター (\(stats.sotaActivatorSessions.count))").tag(2)
                    Text("SOTA チェイサー (\(stats.sotaChaserRows.count))").tag(3)
                    Text("その他アワード (\(stats.otherAwardRows.count))").tag(4)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Spacer()
                if !store.awardCatalogService.hasAnyData {
                    Text("※ 便利ツールでPOTA/SOTA公式CSVを取得すると名称・標高・ポイントが自動表示されます。")
                        .appFont(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 8)

            Divider()

            switch subTab {
            case 0:
                sessionTable(stats.potaActivatorSessions, showSOTAFields: false)
            case 1:
                entityTable(stats.potaHunterRows, showSOTAFields: false)
            case 2:
                sessionTable(stats.sotaActivatorSessions, showSOTAFields: true)
            case 3:
                entityTable(stats.sotaChaserRows, showSOTAFields: true)
            default:
                entityTable(stats.otherAwardRows, showSOTAFields: false)
            }
        }
    }

    private func sessionTable(_ rows: [ActivationSessionRow], showSOTAFields: Bool) -> some View {
        Table(rows) {
            TableColumn("日付 (UTC)") { (row: ActivationSessionRow) in
                Text(row.utcDate)
                    .appFont(.callout, design: .monospaced)
            }
            .width(min: 95, ideal: 105)

            TableColumn("番号") { (row: ActivationSessionRow) in
                Text(row.reference)
                    .appFont(.callout, weight: .bold, design: .monospaced)
                    .textSelection(.enabled)
            }
            .width(min: 95, ideal: 112)

            TableColumn("名称 / 地域") { (row: ActivationSessionRow) in
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.name.isEmpty ? "—" : row.name)
                        .appFont(.callout)
                        .lineLimit(1)
                    if !row.region.isEmpty {
                        Text(row.region)
                            .appFont(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .width(min: 180, ideal: 260)

            TableColumn("QSO数") { (row: ActivationSessionRow) in
                Text("\(row.qsoCount) / \(row.requiredQSOs)")
                    .appFont(.callout, weight: .bold, design: .monospaced)
            }
            .width(82)

            TableColumn("判定") { (row: ActivationSessionRow) in
                if row.isValid {
                    Text("✓ 有効")
                        .appFont(.caption2, weight: .bold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.green.opacity(0.16), in: Capsule())
                        .foregroundStyle(.green)
                } else {
                    Text("あと \(row.remainingQSOs) 局")
                        .appFont(.caption2, weight: .bold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.16), in: Capsule())
                        .foregroundStyle(.orange)
                }
            }
            .width(90)

            TableColumn(showSOTAFields ? "標高 / Pt" : "サイト") { (row: ActivationSessionRow) in
                HStack(spacing: 6) {
                    if showSOTAFields {
                        if let alt = row.altitudeMeters {
                            Text("\(alt)m").appFont(.caption, monospacedDigit: true)
                        }
                        if let pt = row.points {
                            Text("\(pt)pt").appFont(.caption2, weight: .bold).foregroundStyle(.orange)
                        }
                    }
                    if let url = row.primaryWebURL {
                        Button {
                            NSWorkspace.shared.open(url)
                        } label: {
                            Image(systemName: "globe")
                        }
                        .buttonStyle(.borderless)
                        .help("公式サイトで開く")
                    }
                }
            }
            .width(min: 90, ideal: 120)
        }
    }

    private func entityTable(_ rows: [AwardEntityCountRow], showSOTAFields: Bool) -> some View {
        Table(rows) {
            TableColumn("番号 / 名称") { (row: AwardEntityCountRow) in
                Text(row.key)
                    .appFont(.callout, weight: .bold, design: .monospaced)
                    .textSelection(.enabled)
            }
            .width(min: 110, ideal: 140)

            TableColumn("詳細") { (row: AwardEntityCountRow) in
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.name.isEmpty ? "—" : row.name)
                        .appFont(.callout)
                        .lineLimit(1)
                    if !row.region.isEmpty {
                        Text(row.region)
                            .appFont(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .width(min: 180, ideal: 260)

            TableColumn("QSO / CFM") { (row: AwardEntityCountRow) in
                Text("\(row.qsoCount) / \(row.confirmedCount)")
                    .appFont(.callout, design: .monospaced)
            }
            .width(96)

            TableColumn(showSOTAFields ? "標高 / Pt" : "最終交信") { (row: AwardEntityCountRow) in
                HStack(spacing: 6) {
                    if showSOTAFields {
                        if let alt = row.altitudeMeters {
                            Text("\(alt)m").appFont(.caption, monospacedDigit: true)
                        }
                        if let pt = row.points {
                            Text("\(pt)pt").appFont(.caption2, weight: .bold).foregroundStyle(.orange)
                        }
                    } else {
                        Text(RadioHelpers.formatDateTime(row.lastQSO, timezone: store.stationProfile.displayTimezone))
                            .appFont(.caption2, monospacedDigit: true)
                            .foregroundStyle(.secondary)
                    }
                    if let url = row.primaryWebURL {
                        Button {
                            NSWorkspace.shared.open(url)
                        } label: {
                            Image(systemName: "globe")
                        }
                        .buttonStyle(.borderless)
                        .help("公式サイトで開く")
                    }
                }
            }
            .width(min: 120, ideal: 160)
        }
    }
}

// MARK: - Tab 2: Domestic Awards (AJD / WAJA / JCC / JCG / GL)

private struct DomesticAwardsTab: View {
    let stats: DomesticAwardStats
    @ViewState private var wajaFilter: Int = 0 // 0=all, 1=worked, 2=unworked, 3=unconfirmed
    @ViewState private var jccSearch: String = ""
    @ViewState private var showJCG: Bool = false
    @ViewState private var showGrid6: Bool = false
    @ViewState private var gridFilter: Int = 0 // 0=all, 1=CFM, 2=unconfirmed
    @ViewState private var gridSearch: String = ""

    private var filteredWAJA: [AwardSlotStatus] {
        switch wajaFilter {
        case 1: return stats.wajaPrefectures.filter(\.isWorked)
        case 2: return stats.wajaPrefectures.filter { !$0.isWorked }
        case 3: return stats.wajaPrefectures.filter { $0.isWorked && !$0.isConfirmed }
        default: return stats.wajaPrefectures
        }
    }

    private var filteredCodes: [AwardCodeStatusRow] {
        let base = showJCG ? stats.jcgRows : stats.jccRows
        let q = jccSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.code.lowercased().contains(q) || $0.areaName.lowercased().contains(q)
        }
    }

    private var filteredGrids: [GridLocatorStatRow] {
        let base = showGrid6 ? stats.grid6Rows : stats.grid4Rows
        let statusFiltered: [GridLocatorStatRow]
        switch gridFilter {
        case 1: statusFiltered = base.filter(\.isConfirmed)
        case 2: statusFiltered = base.filter { !$0.isConfirmed }
        default: statusFiltered = base
        }
        let q = gridSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return statusFiltered }
        return statusFiltered.filter {
            $0.grid.lowercased().contains(q)
                || $0.sampleQTH.lowercased().contains(q)
                || $0.bands.joined(separator: " ").lowercased().contains(q)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // KPI Strip
                HStack(spacing: 10) {
                    AnalyticsKPICard(title: "AJD (全10エリア)", value: "\(stats.ajdWorkedCount)/10", subtitle: "CFM \(stats.ajdConfirmedCount)/10", color: stats.ajdConfirmedCount == 10 ? .green : .blue)
                    AnalyticsKPICard(title: "WAJA (47都道府県)", value: "\(stats.wajaWorkedCount)/47", subtitle: "CFM \(stats.wajaConfirmedCount)/47", color: stats.wajaConfirmedCount == 47 ? .green : .teal)
                    AnalyticsKPICard(title: "JCC (市・特別区)", value: "\(stats.jccWorkedCount)", subtitle: "CFM \(stats.jccConfirmedCount) ・ 次目標 \(nextMilestone(stats.jccWorkedCount))", color: .indigo)
                    AnalyticsKPICard(title: "JCG (郡)", value: "\(stats.jcgWorkedCount)", subtitle: "CFM \(stats.jcgConfirmedCount) ・ 次目標 \(nextMilestone(stats.jcgWorkedCount))", color: .orange)
                    AnalyticsKPICard(title: "GL (4桁 / 6桁)", value: "\(stats.grid4WorkedCount) / \(stats.grid6WorkedCount)", subtitle: "CFM \(stats.grid4ConfirmedCount) / \(stats.grid6ConfirmedCount)", color: .secondary)
                }

                // AJD Grid
                GroupBox("AJD (1〜0エリア 全10エリア)") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                        ForEach(stats.ajdAreas) { area in
                            statusTile(slot: area)
                        }
                    }
                    .padding(4)
                }

                // WAJA Grid
                GroupBox("WAJA (47都道府県)") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            ProgressView(value: Double(stats.wajaWorkedCount), total: 47.0)
                                .frame(maxWidth: 260)
                            Text("WKD \(stats.wajaWorkedCount)/47 / CFM \(stats.wajaConfirmedCount)/47")
                                .appFont(.caption, monospacedDigit: true)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Picker("表示", selection: $wajaFilter) {
                                Text("すべて").tag(0)
                                Text("交信済").tag(1)
                                Text("未交信").tag(2)
                                Text("未確認").tag(3)
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 240)
                        }

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 6)], spacing: 6) {
                            ForEach(filteredWAJA) { pref in
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(pref.isConfirmed ? Color.green : (pref.isWorked ? Color.blue : Color.secondary.opacity(0.25)))
                                        .frame(width: 7, height: 7)
                                    Text(pref.label)
                                        .appFont(.caption2, weight: .bold)
                                        .lineLimit(1)
                                    Spacer()
                                    if pref.qsoCount > 0 {
                                        Text("\(pref.qsoCount)")
                                            .appFont(size: 9, design: .monospaced)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(
                                    pref.isConfirmed
                                        ? Color.green.opacity(0.12)
                                        : (pref.isWorked ? Color.blue.opacity(0.10) : Color.secondary.opacity(0.06)),
                                    in: RoundedRectangle(cornerRadius: 5)
                                )
                            }
                        }
                    }
                    .padding(4)
                }

                // JCC / JCG Table
                GroupBox("JCC / JCG 交信・確認一覧") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            Picker("種別", selection: $showJCG) {
                                Text("JCC (\(stats.jccWorkedCount))").tag(false)
                                Text("JCG (\(stats.jcgWorkedCount))").tag(true)
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 210)

                            TextField("コード・地名で絞り込み...", text: $jccSearch)
                                .textFieldStyle(.roundedBorder)
                                .frame(maxWidth: 260)
                            Spacer()
                        }

                        Table(filteredCodes) {
                            TableColumn("コード") { (row: AwardCodeStatusRow) in
                                Text(row.code)
                                    .appFont(.caption, weight: .bold, design: .monospaced)
                            }
                            .width(105)

                            TableColumn("自治体名") { (row: AwardCodeStatusRow) in
                                Text(row.areaName.isEmpty ? "—" : row.areaName)
                                    .appFont(.caption)
                            }
                            .width(min: 180, ideal: 260)

                            TableColumn("QSO数") { (row: AwardCodeStatusRow) in
                                Text("\(row.qsoCount)").appFont(.caption, design: .monospaced)
                            }
                            .width(70)

                            TableColumn("状態") { (row: AwardCodeStatusRow) in
                                Text(row.isConfirmed ? "CFM (\(row.confirmedCount))" : "WKD")
                                    .appFont(.caption2, weight: .bold)
                                    .foregroundStyle(row.isConfirmed ? .green : .blue)
                            }
                            .width(90)
                        }
                        .frame(height: 260)
                    }
                    .padding(4)
                }

                // GL (Grid Locator) Table
                GroupBox("GL (グリッドロケーター) 交信・確認一覧") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            Picker("桁数", selection: $showGrid6) {
                                Text("4桁 (\(stats.grid4WorkedCount))").tag(false)
                                Text("6桁 (\(stats.grid6WorkedCount))").tag(true)
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 190)

                            Picker("確認状態", selection: $gridFilter) {
                                Text("すべて").tag(0)
                                Text("CFM").tag(1)
                                Text("未確認").tag(2)
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 170)

                            TextField("GL・QTHで絞り込み...", text: $gridSearch)
                                .textFieldStyle(.roundedBorder)
                                .frame(maxWidth: 220)

                            Spacer()

                            Text("VUCC目安 (4桁CFM): \(stats.grid4ConfirmedCount)/100")
                                .appFont(.caption2, monospacedDigit: true)
                                .foregroundStyle(.secondary)
                        }

                        Table(filteredGrids) {
                            TableColumn("GL") { (row: GridLocatorStatRow) in
                                Text(row.grid)
                                    .appFont(.caption, weight: .bold, design: .monospaced)
                                    .textSelection(.enabled)
                            }
                            .width(90)

                            TableColumn("QSO数") { (row: GridLocatorStatRow) in
                                Text("\(row.qsoCount)")
                                    .appFont(.caption, design: .monospaced)
                            }
                            .width(65)

                            TableColumn("局数") { (row: GridLocatorStatRow) in
                                Text("\(row.uniqueCallsigns)")
                                    .appFont(.caption, design: .monospaced)
                            }
                            .width(60)

                            TableColumn("バンド") { (row: GridLocatorStatRow) in
                                Text(row.bands.joined(separator: " "))
                                    .appFont(.caption2, design: .monospaced)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            .width(min: 100, ideal: 140)

                            TableColumn("代表QTH") { (row: GridLocatorStatRow) in
                                Text(row.sampleQTH.isEmpty ? "—" : row.sampleQTH)
                                    .appFont(.caption)
                                    .lineLimit(1)
                            }
                            .width(min: 150, ideal: 220)

                            TableColumn("状態") { (row: GridLocatorStatRow) in
                                Text(row.isConfirmed ? "CFM (\(row.confirmedCount))" : "WKD")
                                    .appFont(.caption2, weight: .bold)
                                    .foregroundStyle(row.isConfirmed ? .green : .blue)
                            }
                            .width(90)
                        }
                        .frame(height: 260)
                    }
                    .padding(4)
                }
            }
            .padding(14)
        }
    }

    private func statusTile(slot: AwardSlotStatus) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(slot.label)
                    .appFont(.caption, weight: .bold)
                Spacer()
                Text(slot.isConfirmed ? "CFM" : (slot.isWorked ? "WKD" : "—"))
                    .appFont(size: 9, weight: .bold)
                    .foregroundStyle(slot.isConfirmed ? .green : (slot.isWorked ? .blue : .secondary))
            }
            Text(slot.sublabel)
                .appFont(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text("QSO \(slot.qsoCount) / CFM \(slot.confirmedCount)")
                .appFont(size: 9, design: .monospaced)
                .foregroundStyle(.secondary)
        }
        .padding(8)
        .background(
            slot.isConfirmed
                ? Color.green.opacity(0.14)
                : (slot.isWorked ? Color.blue.opacity(0.10) : Color.secondary.opacity(0.06)),
            in: RoundedRectangle(cornerRadius: 7)
        )
    }

    private func nextMilestone(_ current: Int) -> Int {
        let milestones = [50, 100, 200, 300, 400, 500, 600, 800, 1000]
        return milestones.first(where: { $0 > current }) ?? ((current / 100 + 1) * 100)
    }
}

// MARK: - Tab 3: DX & Overseas Awards

private struct DXAwardsTab: View {
    let stats: DXAwardStats

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    AnalyticsKPICard(title: "WAC (6大陸)", value: "\(stats.wacWorkedCount)/6", subtitle: "CFM \(stats.wacConfirmedCount)/6", color: stats.wacConfirmedCount == 6 ? .green : .blue)
                    AnalyticsKPICard(title: "DXCC", value: "\(stats.dxccWorkedCount)", subtitle: "CFM \(stats.dxccConfirmedCount)", color: .indigo)
                    AnalyticsKPICard(title: "CQ / ITU ゾーン", value: "\(stats.cqZoneWorkedCount) / \(stats.ituZoneWorkedCount)", subtitle: "CFM \(stats.cqZoneConfirmedCount) / \(stats.ituZoneConfirmedCount)", color: .orange)
                    AnalyticsKPICard(title: "IOTA", value: "\(stats.iotaWorkedCount)", subtitle: "CFM \(stats.iotaConfirmedCount)", color: .teal)
                    AnalyticsKPICard(title: "STATE / 衛星", value: "\(stats.stateWorkedCount) / \(stats.satelliteQSOs)", subtitle: "衛星 \(stats.satelliteRows.count) 種", color: .secondary)
                }

                GroupBox("WAC (6大陸)") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                        ForEach(stats.wacContinents) { c in
                            VStack(spacing: 3) {
                                Text(c.label)
                                    .appFont(.headline, weight: .bold)
                                Text(c.sublabel)
                                    .appFont(.caption2)
                                    .foregroundStyle(.secondary)
                                Text(c.isConfirmed ? "CFM \(c.confirmedCount)" : (c.isWorked ? "WKD \(c.qsoCount)" : "未交信"))
                                    .appFont(.caption2, weight: .bold)
                                    .foregroundStyle(c.isConfirmed ? .green : (c.isWorked ? .blue : .secondary))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(8)
                            .background(
                                c.isConfirmed
                                    ? Color.green.opacity(0.14)
                                    : (c.isWorked ? Color.blue.opacity(0.10) : Color.secondary.opacity(0.06)),
                                in: RoundedRectangle(cornerRadius: 7)
                            )
                        }
                    }
                    .padding(4)
                }

                HStack(alignment: .top, spacing: 12) {
                    GroupBox("DXCC エンティティ (\(stats.dxccWorkedCount))") {
                        categoryTable(stats.dxccRows, emptyText: "DXCC / COUNTRY 未入力")
                    }
                    GroupBox("IOTA (\(stats.iotaWorkedCount))") {
                        categoryTable(stats.iotaRows, emptyText: "IOTA 未入力")
                    }
                    GroupBox("衛星 (\(stats.satelliteRows.count) 種)") {
                        categoryTable(stats.satelliteRows, emptyText: "SAT_NAME 未入力")
                    }
                }
            }
            .padding(14)
        }
    }

    private func categoryTable(_ rows: [CategoryCountItem], emptyText: String) -> some View {
        Group {
            if rows.isEmpty {
                Text(emptyText)
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 100)
            } else {
                Table(rows) {
                    TableColumn("項目") { (row: CategoryCountItem) in
                        Text(row.label).appFont(.caption).lineLimit(1)
                    }
                    TableColumn("QSO") { (row: CategoryCountItem) in
                        Text("\(row.count)").appFont(.caption, design: .monospaced)
                    }
                    .width(56)
                    TableColumn("CFM") { (row: CategoryCountItem) in
                        Text("\(row.confirmedCount)")
                            .appFont(.caption, weight: .bold, design: .monospaced)
                            .foregroundStyle(row.confirmedCount > 0 ? .green : .secondary)
                    }
                    .width(56)
                }
                .frame(height: 240)
            }
        }
    }
}

// MARK: - Tab 4: Contest Summary

private struct ContestSummaryTab: View {
    @Bindable var store: LogbookStore
    let contests: [ContestSummaryRow]
    @ViewState private var selectedContestID: String?
    @ViewState private var selectedYear: Int = Calendar(identifier: .gregorian).component(.year, from: Date())
    @ViewState private var exportLaunchPreset: JARLContestPreset? = nil
    @ViewState private var exportLaunchContestID: String? = nil
    @ViewState private var isPresentingJARLExport: Bool = false

    private var availableYears: [Int] {
        let cal = Calendar(identifier: .gregorian)
        let currentYear = cal.component(.year, from: Date())
        let qsoYears = store.qsos.map { cal.component(.year, from: $0.qsoDateTime) }
        return Array(Set(qsoYears + [currentYear - 1, currentYear, currentYear + 1, selectedYear])).sorted(by: >)
    }

    var body: some View {
        let annualStats = JARLContestExporter.annualContestSummaries(qsos: store.qsos, year: selectedYear)

        VStack(spacing: 0) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("JARL 主催コンテスト / QSOパーティ (NYP) 集計・提出書類作成")
                        .appFont(.callout, weight: .bold)
                    Text("CONTEST_ID 未入力の通常交信でも、各コンテストの例年開催時期から自動抽出して電子ログ・サマリー・紙ログを出力できます。")
                        .appFont(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Picker("対象年", selection: $selectedYear) {
                    ForEach(availableYears, id: \.self) { yr in
                        Text(verbatim: "\(yr)年").tag(yr)
                    }
                }
                .frame(width: 112)
                Button {
                    exportLaunchPreset = nil
                    exportLaunchContestID = selectedContestID
                    isPresentingJARLExport = true
                } label: {
                    Label("JARL提出書類を作成...", systemImage: "doc.text.fill")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.bar)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Section 1: Annual JARL / IARU contests (timeless seasonal labels + dynamic year stats)
                    GroupBox("年間 JARL / IARU コンテスト一覧（目安時期・\(String(selectedYear))年自動集計）") {
                        VStack(spacing: 6) {
                            ForEach(annualStats) { stat in
                                annualContestRow(stat)
                            }
                        }
                        .padding(4)
                    }

                    // Section 2: Logged CONTEST_ID table
                    GroupBox("CONTEST_ID 記録済みログ集計") {
                        if contests.isEmpty {
                            HStack(spacing: 10) {
                                Image(systemName: "flag.checkered")
                                    .appFont(.title3)
                                    .foregroundStyle(.secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("CONTEST_ID が記録されたログがありません")
                                        .appFont(.callout, weight: .semibold)
                                    Text("上の年間コンテスト一覧から「書類作成」を押すと、開催期間の交信を自動抽出できます。")
                                        .appFont(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .padding(10)
                        } else {
                            VStack(spacing: 0) {
                                Table(contests, selection: $selectedContestID) {
                                    TableColumn("コンテスト名") { (row: ContestSummaryRow) in
                                        Text(row.contestId)
                                            .appFont(.callout, weight: .bold, design: .monospaced)
                                    }
                                    .width(min: 140, ideal: 200)

                                    TableColumn("期間") { (row: ContestSummaryRow) in
                                        Text("\(RadioHelpers.formatDateTime(row.firstQSO, timezone: store.stationProfile.displayTimezone)) 〜 \(RadioHelpers.formatDateTime(row.lastQSO, timezone: store.stationProfile.displayTimezone))")
                                            .appFont(.caption2, monospacedDigit: true)
                                            .foregroundStyle(.secondary)
                                    }
                                    .width(min: 190, ideal: 230)

                                    TableColumn("総QSO") { (row: ContestSummaryRow) in
                                        Text("\(row.totalQSOs)")
                                            .appFont(.callout, weight: .bold, design: .monospaced)
                                    }
                                    .width(66)

                                    TableColumn("ユニーク局") { (row: ContestSummaryRow) in
                                        Text("\(row.uniqueCalls)")
                                            .appFont(.callout, design: .monospaced)
                                    }
                                    .width(80)

                                    TableColumn("重複") { (row: ContestSummaryRow) in
                                        Text("\(row.duplicateCount)")
                                            .appFont(.callout, weight: .bold, design: .monospaced)
                                            .foregroundStyle(row.duplicateCount > 0 ? .orange : .secondary)
                                    }
                                    .width(56)

                                    TableColumn("マルチ (SRX)") { (row: ContestSummaryRow) in
                                        Text("\(row.multiplierCount)")
                                            .appFont(.callout, weight: .bold, design: .monospaced)
                                            .foregroundStyle(.blue)
                                    }
                                    .width(84)

                                    TableColumn("バンド内訳") { (row: ContestSummaryRow) in
                                        Text(row.bandCounts.map { "\($0.label):\($0.count)" }.joined(separator: " "))
                                            .appFont(.caption2, monospacedDigit: true)
                                            .lineLimit(1)
                                    }
                                    .width(min: 130, ideal: 200)
                                }
                                .frame(minHeight: 220)

                                Divider()

                                HStack(spacing: 10) {
                                    if let cid = selectedContestID,
                                       let row = contests.first(where: { $0.id == cid }) {
                                        Text("選択中: \(row.contestId) (\(row.totalQSOs) QSO)")
                                            .appFont(.caption, weight: .bold)
                                        Spacer()
                                        Button("JARL提出書類...") {
                                            exportLaunchPreset = nil
                                            exportLaunchContestID = row.contestId
                                            isPresentingJARLExport = true
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)

                                        Button("ADIF書出") {
                                            let idSet = Set(row.qsoIDs)
                                            let records = store.qsos.filter { idSet.contains($0.id) }.sorted { $0.qsoDateTime < $1.qsoDateTime }
                                            let safeName = sanitizeFilename(row.contestId)
                                            _ = store.exportADIFWithSavePanel(records: records, profile: .standardFull, defaultFilename: "contest_\(safeName).adi")
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)

                                        Button("CSV書出") {
                                            exportCSV(for: row)
                                        }
                                        .buttonStyle(.borderedProminent)
                                        .controlSize(.small)
                                    } else {
                                        Text("表からコンテストを選択すると、その大会のログを ADIF / CSV / JARL提出書類で書き出せます。")
                                            .appFont(.caption)
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                            }
                        }
                    }
                }
                .padding(14)
            }
        }
        .sheet(isPresented: $isPresentingJARLExport) {
            JARLContestExportSheet(
                store: store,
                initialContestID: exportLaunchContestID,
                initialPreset: exportLaunchPreset,
                initialYear: selectedYear
            )
            .appTextScaling(store.uiTextSize)
        }
    }

    private func annualContestRow(_ stat: JARLAnnualContestStat) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(stat.preset.displayName)
                        .appFont(.callout, weight: .bold)
                    Text(stat.preset.seasonalSummary)
                        .appFont(.caption2, weight: .semibold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Color.accentColor.opacity(0.14), in: Capsule())
                        .foregroundStyle(Color.accentColor)
                }
                HStack(spacing: 8) {
                    Text(verbatim: "\(stat.year)年: \(stat.formattedPeriod)")
                        .appFont(.caption2, design: .monospaced)
                        .foregroundStyle(.secondary)
                    Text("・ \(stat.preset.bandsSummary)")
                        .appFont(.caption2)
                        .foregroundStyle(.secondary)
                }
                Text(stat.preset.exchangeSummary)
                    .appFont(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 3) {
                if stat.preset.isNYP {
                    let target = JARLContestExporter.nypRequiredStations
                    Text(stat.nypAchieved
                         ? "✓ 達成 \(stat.validQSOs) / \(target) 局"
                         : "\(stat.validQSOs) / \(target) 局")
                        .appFont(.caption, weight: .bold, design: .monospaced)
                        .foregroundStyle(stat.nypAchieved ? .green : (stat.validQSOs > 0 ? .orange : .secondary))
                    ProgressView(value: Double(min(stat.validQSOs, target)), total: Double(target))
                        .frame(width: 110)
                        .tint(stat.nypAchieved ? .green : .orange)
                } else {
                    Text("\(stat.validQSOs) 局")
                        .appFont(.callout, weight: stat.validQSOs > 0 ? .bold : .regular, design: .monospaced)
                        .foregroundStyle(stat.validQSOs > 0 ? Color.accentColor : .secondary)
                    if !stat.bandSummaryText.isEmpty {
                        Text(stat.bandSummaryText)
                            .appFont(.caption2, design: .monospaced)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    } else if stat.duplicateCount > 0 {
                        Text("重複 \(stat.duplicateCount)")
                            .appFont(.caption2, design: .monospaced)
                            .foregroundStyle(.orange)
                    }
                }
            }
            .frame(width: 128, alignment: .trailing)

            HStack(spacing: 8) {
                Link("規約", destination: stat.preset.rulesURL)
                    .appFont(.caption2)
                Button("書類作成") {
                    exportLaunchPreset = stat.preset
                    exportLaunchContestID = nil
                    isPresentingJARLExport = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            stat.validQSOs > 0 ? Color.accentColor.opacity(0.06) : Color.secondary.opacity(0.04),
            in: RoundedRectangle(cornerRadius: 7)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .strokeBorder(
                    stat.validQSOs > 0 ? Color.accentColor.opacity(0.28) : Color.secondary.opacity(0.14),
                    lineWidth: 0.7
                )
        )
    }

    private func exportCSV(for row: ContestSummaryRow) {
        let idSet = Set(row.qsoIDs)
        let records = store.qsos.filter { idSet.contains($0.id) }.sorted { $0.qsoDateTime < $1.qsoDateTime }
        let csv = LogbookAnalytics.exportContestCSV(qsos: records, timezone: store.stationProfile.displayTimezone)

        let panel = NSSavePanel()
        panel.nameFieldStringValue = "contest_\(sanitizeFilename(row.contestId)).csv"
        panel.allowedContentTypes = [.commaSeparatedText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try csv.write(to: url, atomically: true, encoding: .utf8)
            store.showStatus("コンテストCSVを書き出しました: \(url.lastPathComponent)")
        } catch {
            store.errorMessage = "CSV書出に失敗しました: \(error.localizedDescription)"
        }
    }

    private func sanitizeFilename(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        return raw.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }.map(String.init).joined()
    }
}
