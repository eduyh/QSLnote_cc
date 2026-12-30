import Foundation
import CoreGraphics

public enum UITextSize: Int, CaseIterable, Identifiable, Codable, Sendable {
    case standard = 0
    case large = 1
    case extraLarge = 2

    public var id: Int { rawValue }

    public var displayName: String {
        switch self {
        case .standard: return "標準"
        case .large: return "大きめ"
        case .extraLarge: return "特大"
        }
    }

    public var shortLabel: String {
        switch self {
        case .standard: return "標準"
        case .large: return "大"
        case .extraLarge: return "特大"
        }
    }

    public var scaleFactor: CGFloat {
        switch self {
        case .standard: return 1.0
        case .large: return 1.22
        case .extraLarge: return 1.42
        }
    }

    public var minPointSize: CGFloat {
        switch self {
        case .standard: return 0
        case .large: return 12.5
        case .extraLarge: return 14.5
        }
    }

    public var canDecrease: Bool { rawValue > 0 }
    public var canIncrease: Bool { rawValue < Self.extraLarge.rawValue }

    public var decreased: UITextSize {
        UITextSize(rawValue: max(0, rawValue - 1)) ?? .standard
    }

    public var increased: UITextSize {
        UITextSize(rawValue: min(Self.extraLarge.rawValue, rawValue + 1)) ?? .extraLarge
    }

    public func scaledSize(_ base: CGFloat, respectFloor: Bool = true) -> CGFloat {
        guard self != .standard else { return base }
        let scaled = (base * scaleFactor).rounded(.toNearestOrAwayFromZero)
        if respectFloor && base < 24 {
            return max(minPointSize, scaled)
        }
        return scaled
    }
}
