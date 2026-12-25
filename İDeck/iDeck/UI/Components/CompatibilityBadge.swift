import SwiftUI

/// Compact Steam Deck-style compatibility pill badge.
public struct CompatibilityBadge: View {
    let status: CompatibilityStatus
    var compact: Bool = false

    public init(status: CompatibilityStatus, compact: Bool = false) {
        self.status = status
        self.compact = compact
    }

    private var tintColor: Color {
        switch status {
        case .playable: return Color(hex: "#22C55E")
        case .experimental: return Color(hex: "#F59E0B")
        case .runtimeNotReady: return Color(hex: "#38BDF8")
        case .incompatible: return Color(hex: "#EF4444")
        case .prohibitedByPolicy: return Color(hex: "#DC2626")
        }
    }

    public var body: some View {
        HStack(spacing: 5) {
            Image(systemName: status.symbolName)
                .font(.system(size: compact ? 10 : 12, weight: .bold))
            Text(compact ? status.shortLabel : status.displayTitle)
                .font(.system(size: compact ? 10 : 12, weight: .bold, design: .rounded))
                .lineLimit(1)
        }
        .foregroundColor(tintColor)
        .padding(.horizontal, compact ? 8 : 10)
        .padding(.vertical, compact ? 4 : 5)
        .background(Capsule().fill(tintColor.opacity(0.16)))
        .overlay(Capsule().stroke(tintColor.opacity(0.45), lineWidth: 1))
    }
}
