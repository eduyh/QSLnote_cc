import SwiftUI
import QSLnoteCore

private struct UITextSizeKey: EnvironmentKey {
    static let defaultValue: UITextSize = .standard
}

public extension EnvironmentValues {
    var uiTextSize: UITextSize {
        get { self[UITextSizeKey.self] }
        set { self[UITextSizeKey.self] = newValue }
    }
}

public enum AppTextStyle: Sendable {
    case caption2
    case caption
    case footnote
    case subheadline
    case callout
    case body
    case headline
    case title3
    case title2
    case title
    case largeTitle

    public var baseSize: CGFloat {
        switch self {
        case .caption2: return 10
        case .caption: return 11
        case .footnote: return 11.5
        case .subheadline: return 12
        case .callout: return 12.5
        case .body: return 13
        case .headline: return 13.5
        case .title3: return 16
        case .title2: return 19
        case .title: return 22
        case .largeTitle: return 26
        }
    }

    public var defaultWeight: Font.Weight {
        switch self {
        case .headline: return .semibold
        default: return .regular
        }
    }
}

private struct AppScaledFontModifier: ViewModifier {
    @Environment(\.uiTextSize) private var uiTextSize
    let baseSize: CGFloat
    let weight: Font.Weight
    let design: Font.Design
    let monospacedDigit: Bool
    let respectFloor: Bool

    func body(content: Content) -> some View {
        let size = uiTextSize.scaledSize(baseSize, respectFloor: respectFloor)
        let baseFont = Font.system(size: size, weight: weight, design: design)
        content.font(monospacedDigit ? baseFont.monospacedDigit() : baseFont)
    }
}

public extension View {
    func appFont(
        _ style: AppTextStyle,
        weight: Font.Weight? = nil,
        design: Font.Design = .default,
        monospacedDigit: Bool = false
    ) -> some View {
        modifier(AppScaledFontModifier(
            baseSize: style.baseSize,
            weight: weight ?? style.defaultWeight,
            design: design,
            monospacedDigit: monospacedDigit,
            respectFloor: true
        ))
    }

    func appFont(
        size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design = .default,
        monospacedDigit: Bool = false,
        respectFloor: Bool = true
    ) -> some View {
        modifier(AppScaledFontModifier(
            baseSize: size,
            weight: weight,
            design: design,
            monospacedDigit: monospacedDigit,
            respectFloor: respectFloor
        ))
    }

    func appTextScaling(_ textSize: UITextSize) -> some View {
        #if os(macOS)
        self
            .environment(\.uiTextSize, textSize)
            .font(.system(size: textSize.scaledSize(13, respectFloor: false)))
            .controlSize(textSize == .extraLarge ? .large : .regular)
            .environment(\.defaultMinListRowHeight, (24 * textSize.scaleFactor).rounded())
        #else
        self
            .environment(\.uiTextSize, textSize)
            .font(.system(size: textSize.scaledSize(15, respectFloor: false)))
            .dynamicTypeSize(
                textSize == .standard ? .large : (textSize == .large ? .xLarge : .xxxLarge)
            )
        #endif
    }
}
