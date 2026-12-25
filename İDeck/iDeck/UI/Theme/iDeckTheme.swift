import SwiftUI
import simd

/// Theme color palette for SteamOS-inspired Gaming Mode.
public struct iDeckThemePalette {
    public let background: Color
    public let surface: Color
    public let elevatedSurface: Color
    public let accent: Color
    public let secondaryAccent: Color
    public let textPrimary: Color
    public let textSecondary: Color
    public let borderSubtle: Color
    public let metalBase: SIMD3<Float>
    public let metalPrimary: SIMD3<Float>
    public let metalAccent: SIMD3<Float>

    public static func palette(for style: AppThemeStyle) -> iDeckThemePalette {
        switch style {
        case .steamObsidian:
            return iDeckThemePalette(
                background: Color(hex: "#0B111B"),
                surface: Color(hex: "#131C2B"),
                elevatedSurface: Color(hex: "#1B283D"),
                accent: Color(hex: "#1A9FFF"),
                secondaryAccent: Color(hex: "#38BDF8"),
                textPrimary: Color(hex: "#F1F5F9"),
                textSecondary: Color(hex: "#94A3B8"),
                borderSubtle: Color.white.opacity(0.11),
                metalBase: SIMD3<Float>(0.043, 0.067, 0.106),
                metalPrimary: SIMD3<Float>(0.102, 0.624, 1.000),
                metalAccent: SIMD3<Float>(0.220, 0.350, 0.850)
            )
        case .midnightOLED:
            return iDeckThemePalette(
                background: Color(hex: "#000000"),
                surface: Color(hex: "#0C1017"),
                elevatedSurface: Color(hex: "#151B26"),
                accent: Color(hex: "#00E5FF"),
                secondaryAccent: Color(hex: "#22C55E"),
                textPrimary: Color.white,
                textSecondary: Color(hex: "#9CA3AF"),
                borderSubtle: Color.white.opacity(0.12),
                metalBase: SIMD3<Float>(0.0, 0.0, 0.0),
                metalPrimary: SIMD3<Float>(0.0, 0.78, 0.90),
                metalAccent: SIMD3<Float>(0.08, 0.55, 0.35)
            )
        case .cyberSlate:
            return iDeckThemePalette(
                background: Color(hex: "#0F101A"),
                surface: Color(hex: "#191B2C"),
                elevatedSurface: Color(hex: "#23263E"),
                accent: Color(hex: "#8B5CF6"),
                secondaryAccent: Color(hex: "#EC4899"),
                textPrimary: Color(hex: "#F8FAFC"),
                textSecondary: Color(hex: "#A5B4FC"),
                borderSubtle: Color.white.opacity(0.12),
                metalBase: SIMD3<Float>(0.059, 0.063, 0.102),
                metalPrimary: SIMD3<Float>(0.545, 0.361, 0.965),
                metalAccent: SIMD3<Float>(0.925, 0.282, 0.600)
            )
        case .carbonEmber:
            return iDeckThemePalette(
                background: Color(hex: "#111010"),
                surface: Color(hex: "#1C1917"),
                elevatedSurface: Color(hex: "#292524"),
                accent: Color(hex: "#F59E0B"),
                secondaryAccent: Color(hex: "#FB7185"),
                textPrimary: Color(hex: "#FAFAF9"),
                textSecondary: Color(hex: "#A8A29E"),
                borderSubtle: Color.white.opacity(0.11),
                metalBase: SIMD3<Float>(0.067, 0.063, 0.063),
                metalPrimary: SIMD3<Float>(0.961, 0.620, 0.043),
                metalAccent: SIMD3<Float>(0.850, 0.310, 0.250)
            )
        }
    }
}

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)

        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (26, 159, 255)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}
