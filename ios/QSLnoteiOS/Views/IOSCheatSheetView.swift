import SwiftUI
import UIKit
import QSLnoteCore
import QSLnoteShared

struct IOSCheatSheetView: View {
    let partnerCallsign: String
    let myCallsign: String
    let band: String
    let modeName: String
    let rstSent: String
    let powerWattsText: String
    let myQth: String
    let myJccJcg: String
    let jarlUpdateService: JARLJCCUpdateService?

    @State private var selectedMode: Int = 0 // 0=欧文, 1=和文, 2=モールス, 3=エリア, 4=コンテスト
    @State private var englishInput: String = ""
    @State private var japaneseInput: String = ""
    @State private var copiedHint: String?

    @State private var contestPreset: JARLContestPreset = .allJA
    @State private var contestRST: String = "59"
    @State private var contestAreaCode: String = "10"
    @State private var contestJCCNumber: String = ""
    @State private var contestJCCSearch: String = ""
    @State private var contestWattsText: String = "10"
    @State private var contestIs50to430: Bool = false
    @State private var contestIs2400MHzOrUp: Bool = false
    @State private var contestAge: String = "01"
    @State private var contestITUZone: String = "45"
    @State private var contestNYPOpName: String = ""
    @State private var contestSearch: String = ""
    @State private var didInitContest: Bool = false

    init(
        partnerCallsign: String,
        myCallsign: String,
        band: String = "",
        modeName: String = "",
        rstSent: String = "",
        powerWattsText: String = "",
        myQth: String = "",
        myJccJcg: String = "",
        jarlUpdateService: JARLJCCUpdateService? = nil
    ) {
        self.partnerCallsign = partnerCallsign
        self.myCallsign = myCallsign
        self.band = band
        self.modeName = modeName
        self.rstSent = rstSent
        self.powerWattsText = powerWattsText
        self.myQth = myQth
        self.myJccJcg = myJccJcg
        self.jarlUpdateService = jarlUpdateService
    }

