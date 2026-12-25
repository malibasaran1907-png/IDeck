import SwiftUI

/// SteamOS-inspired persistent bottom hint bar displaying controller connection state
/// and contextual gamepad action glyphs.
public struct ControllerHUDHintBar: View {
    let controllerService: ControllerService
    let selectedTab: GamingTab
    let palette: iDeckThemePalette

    public init(
        controllerService: ControllerService,
        selectedTab: GamingTab,
        palette: iDeckThemePalette
    ) {
        self.controllerService = controllerService
        self.selectedTab = selectedTab
        self.palette = palette
    }

    public var body: some View {
        HStack(spacing: 14) {
            HStack(spacing: 6) {
                Circle()
                    .fill(controllerService.hasConnectedController ? Color.green : Color.orange.opacity(0.8))
                    .frame(width: 8, height: 8)
                Image(systemName: "gamecontroller.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(controllerService.hasConnectedController ? palette.accent : palette.textSecondary)
                Text(controllerService.connectedControllers.first?.name ?? "Touch Mode (No Controller)")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    hintGlyph(key: "LB / RB", action: "Switch Tabs")
                    if selectedTab == .home || selectedTab == .library {
                        hintGlyph(key: "D-Pad", action: "Focus")
                        hintGlyph(key: controllerService.activeProfile.swapABButtons ? "B" : "A", action: "Details")
                        hintGlyph(key: "Y", action: "Favorite")
                    }
                    if selectedTab == .library {
                        hintGlyph(key: "X", action: "Import")
                    }
                }
            }
            .frame(maxWidth: 480)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background(palette.surface.opacity(0.92))
        .overlay(
            Rectangle()
                .frame(height: 1)
                .foregroundColor(palette.borderSubtle),
            alignment: .top
        )
    }

    private func hintGlyph(key: String, action: String) -> some View {
        HStack(spacing: 5) {
            Text(key)
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundColor(palette.background)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 5).fill(palette.textPrimary))
            Text(action)
                .font(.caption2.weight(.medium))
                .foregroundColor(palette.textSecondary)
        }
    }
}
