import Foundation
import Combine
#if canImport(GameController)
import GameController
#endif

/// Metadata snapshot of a physically or wirelessly connected game controller.
public struct ConnectedControllerInfo: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let productCategory: String
    public let playerIndexLabel: String
    public let isAttachedToDevice: Bool
    public let batteryLevel: Float?
    public let batteryStateLabel: String
    public let hasExtendedGamepad: Bool
    public let supportedButtons: [String]

    public init(
        id: String,
        name: String,
        productCategory: String,
        playerIndexLabel: String,
        isAttachedToDevice: Bool,
        batteryLevel: Float?,
        batteryStateLabel: String,
        hasExtendedGamepad: Bool,
        supportedButtons: [String]
    ) {
        self.id = id
        self.name = name
        self.productCategory = productCategory
        self.playerIndexLabel = playerIndexLabel
        self.isAttachedToDevice = isAttachedToDevice
        self.batteryLevel = batteryLevel
        self.batteryStateLabel = batteryStateLabel
        self.hasExtendedGamepad = hasExtendedGamepad
        self.supportedButtons = supportedButtons
    }
}

/// Real-time polled gamepad state consumed by both Controller Settings visualizers
/// and native SpriteKit/Metal games (e.g., `iDeck Demo`).
public struct LiveGamepadInputState: Equatable, Sendable {
    public var leftStickX: Float = 0
    public var leftStickY: Float = 0
    public var rightStickX: Float = 0
    public var rightStickY: Float = 0
    public var dpadX: Float = 0
    public var dpadY: Float = 0
    public var leftTrigger: Float = 0
    public var rightTrigger: Float = 0
    public var buttonA: Bool = false
    public var buttonB: Bool = false
    public var buttonX: Bool = false
    public var buttonY: Bool = false
    public var leftShoulder: Bool = false
    public var rightShoulder: Bool = false
    public var menuPressed: Bool = false

    public init() {}

    /// Combined horizontal movement input (-1...1) merging D-pad and left analog stick.
    public var moveX: Float {
        if abs(dpadX) > 0.1 { return dpadX }
        return leftStickX
    }

    /// Combined vertical movement input (-1...1) merging D-pad and left analog stick.
    public var moveY: Float {
        if abs(dpadY) > 0.1 { return dpadY }
        return leftStickY
    }
}

/// High-level navigation events published to Gaming Mode UI when a user navigates via controller.
public enum GamingNavigationEvent: Equatable, Sendable {
    case moveUp
    case moveDown
    case moveLeft
    case moveRight
    case confirm
    case back
    case secondaryAction
    case favoriteToggle
    case previousTab
    case nextTab
    case menu
}

/// Manages Apple's `GameController` framework discovery, connect/disconnect lifecycle,
/// real-time input reading, controller profiles, and Gaming Mode navigation events.
@MainActor
public final class ControllerService: ObservableObject {
    @Published public private(set) var connectedControllers: [ConnectedControllerInfo] = []
    @Published public private(set) var isDiscovering: Bool = false
    @Published public private(set) var liveInput: LiveGamepadInputState = LiveGamepadInputState()
    @Published public var profiles: [ControllerProfile]
    @Published public var activeProfileID: UUID

    /// Publisher emitting semantic navigation commands for Gaming Mode UI focus navigation.
    public let navigationEvents = PassthroughSubject<GamingNavigationEvent, Never>()

    /// When `true`, UI navigation events are suppressed so inputs go exclusively to the active game.
    public var isGameSessionCapturingInput: Bool = false

    public var activeProfile: ControllerProfile {
        profiles.first { $0.id == activeProfileID } ?? ControllerProfile.builtInProfiles[0]
    }

    public var hasConnectedController: Bool {
        !connectedControllers.isEmpty
    }

    private let profilesDefaultsKey = "com.ideck.controllerProfiles.v1"
    private let activeProfileDefaultsKey = "com.ideck.activeControllerProfileID.v1"
    private var observers: [NSObjectProtocol] = []
    private var lastDirectionalNavigationTime: Date = .distantPast
    private let directionalRepeatInterval: TimeInterval = 0.18

