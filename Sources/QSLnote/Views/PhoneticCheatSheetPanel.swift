import SwiftUI
import QSLnoteCore
import QSLnoteShared

public enum PhoneticCheatSheetMode: String, Equatable, CaseIterable, Sendable {
    case english = "英文"
    case japanese = "和文"
    case cw = "CW"
    case contest = "コンテスト"
}

public struct PhoneticCheatSheetPanel: View {
    public let mode: PhoneticCheatSheetMode
    public let partnerCallsign: String
    public let myCallsign: String
    public let cwService: CWDecoderAudioService?
    public let band: String
    public let modeName: String
    public let rstSent: String
    public let powerWattsText: String
    public let myQth: String
    public let myJccJcg: String
    public let jarlUpdateService: JARLJCCUpdateService?
    public let onSelectMode: (PhoneticCheatSheetMode) -> Void
    public let onClose: () -> Void
    public let onCopyText: ((String, String) -> Void)?
    public let onApplySTX: ((String) -> Void)?

    @ViewState private var englishLookupText: String = ""
    @ViewState private var japaneseLookupText: String = ""

    public init(
        mode: PhoneticCheatSheetMode,
        partnerCallsign: String,
        myCallsign: String,
        cwService: CWDecoderAudioService? = nil,
        band: String = "",
        modeName: String = "",
        rstSent: String = "",
        powerWattsText: String = "",
        myQth: String = "",
        myJccJcg: String = "",
        jarlUpdateService: JARLJCCUpdateService? = nil,
        onSelectMode: @escaping (PhoneticCheatSheetMode) -> Void,
        onClose: @escaping () -> Void,
        onCopyText: ((String, String) -> Void)? = nil,
        onApplySTX: ((String) -> Void)? = nil
    ) {
        self.mode = mode
        self.partnerCallsign = partnerCallsign
        self.myCallsign = myCallsign
        self.cwService = cwService
        self.band = band
        self.modeName = modeName
        self.rstSent = rstSent
        self.powerWattsText = powerWattsText
        self.myQth = myQth
        self.myJccJcg = myJccJcg
        self.jarlUpdateService = jarlUpdateService
        self.onSelectMode = onSelectMode
        self.onClose = onClose
        self.onCopyText = onCopyText
        self.onApplySTX = onApplySTX
    }

