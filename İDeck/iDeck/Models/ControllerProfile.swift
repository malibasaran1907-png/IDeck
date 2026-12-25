import Foundation

/// Semantic actions understood by Gaming Mode UI and native games.
public enum GamingAction: String, Codable, CaseIterable, Identifiable, CodingKeyRepresentable, Sendable {
    case confirm = "Confirm / Jump"
    case cancel = "Back / Dash"
    case secondaryAction = "Details / Action X"
    case favoriteToggle = "Favorite / Action Y"
    case menu = "Pause / Menu"
    case previousTab = "Previous Section"
    case nextTab = "Next Section"

    public var id: String { rawValue }
}

/// Physical controller inputs that can be bound inside a `ControllerProfile`.
public enum ControllerButtonBinding: String, Codable, CaseIterable, Identifiable, Sendable {
    case buttonA = "A / Cross"
    case buttonB = "B / Circle"
    case buttonX = "X / Square"
    case buttonY = "Y / Triangle"
    case leftShoulder = "L1 / LB"
    case rightShoulder = "R1 / RB"
    case leftTrigger = "L2 / LT"
    case rightTrigger = "R2 / RT"
    case menu = "Menu / Options"

    public var id: String { rawValue }
}

/// User-configurable controller mapping profile persisted locally.
public struct ControllerProfile: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var description: String
    public var isBuiltIn: Bool
    public var analogDeadzone: Float
    public var triggerThreshold: Float
    public var invertYAxis: Bool
    public var hapticsEnabled: Bool
    public var swapABButtons: Bool
    public var bindings: [GamingAction: ControllerButtonBinding]

    public init(
        id: UUID = UUID(),
        name: String,
        description: String,
        isBuiltIn: Bool = false,
        analogDeadzone: Float = 0.22,
        triggerThreshold: Float = 0.25,
        invertYAxis: Bool = false,
        hapticsEnabled: Bool = true,
        swapABButtons: Bool = false,
        bindings: [GamingAction: ControllerButtonBinding] = Self.defaultBindings
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.isBuiltIn = isBuiltIn
        self.analogDeadzone = analogDeadzone
        self.triggerThreshold = triggerThreshold
        self.invertYAxis = invertYAxis
        self.hapticsEnabled = hapticsEnabled
        self.swapABButtons = swapABButtons
        self.bindings = bindings
    }

    public static let defaultBindings: [GamingAction: ControllerButtonBinding] = [
        .confirm: .buttonA,
        .cancel: .buttonB,
        .secondaryAction: .buttonX,
        .favoriteToggle: .buttonY,
        .menu: .menu,
        .previousTab: .leftShoulder,
        .nextTab: .rightShoulder
    ]

    public static let standardProfileID = UUID(uuidString: "C0FFEE00-0001-4000-8000-000000000001")!
    public static let nintendoStyleProfileID = UUID(uuidString: "C0FFEE00-0002-4000-8000-000000000002")!
    public static let precisionRetroProfileID = UUID(uuidString: "C0FFEE00-0003-4000-8000-000000000003")!

    public static let builtInProfiles: [ControllerProfile] = [
        ControllerProfile(
            id: standardProfileID,
            name: "iDeck Standard",
            description: "Steam Deck / Xbox / PlayStation layout with A/Cross to confirm and LB/RB tab navigation.",
            isBuiltIn: true,
            analogDeadzone: 0.22,
            triggerThreshold: 0.25,
            invertYAxis: false,
            hapticsEnabled: true,
            swapABButtons: false,
            bindings: defaultBindings
        ),
        ControllerProfile(
            id: nintendoStyleProfileID,
            name: "East-Confirm (Swapped A/B)",
            description: "Swaps Confirm and Back buttons for controllers or muscle memory favoring east-button confirm.",
            isBuiltIn: true,
            analogDeadzone: 0.22,
            triggerThreshold: 0.25,
            invertYAxis: false,
            hapticsEnabled: true,
            swapABButtons: true,
            bindings: [
                .confirm: .buttonB,
                .cancel: .buttonA,
                .secondaryAction: .buttonY,
                .favoriteToggle: .buttonX,
                .menu: .menu,
                .previousTab: .leftShoulder,
                .nextTab: .rightShoulder
            ]
        ),
        ControllerProfile(
            id: precisionRetroProfileID,
            name: "Precision Retro",
            description: "Wider analog deadzone to prevent drift during D-Pad focused 2D games.",
            isBuiltIn: true,
            analogDeadzone: 0.35,
            triggerThreshold: 0.35,
            invertYAxis: false,
            hapticsEnabled: false,
            swapABButtons: false,
            bindings: defaultBindings
        )
    ]
}