    public init() {
        let savedProfiles = Self.loadSavedProfiles(key: profilesDefaultsKey)
        self.profiles = savedProfiles.isEmpty ? ControllerProfile.builtInProfiles : savedProfiles
        if let savedIDString = UserDefaults.standard.string(forKey: activeProfileDefaultsKey),
           let savedID = UUID(uuidString: savedIDString),
           self.profiles.contains(where: { $0.id == savedID }) {
            self.activeProfileID = savedID
        } else {
            self.activeProfileID = self.profiles.first?.id ?? ControllerProfile.standardProfileID
        }

        registerControllerNotifications()
        refreshConnectedControllers()
    }

    deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    public func startWirelessDiscovery() {
        #if canImport(GameController)
        isDiscovering = true
        GCController.startWirelessControllerDiscovery { [weak self] in
            Task { @MainActor in
                self?.isDiscovering = false
                self?.refreshConnectedControllers()
            }
        }
        #endif
    }

    public func stopWirelessDiscovery() {
        #if canImport(GameController)
        GCController.stopWirelessControllerDiscovery()
        #endif
        isDiscovering = false
    }

    public func selectProfile(id: UUID) {
        guard profiles.contains(where: { $0.id == id }) else { return }
        activeProfileID = id
        UserDefaults.standard.set(id.uuidString, forKey: activeProfileDefaultsKey)
    }

    public func updateProfile(_ updated: ControllerProfile) {
        if let idx = profiles.firstIndex(where: { $0.id == updated.id }) {
            profiles[idx] = updated
        } else {
            profiles.append(updated)
        }
        persistProfiles()
    }

    public func createCustomProfile(named name: String) -> ControllerProfile {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let profile = ControllerProfile(
            name: trimmed.isEmpty ? "Custom Profile \(profiles.count + 1)" : trimmed,
            description: "User-created controller profile.",
            isBuiltIn: false,
            analogDeadzone: activeProfile.analogDeadzone,
            triggerThreshold: activeProfile.triggerThreshold,
            invertYAxis: activeProfile.invertYAxis,
            hapticsEnabled: activeProfile.hapticsEnabled,
            swapABButtons: activeProfile.swapABButtons,
            bindings: activeProfile.bindings
        )
        profiles.append(profile)
        persistProfiles()
        selectProfile(id: profile.id)
        return profile
    }

    public func deleteProfile(id: UUID) {
        guard let target = profiles.first(where: { $0.id == id }), !target.isBuiltIn else { return }
        profiles.removeAll { $0.id == id }
        if activeProfileID == id {
            selectProfile(id: ControllerProfile.standardProfileID)
        }
        persistProfiles()
    }

    public func refreshConnectedControllers() {
        #if canImport(GameController)
        let controllers = GCController.controllers()
        var infos: [ConnectedControllerInfo] = []

        for (index, controller) in controllers.enumerated() {
            if controller.playerIndex == .indexUnset,
               let assigned = GCControllerPlayerIndex(rawValue: index) {
                controller.playerIndex = assigned
            }
            bindInputHandlers(for: controller)
            infos.append(makeControllerInfo(from: controller, fallbackIndex: index))
        }

        connectedControllers = infos
        if infos.isEmpty {
            liveInput = LiveGamepadInputState()
        }
        #endif
    }

    private func registerControllerNotifications() {
        #if canImport(GameController)
        let center = NotificationCenter.default

        observers.append(
            center.addObserver(
                forName: .GCControllerDidConnect,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.refreshConnectedControllers()
                }
            }
        )