    public var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    switch mode {
                    case .english:
                        englishContent
                    case .japanese:
                        japaneseContent
                    case .cw:
                        if let cwService {
                            CompactCWDecoderPanelContent(
                                cwService: cwService,
                                onCopyText: onCopyText
                            )
                        }
                    case .contest:
                        JARLContestNumberCheatSheetContent(
                            myCallsign: myCallsign,
                            band: band,
                            modeName: modeName,
                            rstSent: rstSent,
                            powerWattsText: powerWattsText,
                            myQth: myQth,
                            myJccJcg: myJccJcg,
                            jarlUpdateService: jarlUpdateService,
                            onCopyText: onCopyText,
                            onApplySTX: onApplySTX
                        )
                    }
                }
                .padding(10)
            }
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var headerBar: some View {
        HStack(spacing: 6) {
            Text(headerTitle)
                .appFont(.caption, weight: .bold)
                .lineLimit(1)

            Spacer(minLength: 4)

            HStack(spacing: 3) {
                ForEach(PhoneticCheatSheetMode.allCases, id: \.self) { target in
                    let isSelected = (mode == target)
                    Button {
                        onSelectMode(target)
                    } label: {
                        HStack(spacing: 3) {
                            if target == .cw, cwService?.isRunning == true {
                                Circle()
                                    .fill(Color.green)
                                    .frame(width: 5, height: 5)
                            }
                            Text(target.rawValue)
                                .appFont(.caption2, weight: .bold)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            isSelected ? Color.accentColor : Color(nsColor: .controlBackgroundColor),
                            in: RoundedRectangle(cornerRadius: 4)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .strokeBorder(
                                    isSelected ? Color.accentColor : Color.primary.opacity(0.35),
                                    lineWidth: 0.7
                                )
                        )
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                    }
                    .buttonStyle(.plain)
                    .focusable(false)
                }
            }

            Button {
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .appFont(.caption2, weight: .bold)
                    .foregroundStyle(.secondary)
                    .padding(4)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusable(false)
            .help("パネルを閉じる")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var headerTitle: String {
        switch mode {
        case .english: return "英文NATO"
        case .japanese: return "和文通話表"
        case .cw: return "CWデコーダ"
        case .contest: return "JARLコンテストNo"
        }
    }

    @ViewBuilder
    private var myStationCallsignCard: some View {
        let trimmedMine = myCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if !trimmedMine.isEmpty {
            let spelled = RadioHelpers.phoneticSpelling(forCallsign: trimmedMine)
            if !spelled.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text("自局: \(trimmedMine)")
                        .appFont(.caption, weight: .bold, design: .monospaced)
                        .foregroundStyle(Color.black)
                    Text(spelled.map(\.word).joined(separator: " · "))
                        .appFont(.caption2, weight: .medium)
                        .foregroundStyle(Color.black)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.black.opacity(0.35), lineWidth: 0.7)
                )
            }
        }
    }

    @ViewBuilder
    private var englishContent: some View {
        myStationCallsignCard

        let trimmedMine = myCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let trimmedPartner = partnerCallsign.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if !trimmedPartner.isEmpty && trimmedPartner != trimmedMine {
            let spelled = RadioHelpers.phoneticSpelling(forCallsign: trimmedPartner)
            if !spelled.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text("相手: \(trimmedPartner)")
                        .appFont(.caption, weight: .bold, design: .monospaced)
                        .foregroundStyle(Color.black)
                    Text(spelled.map(\.word).joined(separator: " · "))
                        .appFont(.caption2, weight: .medium)
                        .foregroundStyle(Color.black)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.black.opacity(0.35), lineWidth: 0.7)
                )
            }
        }

        // Interactive text lookup & highlight
        let trimmedQuery = englishLookupText.trimmingCharacters(in: .whitespacesAndNewlines)
        let matched = trimmedQuery.isEmpty ? [] : RadioHelpers.phoneticSpelling(forCallsign: trimmedQuery)
        let matchedChars = Set(matched.map(\.char))

        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                TextField("照合テキスト入力 (例: JA1RL / TOKYO)", text: $englishLookupText)
                    .textFieldStyle(.roundedBorder)
                    .appFont(.caption, design: .monospaced)
                if !englishLookupText.isEmpty {
                    Button {
                        englishLookupText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("クリア")
                }
            }

            if !matched.isEmpty {
                let line = matched.map(\.word).joined(separator: " · ")
                HStack(alignment: .top, spacing: 6) {
                    Text(line)
                        .appFont(.caption2, weight: .bold)
                        .foregroundStyle(Color.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button {
                        onCopyText?(matched.map(\.word).joined(separator: " "), "欧文照合結果")
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .appFont(.caption2)
                    }
                    .buttonStyle(.plain)
                    .help("読みをコピー")
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 5))
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .strokeBorder(Color.accentColor.opacity(0.55), lineWidth: 0.8)
                )
            }
        }

        let letters = RadioHelpers.ituPhoneticTable.filter { $0.char.first?.isLetter == true }
        let digits = RadioHelpers.ituPhoneticTable.filter { $0.char.first?.isNumber == true }
        let columns = [GridItem(.flexible(), spacing: 5), GridItem(.flexible(), spacing: 5)]

        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(letters, id: \.char) { item in
                englishCard(char: item.char, word: item.word, isHighlighted: matchedChars.contains(item.char))
            }
        }

        Divider()
            .padding(.vertical, 4)

        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(digits, id: \.char) { item in
                englishCard(char: item.char, word: item.word, isHighlighted: matchedChars.contains(item.char))
            }
        }
    }

    private func englishCard(char: String, word: String, isHighlighted: Bool = false) -> some View {
        HStack(spacing: 6) {
            Text(char)
                .appFont(.callout, weight: .bold, design: .monospaced)
                .foregroundStyle(isHighlighted ? Color.white : Color.black)
                .frame(width: 16, alignment: .leading)
            Text(word)
                .appFont(.caption, weight: isHighlighted ? .bold : .medium)
                .foregroundStyle(isHighlighted ? Color.white : Color.black)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(isHighlighted ? Color.accentColor : Color.white, in: RoundedRectangle(cornerRadius: 5))
        .overlay(
            RoundedRectangle(cornerRadius: 5)
                .strokeBorder(isHighlighted ? Color.accentColor : Color.black.opacity(0.35), lineWidth: isHighlighted ? 1.0 : 0.7)
        )
    }

    @ViewBuilder
    private var japaneseContent: some View {
        myStationCallsignCard

        let trimmedQuery = japaneseLookupText.trimmingCharacters(in: .whitespacesAndNewlines)
        let matched = trimmedQuery.isEmpty ? [] : RadioHelpers.wabunPhoneticSpelling(for: trimmedQuery)
        let matchedChars = Set(matched.map(\.char))

        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                TextField("照合テキスト入力 (例: とうきょう / やまだ)", text: $japaneseLookupText)
                    .textFieldStyle(.roundedBorder)
                    .appFont(.caption)
                if !japaneseLookupText.isEmpty {
                    Button {
                        japaneseLookupText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("クリア")
                }
            }

            if !matched.isEmpty {
                let line = matched.map(\.phrase).joined(separator: "・")
                HStack(alignment: .top, spacing: 6) {
                    Text(line)
                        .appFont(.caption2, weight: .bold)
                        .foregroundStyle(Color.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button {
                        onCopyText?(line, "和文照合結果")
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .appFont(.caption2)
                    }
                    .buttonStyle(.plain)
                    .help("読みをコピー")
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 5))
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .strokeBorder(Color.accentColor.opacity(0.55), lineWidth: 0.8)
                )
            }
        }

        VStack(spacing: 4) {
            ForEach(Array(RadioHelpers.wabunPhoneticGojuonRows.enumerated()), id: \.offset) { idx, row in
                if idx == 10 || idx == 11 {
                    Divider()
                        .padding(.vertical, 2)
                }
                HStack(spacing: 4) {
                    ForEach(0..<5, id: \.self) { colIdx in
                        if let item = row.items[colIdx] {
                            let isHighlighted = matchedChars.contains(item.char)
                            VStack(spacing: 1) {
                                Text(item.char)
                                    .appFont(.callout, weight: .bold)
                                    .foregroundStyle(isHighlighted ? Color.white : Color.black)
                                Text(item.phrase)
                                    .appFont(size: 10, weight: isHighlighted ? .bold : .medium)
                                    .foregroundStyle(isHighlighted ? Color.white : Color.black)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.65)
                            }
                            .padding(.horizontal, 3)
                            .padding(.vertical, 4)
                            .frame(maxWidth: .infinity)
                            .background(isHighlighted ? Color.accentColor : Color.white, in: RoundedRectangle(cornerRadius: 5))
                            .overlay(
                                RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(isHighlighted ? Color.accentColor : Color.black.opacity(0.35), lineWidth: isHighlighted ? 1.0 : 0.7)
                            )
                        } else {
                            Color.clear
                                .frame(maxWidth: .infinity, minHeight: 34)
                        }
                    }
                }
            }
        }
    }
}

