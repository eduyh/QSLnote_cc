import SwiftUI
import QSLnoteCore

public enum PhoneticCheatSheetMode: String, Equatable, CaseIterable, Sendable {
    case english = "英文"
    case japanese = "和文"
    case cw = "CW"
}

public struct PhoneticCheatSheetPanel: View {
    public let mode: PhoneticCheatSheetMode
    public let partnerCallsign: String
    public let myCallsign: String
    public let cwService: CWDecoderAudioService?
    public let onSelectMode: (PhoneticCheatSheetMode) -> Void
    public let onClose: () -> Void
    public let onCopyText: ((String, String) -> Void)?

    public init(
        mode: PhoneticCheatSheetMode,
        partnerCallsign: String,
        myCallsign: String,
        cwService: CWDecoderAudioService? = nil,
        onSelectMode: @escaping (PhoneticCheatSheetMode) -> Void,
        onClose: @escaping () -> Void,
        onCopyText: ((String, String) -> Void)? = nil
    ) {
        self.mode = mode
        self.partnerCallsign = partnerCallsign
        self.myCallsign = myCallsign
        self.cwService = cwService
        self.onSelectMode = onSelectMode
        self.onClose = onClose
        self.onCopyText = onCopyText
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
        case .english: return "欧文フォネティック"
        case .japanese: return "和文通話表"
        case .cw: return "CWデコーダ"
        }
    }

    @ViewBuilder
    private var englishContent: some View {
        let trimmedPartner = partnerCallsign.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMine = myCallsign.trimmingCharacters(in: .whitespacesAndNewlines)
        let liveTarget: (label: String, call: String)? = {
            if !trimmedPartner.isEmpty { return ("相手", trimmedPartner.uppercased()) }
            if !trimmedMine.isEmpty { return ("自局", trimmedMine.uppercased()) }
            return nil
        }()

        if let target = liveTarget {
            let spelled = RadioHelpers.phoneticSpelling(forCallsign: target.call)
            if !spelled.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(target.label): \(target.call)")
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

        let letters = RadioHelpers.ituPhoneticTable.filter { $0.char.first?.isLetter == true }
        let digits = RadioHelpers.ituPhoneticTable.filter { $0.char.first?.isNumber == true }
        let columns = [GridItem(.flexible(), spacing: 5), GridItem(.flexible(), spacing: 5)]

        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(letters, id: \.char) { item in
                englishCard(char: item.char, word: item.word)
            }
        }

        Divider()
            .padding(.vertical, 4)

        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(digits, id: \.char) { item in
                englishCard(char: item.char, word: item.word)
            }
        }
    }

    private func englishCard(char: String, word: String) -> some View {
        HStack(spacing: 6) {
            Text(char)
                .appFont(.callout, weight: .bold, design: .monospaced)
                .foregroundStyle(Color.black)
                .frame(width: 16, alignment: .leading)
            Text(word)
                .appFont(.caption, weight: .medium)
                .foregroundStyle(Color.black)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 5))
        .overlay(
            RoundedRectangle(cornerRadius: 5)
                .strokeBorder(Color.black.opacity(0.35), lineWidth: 0.7)
        )
    }

    private var japaneseContent: some View {
        VStack(spacing: 4) {
            ForEach(Array(RadioHelpers.wabunPhoneticGojuonRows.enumerated()), id: \.offset) { idx, row in
                if idx == 10 || idx == 11 {
                    Divider()
                        .padding(.vertical, 2)
                }
                HStack(spacing: 4) {
                    ForEach(0..<5, id: \.self) { colIdx in
                        if let item = row.items[colIdx] {
                            VStack(spacing: 1) {
                                Text(item.char)
                                    .appFont(.callout, weight: .bold)
                                    .foregroundStyle(Color.black)
                                Text(item.phrase)
                                    .appFont(size: 10, weight: .medium)
                                    .foregroundStyle(Color.black)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.65)
                            }
                            .padding(.horizontal, 3)
                            .padding(.vertical, 4)
                            .frame(maxWidth: .infinity)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 5))
                            .overlay(
                                RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(Color.black.opacity(0.35), lineWidth: 0.7)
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
