import Foundation

/// Visual themes selectable in General Settings.
public enum AppThemeStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case steamObsidian = "Steam Obsidian"
    case midnightOLED = "Midnight OLED"
    case cyberSlate = "Cyber Slate"
    case carbonEmber = "Carbon Ember"

    public var id: String { rawValue }

    public var subtitle: String {
        switch self {
        case .steamObsidian:
            return "Deep blue-slate surfaces with electric cyan focus rings."
        case .midnightOLED:
            return "True-black canvas optimized for OLED contrast and power efficiency."
        case .cyberSlate:
            return "Cool graphite cards with violet-indigo accents."
        case .carbonEmber:
            return "Dark charcoal chassis with warm amber highlights."
        }
    }
}

/// UI scaling factor for Gaming Mode accessibility and screen sizes.
public enum InterfaceScaleOption: String, Codable, CaseIterable, Identifiable, Sendable {
    case compact = "Compact"
    case standard = "Standard"
    case large = "Large"
    case extraLarge = "Extra Large"

    public var id: String { rawValue }

    public var scaleFactor: Double {
        switch self {
        case .compact: return 0.90
        case .standard: return 1.00
        case .large: return 1.12
        case .extraLarge: return 1.24
        }
    }
}

/// Configurable graphics quality profile adapted to device hardware capability.
public enum GraphicsQualityPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case automatic = "Automatic"
    case performance = "Performance (Battery)"
    case balanced = "Balanced"
    case quality = "High Quality"

    public var id: String { rawValue }

    public var targetFrameRate: Int {
        switch self {
        case .automatic: return 60
        case .performance: return 30
        case .balanced: return 60
        case .quality: return 60
        }
    }

    public var enableMetalBackdrop: Bool {
        switch self {
        case .performance: return false
        case .automatic, .balanced, .quality: return true
        }
    }

    public var particleDensityMultiplier: Double {
        switch self {
        case .performance: return 0.4
        case .balanced, .automatic: return 0.75
        case .quality: return 1.0
        }
    }
}

/// Persisted user preferences for iDeck.
public struct AppSettings: Codable, Equatable, Sendable {
    public var theme: AppThemeStyle
    public var interfaceScale: InterfaceScaleOption
    public var graphicsPreset: GraphicsQualityPreset
    public var enableMetalBackdrop: Bool
    public var preferLandscapeHint: Bool
    public var showControllerHints: Bool
    public var masterVolume: Double
    public var uiSoundEffectsEnabled: Bool
    public var muteAudioInBackground: Bool
    public var showTouchControlsWhenControllerConnected: Bool
    public var activeControllerProfileID: UUID

    public init(
        theme: AppThemeStyle = .steamObsidian,
        interfaceScale: InterfaceScaleOption = .standard,
        graphicsPreset: GraphicsQualityPreset = .automatic,
        enableMetalBackdrop: Bool = true,
        preferLandscapeHint: Bool = true,
        showControllerHints: Bool = true,
        masterVolume: Double = 0.85,
        uiSoundEffectsEnabled: Bool = true,
        muteAudioInBackground: Bool = true,
        showTouchControlsWhenControllerConnected: Bool = false,
        activeControllerProfileID: UUID = ControllerProfile.standardProfileID
    ) {
        self.theme = theme
        self.interfaceScale = interfaceScale
        self.graphicsPreset = graphicsPreset
        self.enableMetalBackdrop = enableMetalBackdrop
        self.preferLandscapeHint = preferLandscapeHint
        self.showControllerHints = showControllerHints
        self.masterVolume = masterVolume
        self.uiSoundEffectsEnabled = uiSoundEffectsEnabled
        self.muteAudioInBackground = muteAudioInBackground
        self.showTouchControlsWhenControllerConnected = showTouchControlsWhenControllerConnected
        self.activeControllerProfileID = activeControllerProfileID
    }
}