private struct CompactCWDecoderPanelContent: View {
    @Bindable var cwService: CWDecoderAudioService
    let onCopyText: ((String, String) -> Void)?
    @ViewState private var showMorseReference: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Controls row
            HStack(spacing: 6) {
                Button {
                    cwService.toggle()
                } label: {
                    Label(
                        cwService.isRunning ? "停止" : "デコード開始",
                        systemImage: cwService.isRunning ? "stop.circle.fill" : "mic.fill"
                    )
                    .appFont(.caption, weight: .bold)
                }
                .buttonStyle(.borderedProminent)
                .tint(cwService.isRunning ? .red : .accentColor)
                .controlSize(.small)

                Button("テスト") {
                    cwService.runSelfTest()
                }
                .controlSize(.small)

                Spacer()

                HStack(spacing: 4) {
                    Circle()
                        .fill(cwService.isToneActive ? Color.green : Color.secondary.opacity(0.25))
                        .frame(width: 8, height: 8)
                    Text("TONE")
                        .appFont(size: 9, weight: .bold, design: .monospaced)
                        .foregroundStyle(cwService.isToneActive ? .green : .secondary)
                }
            }

            // Mode picker
            Picker("符号", selection: $cwService.mode) {
                ForEach(CWMorseMode.allCases) { m in
                    Text(m.displayName).tag(m)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)

            if let err = cwService.errorMessage {
                HStack(alignment: .top, spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .appFont(.caption2)
                        .foregroundStyle(.orange)
                    Text(err)
                        .appFont(.caption2)
                        .foregroundStyle(.orange)
                }
            }

            // Signal & stats
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text("レベル")
                        .appFont(.caption2)
                        .foregroundStyle(.secondary)
                    ProgressView(value: cwService.signalLevel, total: 1.0)
                }

                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("ピーク").appFont(.caption2).foregroundStyle(.secondary)
                        HStack(spacing: 3) {
                            Text("\(Int(cwService.detectedPeakHz))Hz")
                                .appFont(.caption, weight: .bold, design: .monospaced)
                            Button("合") {
                                cwService.alignToPeakFrequency()
                            }
                            .controlSize(.mini)
                            .help("トーン周波数を検出ピークに合わせる")
                        }
                    }
                    Divider().frame(height: 24)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("推定速度").appFont(.caption2).foregroundStyle(.secondary)
                        Text(String(format: "%.0f WPM", cwService.estimatedWPM))
                            .appFont(.caption, weight: .bold, design: .monospaced)
                    }
                    Divider().frame(height: 24)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("入力符号").appFont(.caption2).foregroundStyle(.secondary)
                        Text(cwService.currentSymbols.isEmpty ? "—" : cwService.currentSymbols)
                            .appFont(.caption, weight: .bold, design: .monospaced)
                            .foregroundStyle(Color.accentColor)
                            .lineLimit(1)
                    }
                    Spacer()
                }
            }
            .padding(8)
            .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))

            // Decoded output
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("デコード結果")
                        .appFont(.caption2, weight: .bold)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("コピー") {
                        onCopyText?(cwService.decodedText, "CWデコード結果")
                    }
                    .controlSize(.mini)
                    .disabled(cwService.decodedText.isEmpty)
                    Button("クリア") {
                        cwService.clearText()
                    }
                    .controlSize(.mini)
                }

                ScrollView {
                    Text(cwService.decodedText.isEmpty ? "（ここにデコード結果が表示されます。「テスト」でも確認できます）" : cwService.decodedText)
                        .appFont(.callout, design: .monospaced)
                        .foregroundStyle(cwService.decodedText.isEmpty ? .tertiary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding(6)
                }
                .frame(minHeight: 110, maxHeight: 190)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 0.7)
                )
            }

            // Compact tuning sliders
            VStack(alignment: .leading, spacing: 6) {
                sliderRow(title: "トーン", valueText: "\(Int(cwService.targetFrequencyHz)) Hz") {
                    Slider(value: $cwService.targetFrequencyHz, in: 400...1100, step: 10)
                        .controlSize(.mini)
                }
                sliderRow(title: "感度", valueText: "\(Int(cwService.sensitivity * 100))%") {
                    Slider(value: $cwService.sensitivity, in: 0.1...1.0)
                        .controlSize(.mini)
                }
                sliderRow(title: "初期WPM", valueText: "\(Int(cwService.initialWPM))") {
                    Slider(value: $cwService.initialWPM, in: 8...35, step: 1)
                        .controlSize(.mini)
                }
            }
            .padding(8)
            .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))

            // Collapsible compact Morse reference
            DisclosureGroup("モールス符号カンペ", isExpanded: $showMorseReference) {
                morseReferenceGrid
                    .padding(.top, 4)
            }
            .appFont(.caption2, weight: .bold)
        }
    }

    private func sliderRow<C: View>(title: String, valueText: String, @ViewBuilder control: () -> C) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .appFont(.caption2)
                .foregroundStyle(.secondary)
                .frame(width: 48, alignment: .leading)
            control()
            Text(valueText)
                .appFont(size: 10, design: .monospaced)
                .foregroundStyle(.secondary)
                .frame(width: 44, alignment: .trailing)
        }
    }

    @ViewBuilder
    private var morseReferenceGrid: some View {
        if cwService.mode == .international {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)], spacing: 3) {
                ForEach(CWDecoderEngine.internationalReferenceList, id: \.symbol) { item in
                    HStack(spacing: 4) {
                        Text(item.symbol)
                            .appFont(.caption2, weight: .bold, design: .monospaced)
                            .foregroundStyle(Color.black)
                            .frame(width: item.symbol.count > 1 ? 30 : 14, alignment: .leading)
                        Text(CWDecoderEngine.formatMorseDisplay(item.code))
                            .appFont(size: 9, weight: .semibold, design: .monospaced)
                            .foregroundStyle(Color.black)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 5)
                    .padding(.vertical, 3)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 4))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(Color.black.opacity(0.3), lineWidth: 0.6)
                    )
                }
            }
        } else {
            VStack(spacing: 3) {
                ForEach(Array(CWDecoderEngine.wabunMorseGojuonRows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 3) {
                        ForEach(0..<5, id: \.self) { colIdx in
                            if let item = row.items[colIdx] {
                                VStack(spacing: 1) {
                                    Text(item.char)
                                        .appFont(size: 10, weight: .bold)
                                        .foregroundStyle(Color.black)
                                    Text(CWDecoderEngine.formatMorseDisplay(item.code))
                                        .appFont(size: 7.5, weight: .semibold, design: .monospaced)
                                        .foregroundStyle(Color.black)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.6)
                                }
                                .padding(.horizontal, 2)
                                .padding(.vertical, 3)
                                .frame(maxWidth: .infinity)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 4))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 4)
                                        .strokeBorder(Color.black.opacity(0.3), lineWidth: 0.6)
                                )
                            } else {
                                Color.clear.frame(maxWidth: .infinity, minHeight: 24)
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - JARL Contest Number Builder & Reference Cheat Sheet

public struct JARLContestNumberCheatSheetContent: View {
    public let myCallsign: String
    public let band: String
    public let modeName: String
    public let rstSent: String
    public let powerWattsText: String
    public let myQth: String
    public let myJccJcg: String
    public let jarlUpdateService: JARLJCCUpdateService?
    public let onCopyText: ((String, String) -> Void)?
    public let onApplySTX: ((String) -> Void)?

    @ViewState private var selectedPreset: JARLContestPreset = .allJA
    @ViewState private var rstInput: String = "59"
    @ViewState private var selectedAreaCode: String = "10"
    @ViewState private var jccNumberInput: String = ""
    @ViewState private var jccSearchQuery: String = ""
    @ViewState private var wattsInput: String = "10"
    @ViewState private var is50to430: Bool = false
    @ViewState private var is2400MHzOrUp: Bool = false
    @ViewState private var ageInput: String = "01"
    @ViewState private var ituZoneInput: String = "45"
    @ViewState private var nypOpNameInput: String = ""
    @ViewState private var searchQuery: String = ""
    @ViewState private var showAnnualCalendar: Bool = false
    @ViewState private var didInitialize: Bool = false

    public init(
        myCallsign: String = "",
        band: String = "",
        modeName: String = "",
        rstSent: String = "",
        powerWattsText: String = "",
        myQth: String = "",
        myJccJcg: String = "",
        jarlUpdateService: JARLJCCUpdateService? = nil,
        onCopyText: ((String, String) -> Void)? = nil,
        onApplySTX: ((String) -> Void)? = nil
    ) {
        self.myCallsign = myCallsign
        self.band = band
        self.modeName = modeName
        self.rstSent = rstSent
        self.powerWattsText = powerWattsText
        self.myQth = myQth
        self.myJccJcg = myJccJcg
        self.jarlUpdateService = jarlUpdateService
        self.onCopyText = onCopyText
        self.onApplySTX = onApplySTX
    }

    private var registeredPresets: [JARLContestPreset] {
        JARLContestPreset.allCases.filter { $0 != .custom }
    }

    private var parsedWatts: Double {
        let cleaned = wattsInput
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
            .replacingOccurrences(of: "W", with: "")
            .replacingOccurrences(of: ",", with: "")
        return max(0, Double(cleaned) ?? 10.0)
    }

    private var activeScheme: JARLPowerRuleScheme {
        selectedPreset.powerRuleScheme
    }

    private var activePowerCode: JARLContestPowerCode {
        JARLContestNumberCatalog.powerCode(watts: parsedWatts, is50to430MHz: is50to430, scheme: activeScheme)
    }

    private var usesCityGunMode: Bool {
        selectedPreset == .acag || ((selectedPreset == .sixMeterAndDown || selectedPreset == .fieldDay) && is2400MHzOrUp)
    }

    private var activeLocationNumber: String {
        if usesCityGunMode {
            let digits = JARLContestNumberCatalog.extractJCCJCGDigits(jccNumberInput)
            return digits.isEmpty ? "100116" : digits
        }
        return selectedAreaCode.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var contestNumberSuffix: String {
        switch selectedPreset.exchangeKind {
        case .nypOperatorName:
            let op = nypOpNameInput.trimmingCharacters(in: .whitespacesAndNewlines)
            return op.isEmpty ? "タロウ" : op
        case .ageOr01:
            let a = ageInput.trimmingCharacters(in: .whitespacesAndNewlines)
            return a.isEmpty ? "01" : a
        case .ituZone:
            let z = ituZoneInput.trimmingCharacters(in: .whitespacesAndNewlines)
            return z.isEmpty ? "45" : z
        case .areaAndPower, .cityGunAndPower, .custom:
            return JARLContestNumberCatalog.contestNumberSuffix(
                areaCode: activeLocationNumber,
                watts: parsedWatts,
                is50to430MHz: is50to430,
                scheme: activeScheme
            )
        }
    }

    private var fullContestNumber: String {
        let trimmedRST = rstInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if selectedPreset.exchangeKind == .nypOperatorName {
            return trimmedRST.isEmpty ? contestNumberSuffix : "\(trimmedRST) \(contestNumberSuffix)"
        }
        return "\(trimmedRST)\(contestNumberSuffix)"
    }

    private var portableExample: JARLPortableExample {
        JARLContestNumberCatalog.portableExample(baseCallsign: myCallsign, areaCode: selectedAreaCode)
    }

    private var phoneReading: String {
        let trimmedRST = rstInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let rstPart = trimmedRST.isEmpty ? "" : "\(trimmedRST) "
        switch selectedPreset.exchangeKind {
        case .nypOperatorName:
            return "\(rstPart)\(contestNumberSuffix)"
        case .ageOr01:
            return "\(rstPart)エイジ \(contestNumberSuffix)"
        case .ituZone:
            return "\(rstPart)ゾーン \(contestNumberSuffix)"
        case .areaAndPower, .cityGunAndPower, .custom:
            return "\(rstPart)\(activeLocationNumber) \(activePowerCode.phoneticWord)"
        }
    }

    private var currentYear: Int {
        Calendar(identifier: .gregorian).component(.year, from: Date())
    }

    public var body: some View {
        let _ = jarlUpdateService?.shichoDatasetVersion ?? 0
        let _ = jarlUpdateService?.datasetVersion ?? 0
        let selectedEntry = JARLContestNumberCatalog.entry(forCode: selectedAreaCode)
        let filteredEntries = JARLContestNumberCatalog.search(query: searchQuery)
        let notes = JARLContestNumberCatalog.currentNotes

        VStack(alignment: .leading, spacing: 10) {
            // Contest selector
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Picker("コンテスト", selection: $selectedPreset) {
                        ForEach(registeredPresets) { p in
                            Text(p.displayName).tag(p)
                        }
                    }
                    .labelsHidden()
                    .controlSize(.small)

                    Link("規約", destination: selectedPreset.rulesURL)
                        .appFont(.caption2, weight: .bold)
                }

                Text("\(JARLContestExporter.formattedIntervalSummary(for: selectedPreset, year: currentYear)) ・ \(selectedPreset.bandsSummary)")
                    .appFont(.caption2, design: .monospaced)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text(selectedPreset.exchangeSummary)
                    .appFont(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(8)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))

            // Builder card
            VStack(alignment: .leading, spacing: 8) {
                switch selectedPreset.exchangeKind {
                case .areaAndPower, .cityGunAndPower, .custom:
                    if selectedPreset == .sixMeterAndDown || selectedPreset == .fieldDay {
                        Picker("周波数区分", selection: $is2400MHzOrUp) {
                            Text(selectedPreset == .sixMeterAndDown ? "50〜1200MHz (地域No)" : "1.9〜1200MHz (地域No)").tag(false)
                            Text("2400MHz〜 (市郡区No)").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .controlSize(.small)
                    }

                    HStack(spacing: 6) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("RST").appFont(.caption2).foregroundStyle(.secondary)
                            TextField("59", text: $rstInput)
                                .textFieldStyle(.roundedBorder)
                                .appFont(.caption, weight: .bold, design: .monospaced)
                                .frame(width: 54)
                        }

                        if usesCityGunMode {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("市・郡・区No").appFont(.caption2).foregroundStyle(.secondary)
                                TextField("100116", text: $jccNumberInput)
                                    .textFieldStyle(.roundedBorder)
                                    .appFont(.caption, weight: .bold, design: .monospaced)
                                    .frame(width: 78)
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("地域No").appFont(.caption2).foregroundStyle(.secondary)
                                TextField("10", text: $selectedAreaCode)
                                    .textFieldStyle(.roundedBorder)
                                    .appFont(.caption, weight: .bold, design: .monospaced)
                                    .frame(width: 54)
                            }
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("電力(W)").appFont(.caption2).foregroundStyle(.secondary)
                            TextField("10", text: $wattsInput)
                                .textFieldStyle(.roundedBorder)
                                .appFont(.caption, weight: .bold, design: .monospaced)
                                .frame(width: 56)
                        }

                        Spacer()

                        if !usesCityGunMode {
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("選択中").appFont(.caption2).foregroundStyle(.secondary)
                                Text(selectedEntry?.displayTitle ?? "—")
                                    .appFont(.caption, weight: .bold)
                                    .lineLimit(1)
                            }
                        }
                    }

                    // Quick watts presets
                    HStack(spacing: 4) {
                        let presets = selectedPreset == .fieldDay ? [5, 10, 20, 50] : [5, 10, 20, 50, 100, 200]
                        ForEach(presets, id: \.self) { w in
                            Button("\(w)W") {
                                wattsInput = "\(w)"
                            }
                            .controlSize(.mini)
                            .buttonStyle(.bordered)
                        }
                        Spacer()
                    }

                    if activeScheme != .max100W_vhf20W {
                        Picker("バンド区分", selection: $is50to430) {
                            Text(selectedPreset == .allJA ? "HF (3.5〜28MHz)" : "HF / 1200MHz〜").tag(false)
                            Text(selectedPreset == .allJA ? "50MHz" : "50〜430MHz").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .controlSize(.small)
                    }

                case .ageOr01:
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("RST").appFont(.caption2).foregroundStyle(.secondary)
                            TextField("599", text: $rstInput)
                                .textFieldStyle(.roundedBorder)
                                .appFont(.caption, weight: .bold, design: .monospaced)
                                .frame(width: 64)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(selectedPreset == .worldWideRTTY ? "年齢 (01 / 00 / 99 可)" : "年齢 (または 01)").appFont(.caption2).foregroundStyle(.secondary)
                            TextField("01", text: $ageInput)
                                .textFieldStyle(.roundedBorder)
                                .appFont(.caption, weight: .bold, design: .monospaced)
                                .frame(width: 90)
                        }
                        Spacer()
                    }

                case .ituZone:
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("RS(T)").appFont(.caption2).foregroundStyle(.secondary)
                            TextField("599", text: $rstInput)
                                .textFieldStyle(.roundedBorder)
                                .appFont(.caption, weight: .bold, design: .monospaced)
                                .frame(width: 64)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("ITUゾーン (JA本土=45)").appFont(.caption2).foregroundStyle(.secondary)
                            TextField("45", text: $ituZoneInput)
                                .textFieldStyle(.roundedBorder)
                                .appFont(.caption, weight: .bold, design: .monospaced)
                                .frame(width: 90)
                        }
                        Spacer()
                    }

                case .nypOperatorName:
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("RS(T)").appFont(.caption2).foregroundStyle(.secondary)
                            TextField("59", text: $rstInput)
                                .textFieldStyle(.roundedBorder)
                                .appFont(.caption, weight: .bold, design: .monospaced)
                                .frame(width: 64)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("オペレーター名").appFont(.caption2).foregroundStyle(.secondary)
                            TextField("タロウ", text: $nypOpNameInput)
                                .textFieldStyle(.roundedBorder)
                                .appFont(.caption, weight: .bold)
                        }
                    }
                    Text("20局以上との完全交信でNYPステッカー申請可（重複局は全バンド通算1局）")
                        .appFont(.caption2)
                        .foregroundStyle(.secondary)
                }

                // Result banner
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(fullContestNumber)
                            .appFont(.title2, weight: .bold, design: .monospaced)
                            .foregroundStyle(Color.primary)
                        Text("STX: \(contestNumberSuffix)  ・  \(phoneReading)")
                            .appFont(.caption2, design: .monospaced)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    if let onApplySTX {
                        Button("送信Noに反映") {
                            onApplySTX(contestNumberSuffix)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    Button {
                        onCopyText?(fullContestNumber, "コンテストナンバー")
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .controlSize(.small)
                    .help("フルのコンテストナンバーをコピー")
                }
                .padding(8)
                .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.accentColor.opacity(0.35), lineWidth: 0.7)
                )
            }
            .padding(8)
            .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 7))

            // 注1: Contest-specific power table (for domestic contests)
            if selectedPreset.exchangeKind == .areaAndPower || selectedPreset.exchangeKind == .cityGunAndPower {
                VStack(alignment: .leading, spacing: 4) {
                    Text("（注1）空中線電力別の表記 — \(selectedPreset.shortName)")
                        .appFont(.caption2, weight: .bold)
                    ForEach(activeScheme.applicableCodes) { p in
                        let isActive = (p == activePowerCode)
                        HStack(spacing: 8) {
                            Text(p.rawValue)
                                .appFont(.callout, weight: .bold, design: .monospaced)
                                .frame(width: 22, alignment: .center)
                                .foregroundStyle(isActive ? Color.white : Color.primary)
                                .background(
                                    isActive ? Color.accentColor : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 4)
                                )
                            Text(activeScheme.rangeSummary(for: p))
                                .appFont(.caption2, weight: isActive ? .bold : .regular)
                            Spacer()
                            Text(p.phoneticWord)
                                .appFont(.caption2, design: .monospaced)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(
                            isActive ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.05),
                            in: RoundedRectangle(cornerRadius: 4)
                        )
                    }
                    Text(activeScheme.footnote)
                        .appFont(.caption2)
                        .foregroundStyle(.secondary)
                }

                // 注2: Portable example
                VStack(alignment: .leading, spacing: 3) {
                    Text("（注2）移動局の移動先送出")
                        .appFont(.caption2, weight: .bold)
                    Text("電信: \(portableExample.cwDisplay)　/　電話: \(portableExample.phoneDisplay)")
                        .appFont(.caption, weight: .bold, design: .monospaced)
                    Text("（例: JA1RL/φ ・ JA1RLポータブルφ）")
                        .appFont(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(.quaternary.opacity(0.30), in: RoundedRectangle(cornerRadius: 6))
            }

            // JCC/JCG quick search when city/gun mode is active
            if usesCityGunMode {
                VStack(alignment: .leading, spacing: 6) {
                    Text("市・郡・区ナンバー検索（JCC / JCG・政令区）")
                        .appFont(.caption2, weight: .bold)
                    TextField("検索: 例 豊島区 / 西多摩郡 / 100116", text: $jccSearchQuery)
                        .textFieldStyle(.roundedBorder)
                        .appFont(.caption)
                    let trimmed = jccSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        let results = JCCJCGResolver.search(trimmed, limit: 20)
                        VStack(spacing: 2) {
                            ForEach(results) { item in
                                Button {
                                    jccNumberInput = item.code
                                } label: {
                                    HStack(spacing: 6) {
                                        Text(item.code)
                                            .appFont(.caption, weight: .bold, design: .monospaced)
                                            .frame(width: 52, alignment: .leading)
                                        Text(item.fullDisplayName)
                                            .appFont(.caption)
                                            .lineLimit(1)
                                        Spacer()
                                        Text(item.kind.rawValue)
                                            .appFont(.caption2, design: .monospaced)
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 4))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    } else {
                        Text("※政令指定都市の区は市ナンバーではなく6桁の区ナンバーを使用（例: 豊島区 100116）")
                            .appFont(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // 別表: shicho-list.txt with online update (when area code mode is active)
            if selectedPreset.exchangeKind == .areaAndPower && !usesCityGunMode {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text("別表: 都府県・地域ナンバー")
                            .appFont(.caption2, weight: .bold)
                        Spacer()
                        if let svc = jarlUpdateService {
                            if svc.isUsingDownloadedShicho {
                                Button("元に戻す") {
                                    svc.resetShichoToBuiltIn()
                                }
                                .controlSize(.mini)
                                .disabled(svc.isUpdatingShicho)
                            }
                            Button {
                                Task { await svc.refreshShichoFromJARL() }
                            } label: {
                                if svc.isUpdatingShicho {
                                    ProgressView().controlSize(.mini)
                                } else {
                                    Text("公式更新")
                                }
                            }
                            .controlSize(.mini)
                            .disabled(svc.isUpdatingShicho)
                        }
                        Link("公式表", destination: JARLContestNumberCatalog.officialListURL)
                            .appFont(.caption2)
                    }

                    if let svc = jarlUpdateService {
                        HStack(spacing: 6) {
                            if svc.isUsingDownloadedShicho, let dt = svc.shichoUpdatedAt {
                                Text("JARL公式取得済（\(formattedDate(dt))）")
                                    .appFont(.caption2)
                                    .foregroundStyle(.green)
                            } else {
                                Text("内蔵データ（shicho-list.txt）")
                                    .appFont(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(JARLContestNumberCatalog.currentEntries.count) 地域")
                                .appFont(.caption2, design: .monospaced)
                                .foregroundStyle(.secondary)
                        }
                        if let err = svc.shichoErrorMessage {
                            Text(err).appFont(.caption2).foregroundStyle(.red)
                        } else if let msg = svc.shichoStatusMessage {
                            Text(msg).appFont(.caption2).foregroundStyle(.green)
                        }
                    }

                    TextField("検索: 例 10 / 札幌 / 石狩 / Ogasawara", text: $searchQuery)
                        .textFieldStyle(.roundedBorder)
                        .appFont(.caption)

                    VStack(spacing: 2) {
                        ForEach(filteredEntries) { entry in
                            let isSelected = (selectedAreaCode.trimmingCharacters(in: .whitespaces) == entry.code)
                            Button {
                                selectedAreaCode = entry.code
                            } label: {
                                HStack(spacing: 6) {
                                    Text(entry.code)
                                        .appFont(.caption, weight: .bold, design: .monospaced)
                                        .frame(width: 30, alignment: .leading)
                                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                                    Text(entry.displayTitle)
                                        .appFont(.caption, weight: isSelected ? .bold : .regular)
                                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                                        .lineLimit(1)
                                    if !entry.nameRomaji.isEmpty {
                                        Text(entry.nameRomaji)
                                            .appFont(.caption2)
                                            .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Color.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Text("\(entry.callArea)エリア")
                                        .appFont(.caption2, design: .monospaced)
                                        .foregroundStyle(isSelected ? Color.white.opacity(0.9) : Color.secondary)
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(
                                    isSelected ? Color.accentColor : Color.secondary.opacity(0.06),
                                    in: RoundedRectangle(cornerRadius: 4)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if !notes.isEmpty {
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(Array(notes.enumerated()), id: \.offset) { _, note in
                                Text(note)
                                    .appFont(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.top, 4)
                    }
                }
            }

            // Annual calendar of all registered JARL / IARU contests
            DisclosureGroup("年間 JARL コンテスト目安時期一覧", isExpanded: $showAnnualCalendar) {
                VStack(spacing: 4) {
                    ForEach(registeredPresets) { p in
                        let isCur = (p == selectedPreset)
                        HStack(alignment: .top, spacing: 6) {
                            Button {
                                selectedPreset = p
                            } label: {
                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(spacing: 5) {
                                        Text(p.displayName)
                                            .appFont(.caption2, weight: isCur ? .bold : .semibold)
                                            .foregroundStyle(isCur ? Color.accentColor : Color.primary)
                                        Text(p.seasonalSummary)
                                            .appFont(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Text(verbatim: "\(currentYear)年: \(JARLContestExporter.formattedIntervalSummary(for: p, year: currentYear))")
                                        .appFont(.caption2, design: .monospaced)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                            Link("規約", destination: p.rulesURL)
                                .appFont(.caption2)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .background(
                            isCur ? Color.accentColor.opacity(0.10) : Color.secondary.opacity(0.05),
                            in: RoundedRectangle(cornerRadius: 4)
                        )
                    }
                }
                .padding(.top, 4)
            }
            .appFont(.caption2, weight: .bold)
        }
        .onAppear {
            guard !didInitialize else { return }
            didInitialize = true
            syncFromContext()
        }
    }

    private func syncFromContext() {
        let trimmedRST = rstSent.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedRST.isEmpty {
            rstInput = trimmedRST
        } else if modeName.uppercased().contains("CW") {
            rstInput = "599"
        } else {
            rstInput = "59"
        }

        let trimmedWatts = powerWattsText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedWatts.isEmpty {
            wattsInput = trimmedWatts
        }

        is50to430 = JARLContestNumberCatalog.is50to430MHzBand(band)

        if let inferred = JARLContestNumberCatalog.inferAreaCode(fromJCCJCG: myJccJcg, qth: myQth) {
            selectedAreaCode = inferred
        }

        let digits = JARLContestNumberCatalog.extractJCCJCGDigits(myJccJcg)
        if !digits.isEmpty {
            jccNumberInput = digits
        }
    }

    private func formattedDate(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "ja_JP")
        fmt.dateFormat = "yyyy/MM/dd"
        return fmt.string(from: date)
    }
}
