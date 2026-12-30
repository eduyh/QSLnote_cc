import SwiftUI
import QSLnoteCore

public enum PhoneticCheatSheetMode: String, Equatable, CaseIterable, Sendable {
    case english = "英文"
    case japanese = "和文"
}

public struct PhoneticCheatSheetPanel: View {
    public let mode: PhoneticCheatSheetMode
    public let partnerCallsign: String
    public let myCallsign: String
    public let onSelectMode: (PhoneticCheatSheetMode) -> Void
    public let onClose: () -> Void

    public init(
        mode: PhoneticCheatSheetMode,
        partnerCallsign: String,
        myCallsign: String,
        onSelectMode: @escaping (PhoneticCheatSheetMode) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.mode = mode
        self.partnerCallsign = partnerCallsign
        self.myCallsign = myCallsign
        self.onSelectMode = onSelectMode
        self.onClose = onClose
    }

    public var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if mode == .english {
                        englishContent
                    } else {
                        japaneseContent
                    }
                }
                .padding(10)
            }
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var headerBar: some View {
        HStack(spacing: 6) {
            Text(mode == .english ? "欧文フォネティック" : "和文通話表")
                .font(.caption.bold())
                .lineLimit(1)

            Spacer(minLength: 4)

            HStack(spacing: 3) {
                ForEach(PhoneticCheatSheetMode.allCases, id: \.self) { target in
                    let isSelected = (mode == target)
                    Button {
                        onSelectMode(target)
                    } label: {
                        Text(target.rawValue)
                            .font(.caption2.bold())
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
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)
                    .padding(4)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusable(false)
            .help("カンペを閉じる")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.bar)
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
                        .font(.system(.caption, design: .monospaced).bold())
                        .foregroundStyle(Color.black)
                    Text(spelled.map(\.word).joined(separator: " · "))
                        .font(.caption2.weight(.medium))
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
                .font(.system(.callout, design: .monospaced).bold())
                .foregroundStyle(Color.black)
                .frame(width: 16, alignment: .leading)
            Text(word)
                .font(.caption.weight(.medium))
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
                                    .font(.callout.bold())
                                    .foregroundStyle(Color.black)
                                Text(item.phrase)
                                    .font(.system(size: 10, weight: .medium))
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
