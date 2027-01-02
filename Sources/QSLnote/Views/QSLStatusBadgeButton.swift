import SwiftUI
import QSLnoteCore
import QSLnoteShared

/// Compact 3-state badge button for QSL outgoing status: `—` (none) → `予` (queued) → `送` (sent).
public struct QSLStatusBadgeButton: View {
    @Environment(\.uiTextSize) private var uiTextSize
    public let status: QSLSendStatus
    public let prefixLabel: String
    public let compact: Bool
    public let onCycle: () -> Void
    public let onSelect: (QSLSendStatus) -> Void

    public init(
        status: QSLSendStatus,
        prefixLabel: String = "",
        compact: Bool = false,
        onCycle: @escaping () -> Void,
        onSelect: @escaping (QSLSendStatus) -> Void
    ) {
        self.status = status
        self.prefixLabel = prefixLabel
        self.compact = compact
        self.onCycle = onCycle
        self.onSelect = onSelect
    }

    private var foregroundColor: Color {
        switch status {
        case .none: return .secondary
        case .queued: return .orange
        case .sent: return .green
        }
    }

    private var backgroundColor: Color {
        switch status {
        case .none: return Color.secondary.opacity(0.14)
        case .queued: return Color.orange.opacity(0.20)
        case .sent: return Color.green.opacity(0.20)
        }
    }

    public var body: some View {
        Button {
            onCycle()
        } label: {
            Text(status.shortLabel)
                .appFont(size: compact ? 10 : 11, weight: .bold)
                .foregroundStyle(foregroundColor)
                .frame(
                    width: ((compact ? 22 : 26) * uiTextSize.scaleFactor).rounded(),
                    height: ((compact ? 17 : 19) * uiTextSize.scaleFactor).rounded()
                )
                .background(backgroundColor, in: RoundedRectangle(cornerRadius: 4))
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(foregroundColor.opacity(status == .none ? 0.25 : 0.45), lineWidth: 0.7)
                )
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help("\(prefixLabel.isEmpty ? "" : "\(prefixLabel) 送信: ")\(status.displayName)（クリックで切替 / 右クリックで選択）")
        .contextMenu {
            ForEach(QSLSendStatus.allCases) { option in
                Button {
                    onSelect(option)
                } label: {
                    if option == status {
                        Label(option.displayName, systemImage: "checkmark")
                    } else {
                        Text(option.displayName)
                    }
                }
            }
        }
    }
}

/// Compact 3-state badge button for QSL incoming status: `—` (none) → `未` (pending) → `受` (received).
public struct QSLReceiveBadgeButton: View {
    @Environment(\.uiTextSize) private var uiTextSize
    public let status: QSLReceiveStatus
    public let prefixLabel: String
    public let compact: Bool
    public let onCycle: () -> Void
    public let onSelect: (QSLReceiveStatus) -> Void

    public init(
        status: QSLReceiveStatus,
        prefixLabel: String = "",
        compact: Bool = false,
        onCycle: @escaping () -> Void,
        onSelect: @escaping (QSLReceiveStatus) -> Void
    ) {
        self.status = status
        self.prefixLabel = prefixLabel
        self.compact = compact
        self.onCycle = onCycle
        self.onSelect = onSelect
    }

    private var foregroundColor: Color {
        switch status {
        case .none: return .secondary
        case .pending: return .blue
        case .received: return .green
        }
    }

    private var backgroundColor: Color {
        switch status {
        case .none: return Color.secondary.opacity(0.14)
        case .pending: return Color.blue.opacity(0.18)
        case .received: return Color.green.opacity(0.20)
        }
    }

    public var body: some View {
        Button {
            onCycle()
        } label: {
            Text(status.shortLabel)
                .appFont(size: compact ? 10 : 11, weight: .bold)
                .foregroundStyle(foregroundColor)
                .frame(
                    width: ((compact ? 22 : 26) * uiTextSize.scaleFactor).rounded(),
                    height: ((compact ? 17 : 19) * uiTextSize.scaleFactor).rounded()
                )
                .background(backgroundColor, in: RoundedRectangle(cornerRadius: 4))
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(foregroundColor.opacity(status == .none ? 0.25 : 0.45), lineWidth: 0.7)
                )
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help("\(prefixLabel.isEmpty ? "" : "\(prefixLabel) 受領: ")\(status.displayName)（クリックで切替 / 右クリックで選択）")
        .contextMenu {
            ForEach(QSLReceiveStatus.allCases) { option in
                Button {
                    onSelect(option)
                } label: {
                    if option == status {
                        Label(option.displayName, systemImage: "checkmark")
                    } else {
                        Text(option.displayName)
                    }
                }
            }
        }
    }
}

/// Unified symmetric `[title] [—/予/送] [—/未/受]` control.
public struct QSLCompactControl: View {
    public let title: String?
    public let status: QSLSendStatus
    public let rcvdStatus: QSLReceiveStatus
    public let compact: Bool
    public let onStatusChange: (QSLSendStatus) -> Void
    public let onRcvdStatusChange: (QSLReceiveStatus) -> Void

    public init(
        title: String? = nil,
        status: QSLSendStatus,
        rcvdStatus: QSLReceiveStatus,
        compact: Bool = false,
        onStatusChange: @escaping (QSLSendStatus) -> Void,
        onRcvdStatusChange: @escaping (QSLReceiveStatus) -> Void
    ) {
        self.title = title
        self.status = status
        self.rcvdStatus = rcvdStatus
        self.compact = compact
        self.onStatusChange = onStatusChange
        self.onRcvdStatusChange = onRcvdStatusChange
    }

    public var body: some View {
        HStack(spacing: compact ? 3 : 4) {
            if let title {
                Text(title)
                    .appFont(.caption, weight: .bold)
                    .foregroundStyle(.secondary)
            }
            QSLStatusBadgeButton(
                status: status,
                prefixLabel: title ?? "",
                compact: compact,
                onCycle: { onStatusChange(status.next) },
                onSelect: { onStatusChange($0) }
            )
            QSLReceiveBadgeButton(
                status: rcvdStatus,
                prefixLabel: title ?? "",
                compact: compact,
                onCycle: { onRcvdStatusChange(rcvdStatus.next) },
                onSelect: { onRcvdStatusChange($0) }
            )
        }
    }
}