    private var trimmedMyCall: String {
        myCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    private var trimmedPartnerCall: String {
        partnerCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("種別", selection: $selectedMode) {
                Text("欧文").tag(0)
                Text("和文").tag(1)
                Text("CW符号").tag(2)
                Text("エリア").tag(3)
                Text("コンテスト").tag(4)
            }
            .pickerStyle(.segmented)
            .padding()

            if let hint = copiedHint {
                Text(hint)
                    .appFont(.caption, weight: .bold)
                    .foregroundStyle(.green)
                    .padding(.bottom, 6)
            }

            List {
                switch selectedMode {
                case 0:
                    let engMatched = englishInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? []
                        : RadioHelpers.phoneticSpelling(forCallsign: englishInput)
                    let engChars = Set(engMatched.map(\.char))

                    if !trimmedMyCall.isEmpty {
                        Section("自局コールサイン") {
                            let mineItems = RadioHelpers.phoneticSpelling(forCallsign: trimmedMyCall)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(trimmedMyCall)
                                    .appFont(.callout, weight: .bold, design: .monospaced)
                                Text(mineItems.map(\.word).joined(separator: " · "))
                                    .appFont(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    if !trimmedPartnerCall.isEmpty && trimmedPartnerCall != trimmedMyCall {
                        Section("相手コールサイン") {
                            let partnerItems = RadioHelpers.phoneticSpelling(forCallsign: trimmedPartnerCall)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(trimmedPartnerCall)
                                    .appFont(.callout, weight: .bold, design: .monospaced)
                                Text(partnerItems.map(\.word).joined(separator: " · "))
                                    .appFont(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Section("照合テキスト入力") {
                        HStack {
                            TextField("例: JA1RL / TOKYO", text: $englishInput)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .appFont(.body, weight: .bold, design: .monospaced)
                            if !englishInput.isEmpty {
                                Button {
                                    englishInput = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        if !engMatched.isEmpty {
                            let line = engMatched.map(\.word).joined(separator: " ")
                            Text(line)
                                .appFont(.callout, weight: .bold)
                            Button {
                                UIPasteboard.general.string = line
                                copiedHint = "コピーしました: \(line)"
                            } label: {
                                Label("読みをコピー", systemImage: "doc.on.doc")
                            }
                        }
                    }

                    Section("ITU 欧文フォネティック一覧") {
                        ForEach(RadioHelpers.ituPhoneticTable, id: \.char) { row in
                            let isHighlighted = engChars.contains(row.char)
                            HStack {
                                Text(row.char)
                                    .appFont(.headline, weight: .bold, design: .monospaced)
                                    .frame(width: 36, alignment: .leading)
                                Text(row.word)
                                    .appFont(.body, weight: isHighlighted ? .bold : .regular)
                                Spacer()
                                if isHighlighted {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                            .listRowBackground(isHighlighted ? Color.accentColor.opacity(0.14) : nil)
                        }
                    }

                case 1:
                    let jpMatched = japaneseInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? []
                        : RadioHelpers.wabunPhoneticSpelling(for: japaneseInput)
                    let jpChars = Set(jpMatched.map(\.char))

                    if !trimmedMyCall.isEmpty {
                        Section("自局コールサイン") {
                            let mineItems = RadioHelpers.phoneticSpelling(forCallsign: trimmedMyCall)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(trimmedMyCall)
                                    .appFont(.callout, weight: .bold, design: .monospaced)
                                Text(mineItems.map(\.word).joined(separator: " · "))
                                    .appFont(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Section("和文通話照合（ひらがな・カタカナ）") {
                        HStack {
                            TextField("例: とうきょう / やまだ", text: $japaneseInput)
                            if !japaneseInput.isEmpty {
                                Button {
                                    japaneseInput = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        if !jpMatched.isEmpty {
                            let line = jpMatched.map(\.phrase).joined(separator: "・")
                            Text(line)
                                .appFont(.callout, weight: .bold)
                            Button {
                                UIPasteboard.general.string = line
                                copiedHint = "コピーしました"
                            } label: {
                                Label("読みをコピー", systemImage: "doc.on.doc")
                            }
                        }
                    }

                    Section("和文通話表") {
                        ForEach(RadioHelpers.wabunPhoneticTable, id: \.char) { row in
                            let isHighlighted = jpChars.contains(row.char)
                            HStack {
                                Text(row.char)
                                    .appFont(.headline, weight: .bold)
                                    .frame(width: 36, alignment: .leading)
                                Text(row.phrase)
                                    .appFont(.body, weight: isHighlighted ? .bold : .regular)
                                Spacer()
                                if isHighlighted {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                            .listRowBackground(isHighlighted ? Color.accentColor.opacity(0.14) : nil)
                        }
                    }

                case 2:
                    Section("欧文モールス符号 (ITU)") {
                        ForEach(CWDecoderEngine.internationalReferenceList, id: \.symbol) { row in
                            HStack {
                                Text(row.symbol)
                                    .appFont(.headline, weight: .bold, design: .monospaced)
                                    .frame(width: 44, alignment: .leading)
                                Text(CWDecoderEngine.formatMorseDisplay(row.code))
                                    .appFont(.body, weight: .bold, design: .monospaced)
                                    .foregroundStyle(.blue)
                            }
                        }
                    }

                    Section("和文モールス符号 (五十音)") {
                        ForEach(CWDecoderEngine.wabunMorseGojuonRows, id: \.rowTitle) { row in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(row.rowTitle)
                                    .appFont(.caption, weight: .bold)
                                    .foregroundStyle(.secondary)
                                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 6) {
                                    ForEach(Array(row.items.enumerated()), id: \.offset) { _, cell in
                                        if let cell {
                                            VStack(spacing: 2) {
                                                Text(cell.char)
                                                    .appFont(.callout, weight: .bold)
                                                Text(CWDecoderEngine.formatMorseDisplay(cell.code))
                                                    .appFont(.caption2, design: .monospaced)
                                                    .foregroundStyle(.secondary)
                                            }
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 4)
                                            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                                        } else {
                                            Color.clear
                                        }
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }

                case 3:
                    Section("日本国内コールエリア") {
                        ForEach(RadioHelpers.japanCallAreas) { area in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(area.id)エリア — \(area.regionName)")
                                    .appFont(.callout, weight: .bold)
                                Text(area.prefectures)
                                    .appFont(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Section("主な移動サフィックス") {
                        ForEach(RadioHelpers.portableSuffixNotes, id: \.suffix) { item in
                            HStack {
                                Text(item.suffix)
                                    .appFont(.callout, weight: .bold, design: .monospaced)
                                    .frame(width: 56, alignment: .leading)
                                Text(item.meaning)
                                    .appFont(.callout)
                            }
                        }
                    }

                default:
                    contestNumberSections
                }
            }
            .listStyle(.insetGrouped)
        }
        .navigationTitle("カンペ")
        .navigationBarTitleDisplayMode(.inline)
        .iosKeyboardDismissible()
        .onAppear {
            guard !didInitContest else { return }
            didInitContest = true
            let trimmedRST = rstSent.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedRST.isEmpty {
                contestRST = trimmedRST
            } else if modeName.uppercased().contains("CW") {
                contestRST = "599"
            }
            let trimmedW = powerWattsText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedW.isEmpty {
                contestWattsText = trimmedW
            }
            contestIs50to430 = JARLContestNumberCatalog.is50to430MHzBand(band)
            if let inferred = JARLContestNumberCatalog.inferAreaCode(fromJCCJCG: myJccJcg, qth: myQth) {
                contestAreaCode = inferred
            }
            let digits = JARLContestNumberCatalog.extractJCCJCGDigits(myJccJcg)
            if !digits.isEmpty {
                contestJCCNumber = digits
            }
        }
    }

    @ViewBuilder
    private var contestNumberSections: some View {
        let _ = jarlUpdateService?.shichoDatasetVersion ?? 0
        let _ = jarlUpdateService?.datasetVersion ?? 0
        let registeredPresets = JARLContestPreset.allCases.filter { $0 != .custom }
        let currentYear = Calendar(identifier: .gregorian).component(.year, from: Date())
        let watts = max(0, Double(contestWattsText.trimmingCharacters(in: .whitespaces).uppercased().replacingOccurrences(of: "W", with: "")) ?? 10.0)
        let scheme = contestPreset.powerRuleScheme
        let usesCityGun = contestPreset == .acag || ((contestPreset == .sixMeterAndDown || contestPreset == .fieldDay) && contestIs2400MHzOrUp)
        let activeLocationNo: String = usesCityGun
            ? (JARLContestNumberCatalog.extractJCCJCGDigits(contestJCCNumber).isEmpty ? "100116" : JARLContestNumberCatalog.extractJCCJCGDigits(contestJCCNumber))
            : contestAreaCode.trimmingCharacters(in: .whitespacesAndNewlines)
        let activePower = JARLContestNumberCatalog.powerCode(watts: watts, is50to430MHz: contestIs50to430, scheme: scheme)
        let suffix: String = {
            switch contestPreset.exchangeKind {
            case .nypOperatorName:
                let op = contestNYPOpName.trimmingCharacters(in: .whitespacesAndNewlines)
                return op.isEmpty ? "タロウ" : op
            case .ageOr01:
                let a = contestAge.trimmingCharacters(in: .whitespacesAndNewlines)
                return a.isEmpty ? "01" : a
            case .ituZone:
                let z = contestITUZone.trimmingCharacters(in: .whitespacesAndNewlines)
                return z.isEmpty ? "45" : z
            case .areaAndPower, .cityGunAndPower, .custom:
                return JARLContestNumberCatalog.contestNumberSuffix(areaCode: activeLocationNo, watts: watts, is50to430MHz: contestIs50to430, scheme: scheme)
            }
        }()
        let fullNumber: String = {
            let rst = contestRST.trimmingCharacters(in: .whitespacesAndNewlines)
            if contestPreset.exchangeKind == .nypOperatorName {
                return rst.isEmpty ? suffix : "\(rst) \(suffix)"
            }
            return "\(rst)\(suffix)"
        }()
        let portable = JARLContestNumberCatalog.portableExample(baseCallsign: myCallsign, areaCode: contestAreaCode)
        let selectedEntry = JARLContestNumberCatalog.entry(forCode: contestAreaCode)
        let entries = JARLContestNumberCatalog.search(query: contestSearch)
        let notes = JARLContestNumberCatalog.currentNotes

        Section("コンテスト選択") {
            Picker("コンテスト", selection: $contestPreset) {
                ForEach(registeredPresets) { p in
                    Text(p.displayName).tag(p)
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("\(JARLContestExporter.formattedIntervalSummary(for: contestPreset, year: currentYear)) ・ \(contestPreset.bandsSummary)")
                    .appFont(.caption, design: .monospaced)
                    .foregroundStyle(.secondary)
                Text(contestPreset.exchangeSummary)
                    .appFont(.caption2)
                    .foregroundStyle(.secondary)
                Link("公式規約を開く", destination: contestPreset.rulesURL)
                    .appFont(.caption, weight: .bold)
            }
        }

        Section("コンテストナンバー作成") {
            switch contestPreset.exchangeKind {
            case .areaAndPower, .cityGunAndPower, .custom:
                if contestPreset == .sixMeterAndDown || contestPreset == .fieldDay {
                    Picker("周波数区分", selection: $contestIs2400MHzOrUp) {
                        Text("〜1200MHz (地域No)").tag(false)
                        Text("2400MHz〜 (市郡区No)").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
                HStack {
                    Text("RST")
                    Spacer()
                    TextField("59", text: $contestRST)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .appFont(.body, weight: .bold, design: .monospaced)
                        .frame(width: 90)
                }
                if usesCityGun {
                    HStack {
                        Text("市・郡・区No")
                        Spacer()
                        TextField("100116", text: $contestJCCNumber)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .appFont(.body, weight: .bold, design: .monospaced)
                            .frame(width: 110)
                    }
                } else {
                    HStack {
                        Text("地域No (\(selectedEntry?.displayTitle ?? "—"))")
                        Spacer()
                        TextField("10", text: $contestAreaCode)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .appFont(.body, weight: .bold, design: .monospaced)
                            .frame(width: 90)
                    }
                }
                HStack {
                    Text("電力 (W)")
                    Spacer()
                    TextField("10", text: $contestWattsText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .appFont(.body, weight: .bold, design: .monospaced)
                        .frame(width: 90)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        let wList = contestPreset == .fieldDay ? [5, 10, 20, 50] : [5, 10, 20, 50, 100, 200]
                        ForEach(wList, id: \.self) { w in
                            Button("\(w)W") { contestWattsText = "\(w)" }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                        }
                    }
                }
                if scheme != .max100W_vhf20W {
                    Picker("バンド区分", selection: $contestIs50to430) {
                        Text("HF / 1200MHz〜").tag(false)
                        Text(contestPreset == .allJA ? "50MHz" : "50〜430MHz").tag(true)
                    }
                    .pickerStyle(.segmented)
                }

            case .ageOr01:
                HStack {
                    Text("RST")
                    Spacer()
                    TextField("599", text: $contestRST)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .appFont(.body, weight: .bold, design: .monospaced)
                        .frame(width: 90)
                }
                HStack {
                    Text(contestPreset == .worldWideRTTY ? "年齢 (01 / 00 / 99可)" : "年齢 (または 01)")
                    Spacer()
                    TextField("01", text: $contestAge)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .appFont(.body, weight: .bold, design: .monospaced)
                        .frame(width: 90)
                }

            case .ituZone:
                HStack {
                    Text("RS(T)")
                    Spacer()
                    TextField("599", text: $contestRST)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .appFont(.body, weight: .bold, design: .monospaced)
                        .frame(width: 90)
                }
                HStack {
                    Text("ITUゾーン (JA=45)")
                    Spacer()
                    TextField("45", text: $contestITUZone)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .appFont(.body, weight: .bold, design: .monospaced)
                        .frame(width: 90)
                }

            case .nypOperatorName:
                HStack {
                    Text("RS(T)")
                    Spacer()
                    TextField("59", text: $contestRST)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .appFont(.body, weight: .bold, design: .monospaced)
                        .frame(width: 90)
                }
                HStack {
                    Text("オペレーター名")
                    Spacer()
                    TextField("タロウ", text: $contestNYPOpName)
                        .multilineTextAlignment(.trailing)
                        .appFont(.body, weight: .bold)
                        .frame(width: 150)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(fullNumber)
                    .appFont(.title, weight: .bold, design: .monospaced)
                Text("STX: \(suffix)")
                    .appFont(.caption, design: .monospaced)
                    .foregroundStyle(.secondary)
                HStack(spacing: 12) {
                    Button {
                        UIPasteboard.general.string = fullNumber
                        copiedHint = "コピーしました: \(fullNumber)"
                    } label: {
                        Label("フルコピー", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Button {
                        UIPasteboard.general.string = suffix
                        copiedHint = "コピーしました: \(suffix)"
                    } label: {
                        Label("STXコピー", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(.vertical, 4)
        }

        if contestPreset.exchangeKind == .areaAndPower || contestPreset.exchangeKind == .cityGunAndPower {
            Section("注1: 空中線電力区分（\(contestPreset.shortName)） / 注2: 移動局送出") {
                ForEach(scheme.applicableCodes) { p in
                    let isActive = (p == activePower)
                    HStack {
                        Text(p.rawValue)
                            .appFont(.headline, weight: .bold, design: .monospaced)
                            .foregroundStyle(isActive ? Color.accentColor : Color.primary)
                            .frame(width: 28, alignment: .leading)
                        Text(scheme.rangeSummary(for: p))
                            .appFont(.caption, weight: isActive ? .bold : .regular)
                        Spacer()
                        Text(p.phoneticWord)
                            .appFont(.caption2, design: .monospaced)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(scheme.footnote)
                    .appFont(.caption2)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("電信: \(portable.cwDisplay) / 電話: \(portable.phoneDisplay)")
                        .appFont(.callout, weight: .bold, design: .monospaced)
                    Text("（例: JA1RL/φ ・ JA1RLポータブルφ）")
                        .appFont(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }
        }

        if usesCityGun {
            Section("市・郡・区ナンバー検索（JCC / JCG）") {
                TextField("検索: 例 豊島区 / 西多摩郡 / 100116", text: $contestJCCSearch)
                    .autocorrectionDisabled()
                let q = contestJCCSearch.trimmingCharacters(in: .whitespacesAndNewlines)
                if !q.isEmpty {
                    ForEach(JCCJCGResolver.search(q, limit: 30)) { item in
                        Button {
                            contestJCCNumber = item.code
                        } label: {
                            HStack {
                                Text(item.code)
                                    .appFont(.body, weight: .bold, design: .monospaced)
                                    .frame(width: 66, alignment: .leading)
                                Text(item.fullDisplayName)
                                    .appFont(.callout)
                                Spacer()
                                Text(item.kind.rawValue)
                                    .appFont(.caption2, design: .monospaced)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                }
            }
        }

        if contestPreset.exchangeKind == .areaAndPower && !usesCityGun {
            Section("別表: 都府県・地域ナンバー（shicho-list.txt）") {
                if let svc = jarlUpdateService {
                    HStack {
                        Button {
                            Task { await svc.refreshShichoFromJARL() }
                        } label: {
                            if svc.isUpdatingShicho {
                                ProgressView()
                            } else {
                                Label("JARL公式リストを更新", systemImage: "arrow.triangle.2.circlepath")
                            }
                        }
                        .disabled(svc.isUpdatingShicho)
                        Spacer()
                        if svc.isUsingDownloadedShicho {
                            Button("元に戻す") {
                                svc.resetShichoToBuiltIn()
                            }
                            .appFont(.caption)
                        }
                    }
                    if let err = svc.shichoErrorMessage {
                        Text(err).appFont(.caption2).foregroundStyle(.red)
                    } else if let msg = svc.shichoStatusMessage {
                        Text(msg).appFont(.caption2).foregroundStyle(.green)
                    }
                }

                TextField("検索: コード / 札幌 / 石狩 / Ogasawara", text: $contestSearch)
                    .autocorrectionDisabled()

                ForEach(entries) { entry in
                    let isSelected = (contestAreaCode.trimmingCharacters(in: .whitespaces) == entry.code)
                    Button {
                        contestAreaCode = entry.code
                    } label: {
                        HStack {
                            Text(entry.code)
                                .appFont(.body, weight: .bold, design: .monospaced)
                                .frame(width: 40, alignment: .leading)
                            Text(entry.displayTitle)
                                .appFont(.callout, weight: isSelected ? .bold : .regular)
                            if !entry.nameRomaji.isEmpty {
                                Text(entry.nameRomaji)
                                    .appFont(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor)
                            }
                            Text("\(entry.callArea)エリア")
                                .appFont(.caption2, design: .monospaced)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                }

                ForEach(Array(notes.enumerated()), id: \.offset) { _, note in
                    Text(note)
                        .appFont(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }

        Section("年間 JARL コンテスト目安時期一覧") {
            ForEach(registeredPresets) { p in
                Button {
                    contestPreset = p
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(p.displayName)
                                .appFont(.callout, weight: p == contestPreset ? .bold : .semibold)
                            Spacer()
                            Link("規約", destination: p.rulesURL)
                                .appFont(.caption2)
                        }
                        Text(verbatim: "\(p.seasonalSummary)（\(currentYear)年: \(JARLContestExporter.formattedIntervalSummary(for: p, year: currentYear))）")
                            .appFont(.caption2, design: .monospaced)
                            .foregroundStyle(.secondary)
                    }
                }
                .foregroundStyle(.primary)
            }
        }
    }
}

struct IOSCWDecoderView: View {
    @Bindable var cwService: CWDecoderAudioService

    var body: some View {
        Form {
            Section("制御") {
                Picker("符号種別", selection: $cwService.mode) {
                    ForEach(CWMorseMode.allCases) { m in
                        Text(m.displayName).tag(m)
                    }
                }
                .pickerStyle(.segmented)

                HStack {
                    Button {
                        cwService.toggle()
                    } label: {
                        Label(cwService.isRunning ? "停止" : "マイク開始", systemImage: cwService.isRunning ? "stop.fill" : "mic.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(cwService.isRunning ? .red : .accentColor)

                    Button("自己テスト") {
                        cwService.runSelfTest()
                    }
                    .buttonStyle(.bordered)
                }

                if let err = cwService.errorMessage {
                    Text(err)
                        .appFont(.caption)
                        .foregroundStyle(.red)
                }
            }

            Section("受信モニタ") {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("信号レベル")
                        Spacer()
                        Text("\(Int(cwService.signalLevel * 100))% ・ ピーク \(Int(cwService.detectedPeakHz)) Hz ・ 約 \(Int(cwService.estimatedWPM)) WPM")
                            .appFont(.caption, design: .monospaced)
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: min(1.0, max(0.0, cwService.signalLevel)))
                        .tint(cwService.isToneActive ? .green : .blue)
                }

                Button("ピーク周波数に合わせる (\(Int(cwService.detectedPeakHz)) Hz)") {
                    cwService.alignToPeakFrequency()
                }
                .controlSize(.small)

                VStack(alignment: .leading, spacing: 4) {
                    Text("中心周波数: \(Int(cwService.targetFrequencyHz)) Hz").appFont(.caption)
                    Slider(value: $cwService.targetFrequencyHz, in: 400...1100, step: 10)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("感度: \(Int(cwService.sensitivity * 100))%").appFont(.caption)
                    Slider(value: $cwService.sensitivity, in: 0.15...0.95)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("初期速度: \(Int(cwService.initialWPM)) WPM").appFont(.caption)
                    Slider(value: $cwService.initialWPM, in: 8...35, step: 1)
                }
            }

            Section("デコード結果") {
                if !cwService.currentSymbols.isEmpty {
                    Text("受信中: \(cwService.currentSymbols)")
                        .appFont(.caption, design: .monospaced)
                        .foregroundStyle(.secondary)
                }
                Text(cwService.decodedText.isEmpty ? "（ここにデコード文字列が表示されます）" : cwService.decodedText)
                    .appFont(.title3, weight: .bold, design: .monospaced)
                    .textSelection(.enabled)
                    .frame(minHeight: 80, alignment: .topLeading)

                HStack {
                    Button {
                        UIPasteboard.general.string = cwService.decodedText
                    } label: {
                        Label("コピー", systemImage: "doc.on.doc")
                    }
                    .disabled(cwService.decodedText.isEmpty)

                    Spacer()

                    Button("クリア", role: .destructive) {
                        cwService.clearText()
                    }
                    .disabled(cwService.decodedText.isEmpty && cwService.currentSymbols.isEmpty)
                }
            }
        }
        .navigationTitle("CWデコーダー")
        .navigationBarTitleDisplayMode(.inline)
        .iosKeyboardDismissible()
    }
}