        observers.append(
            center.addObserver(
                forName: .GCControllerDidDisconnect,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.refreshConnectedControllers()
                }
            }
        )
        #endif
    }

    #if canImport(GameController)
    private func bindInputHandlers(for controller: GCController) {
        if let gamepad = controller.extendedGamepad {
            gamepad.valueChangedHandler = { [weak self] pad, element in
                Task { @MainActor in
                    self?.handleExtendedGamepadInput(pad: pad, changedElement: element)
                }
            }
        } else if let micro = controller.microGamepad {
            micro.valueChangedHandler = { [weak self] pad, element in
                Task { @MainActor in
                    self?.handleMicroGamepadInput(pad: pad, changedElement: element)
                }
            }
        }
    }

    private func handleExtendedGamepadInput(pad: GCExtendedGamepad, changedElement: GCControllerElement) {
        let profile = activeProfile
        let deadzone = profile.analogDeadzone
        let yMultiplier: Float = profile.invertYAxis ? -1.0 : 1.0

        var state = LiveGamepadInputState()
        state.leftStickX = applyDeadzone(pad.leftThumbstick.xAxis.value, deadzone: deadzone)
        state.leftStickY = applyDeadzone(pad.leftThumbstick.yAxis.value, deadzone: deadzone) * yMultiplier
        state.rightStickX = applyDeadzone(pad.rightThumbstick.xAxis.value, deadzone: deadzone)
        state.rightStickY = applyDeadzone(pad.rightThumbstick.yAxis.value, deadzone: deadzone) * yMultiplier
        state.dpadX = pad.dpad.xAxis.value
        state.dpadY = pad.dpad.yAxis.value
        state.leftTrigger = pad.leftTrigger.value >= profile.triggerThreshold ? pad.leftTrigger.value : 0
        state.rightTrigger = pad.rightTrigger.value >= profile.triggerThreshold ? pad.rightTrigger.value : 0
        state.buttonA = pad.buttonA.isPressed
        state.buttonB = pad.buttonB.isPressed
        state.buttonX = pad.buttonX.isPressed
        state.buttonY = pad.buttonY.isPressed
        state.leftShoulder = pad.leftShoulder.isPressed
        state.rightShoulder = pad.rightShoulder.isPressed
        state.menuPressed = pad.buttonMenu.isPressed

        let previous = liveInput
        liveInput = state

        // Emit Menu even during a game session so the game can pause via controller.
        if state.menuPressed && !previous.menuPressed {
            navigationEvents.send(.menu)
        }

        guard !isGameSessionCapturingInput else { return }

        // Button edge detection mapped through the active ControllerProfile (supports swapped A/B).
        let confirmButtonPressed = profile.swapABButtons
            ? (state.buttonB && !previous.buttonB)
            : (state.buttonA && !previous.buttonA)
        let backButtonPressed = profile.swapABButtons
            ? (state.buttonA && !previous.buttonA)
            : (state.buttonB && !previous.buttonB)

        if confirmButtonPressed {
            navigationEvents.send(.confirm)
        } else if backButtonPressed {
            navigationEvents.send(.back)
        } else if state.buttonX && !previous.buttonX {
            navigationEvents.send(.secondaryAction)
        } else if state.buttonY && !previous.buttonY {
            navigationEvents.send(.favoriteToggle)
        } else if state.leftShoulder && !previous.leftShoulder {
            navigationEvents.send(.previousTab)
        } else if state.rightShoulder && !previous.rightShoulder {
            navigationEvents.send(.nextTab)
        }

        // Directional navigation from D-pad or Left Stick with repeat throttling.
        if changedElement === pad.dpad || changedElement === pad.leftThumbstick {
            emitDirectionalNavigationIfReady(x: state.moveX, y: state.moveY)
        }
    }

    private func handleMicroGamepadInput(pad: GCMicroGamepad, changedElement: GCControllerElement) {
        var state = liveInput
        state.dpadX = pad.dpad.xAxis.value
        state.dpadY = pad.dpad.yAxis.value
        state.buttonA = pad.buttonA.isPressed
        state.buttonX = pad.buttonX.isPressed
        state.menuPressed = pad.buttonMenu.isPressed

        let previous = liveInput
        liveInput = state

        if state.menuPressed && !previous.menuPressed {
            navigationEvents.send(.menu)
        }
        guard !isGameSessionCapturingInput else { return }

        if state.buttonA && !previous.buttonA {
            navigationEvents.send(.confirm)
        } else if state.buttonX && !previous.buttonX {
            navigationEvents.send(.back)
        } else if changedElement === pad.dpad {
            emitDirectionalNavigationIfReady(x: state.dpadX, y: state.dpadY)
        }
    }

    private func makeControllerInfo(from controller: GCController, fallbackIndex: Int) -> ConnectedControllerInfo {
        var buttons: [String] = []
        if let pad = controller.extendedGamepad {
            buttons.append(contentsOf: ["D-Pad", "Left Stick", "Right Stick", "A / Cross", "B / Circle", "X / Square", "Y / Triangle", "L1 / LB", "R1 / RB", "L2 / LT", "R2 / RT", "Menu"])
            if pad.leftThumbstickButton != nil { buttons.append("L3") }
            if pad.rightThumbstickButton != nil { buttons.append("R3") }
            if pad.buttonOptions != nil { buttons.append("Options / View") }
            if pad.buttonHome != nil { buttons.append("Home") }
        } else if controller.microGamepad != nil {
            buttons.append(contentsOf: ["D-Pad", "A", "X", "Menu"])
        }

        let batteryLevel = controller.battery?.batteryLevel
        let batteryStateLabel: String
        switch controller.battery?.batteryState {
        case .charging: batteryStateLabel = "Charging"
        case .discharging: batteryStateLabel = "Battery"
        case .full: batteryStateLabel = "Full"
        default: batteryStateLabel = "Unknown"
        }

        let playerLabel: String
        if controller.playerIndex == .indexUnset {
            playerLabel = "Player \(fallbackIndex + 1)"
        } else {
            playerLabel = "Player \(controller.playerIndex.rawValue + 1)"
        }

        let stableID = "\(controller.vendorName ?? "Controller")-\(controller.productCategory)-\(fallbackIndex)"

        return ConnectedControllerInfo(
            id: stableID,
            name: controller.vendorName ?? "Game Controller",
            productCategory: controller.productCategory,
            playerIndexLabel: playerLabel,
            isAttachedToDevice: controller.isAttachedToDevice,
            batteryLevel: batteryLevel,
            batteryStateLabel: batteryStateLabel,
            hasExtendedGamepad: controller.extendedGamepad != nil,
            supportedButtons: buttons
        )
    }
    #endif

    private func emitDirectionalNavigationIfReady(x: Float, y: Float) {
        let now = Date()
        guard now.timeIntervalSince(lastDirectionalNavigationTime) >= directionalRepeatInterval else {
            return
        }

        let threshold: Float = 0.55
        if abs(x) >= abs(y) {
            if x > threshold {
                lastDirectionalNavigationTime = now
                navigationEvents.send(.moveRight)
            } else if x < -threshold {
                lastDirectionalNavigationTime = now
                navigationEvents.send(.moveLeft)
            }
        } else {
            if y > threshold {
                lastDirectionalNavigationTime = now
                navigationEvents.send(.moveUp)
            } else if y < -threshold {
                lastDirectionalNavigationTime = now
                navigationEvents.send(.moveDown)
            }
        }
    }

    private func applyDeadzone(_ value: Float, deadzone: Float) -> Float {
        let clampedDeadzone = max(0.05, min(0.6, deadzone))
        guard abs(value) >= clampedDeadzone else { return 0 }
        let sign: Float = value >= 0 ? 1 : -1
        let scaled = (abs(value) - clampedDeadzone) / (1.0 - clampedDeadzone)
        return sign * min(1.0, max(0.0, scaled))
    }

    private func persistProfiles() {
        if let data = try? JSONEncoder().encode(profiles) {
            UserDefaults.standard.set(data, forKey: profilesDefaultsKey)
        }
    }

    private static func loadSavedProfiles(key: String) -> [ControllerProfile] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([ControllerProfile].self, from: data) else {
            return []
        }
        return decoded
    }
}
