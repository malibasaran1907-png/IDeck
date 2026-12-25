import Foundation

/// Capabilities and honest Milestone 1 status reported by a `GameRuntime`.
public struct RuntimeCapabilityReport: Equatable, Hashable, Sendable {
    public let runtimeIdentifier: String
    public let runtimeName: String
    public let version: String
    public let executionMode: RuntimeExecutionMode
    public let supportedPlatforms: [GamePlatform]
    public let isImplemented: Bool
    public let supportsSaveStates: Bool
    public let supportsHardwareControllers: Bool
    public let supportsTouchControls: Bool
    public let availableFeatures: [String]
    public let unavailableFeatures: [String]
    public let architectureNotes: String

    public init(
        runtimeIdentifier: String,
        runtimeName: String,
        version: String,
        executionMode: RuntimeExecutionMode,
        supportedPlatforms: [GamePlatform],
        isImplemented: Bool,
        supportsSaveStates: Bool,
        supportsHardwareControllers: Bool,
        supportsTouchControls: Bool,
        availableFeatures: [String],
        unavailableFeatures: [String],
        architectureNotes: String
    ) {
        self.runtimeIdentifier = runtimeIdentifier
        self.runtimeName = runtimeName
        self.version = version
        self.executionMode = executionMode
        self.supportedPlatforms = supportedPlatforms
        self.isImplemented = isImplemented
        self.supportsSaveStates = supportsSaveStates
        self.supportsHardwareControllers = supportsHardwareControllers
        self.supportsTouchControls = supportsTouchControls
        self.availableFeatures = availableFeatures
        self.unavailableFeatures = unavailableFeatures
        self.architectureNotes = architectureNotes
    }
}

/// Runtime presentation mode describing what UI surface `GameSessionManager` should present.
public enum RuntimeLaunchTarget: Equatable, Sendable {
    case nativeDemoGame(gameID: UUID)
}

/// Active handle for a launched game session returned by `GameRuntime.launch`.
public struct GameSessionHandle: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let gameID: UUID
    public let runtimeIdentifier: String
    public let startedAt: Date
    public let launchTarget: RuntimeLaunchTarget

    public init(
        id: UUID = UUID(),
        gameID: UUID,
        runtimeIdentifier: String,
        startedAt: Date = Date(),
        launchTarget: RuntimeLaunchTarget
    ) {
        self.id = id
        self.gameID = gameID
        self.runtimeIdentifier = runtimeIdentifier
        self.startedAt = startedAt
        self.launchTarget = launchTarget
    }
}

/// Dependencies and resolved sandbox paths supplied to a runtime when launching a game.
public struct GameLaunchContext: Sendable {
    public let resolvedFileURL: URL?
    public let graphicsPreset: GraphicsQualityPreset
    public let masterVolume: Double

    public init(
        resolvedFileURL: URL?,
        graphicsPreset: GraphicsQualityPreset,
        masterVolume: Double
    ) {
        self.resolvedFileURL = resolvedFileURL
        self.graphicsPreset = graphicsPreset
        self.masterVolume = masterVolume
    }
}

/// Errors thrown by runtime lifecycle operations.
public enum RuntimeError: LocalizedError, Equatable, Sendable {
    case notInitialized(runtimeName: String)
    case runtimeNotYetImplemented(runtimeName: String, reason: String)
    case unsupportedGame(title: String, runtimeName: String)
    case missingGameFile(title: String)
    case runtimeNotRegistered(identifier: String)
    case policyViolation(String)

    public var errorDescription: String? {
        switch self {
        case let .notInitialized(runtimeName):
            return "\(runtimeName) must be initialized before launching a game."
        case let .runtimeNotYetImplemented(runtimeName, reason):
            return "\(runtimeName) is a Milestone 1 placeholder runtime and cannot execute games yet. \(reason)"
        case let .unsupportedGame(title, runtimeName):
            return "'\(title)' is not supported by \(runtimeName)."
        case let .missingGameFile(title):
            return "The sandboxed file for '\(title)' could not be located."
        case let .runtimeNotRegistered(identifier):
            return "No compliant runtime registered for identifier '\(identifier)'."
        case let .policyViolation(detail):
            return "Launch aborted by NoJITPolicy: \(detail)"
        }
    }
}

/// Core abstraction implemented by all native and future interpreter-based runtimes in iDeck.
///
/// Every conforming runtime MUST declare an honest `auditDescriptor` and pass
/// `NoJITPolicy` validation before it can be registered or launched.
public protocol GameRuntime: AnyObject, Sendable {
    var identifier: String { get }
    var name: String { get }
    var version: String { get }
    var supportedPlatforms: [GamePlatform] { get }
    var executionMode: RuntimeExecutionMode { get }
    var isPlaceholder: Bool { get }
    var supportsSaveStates: Bool { get }
    var auditDescriptor: RuntimeAuditDescriptor { get }

    func capabilityReport() -> RuntimeCapabilityReport
    func detectCompatibility(for game: GameRecord) -> CompatibilityReport
    func initializeRuntime() async throws
    func launch(game: GameRecord, context: GameLaunchContext) async throws -> GameSessionHandle
    func stop(session: GameSessionHandle) async
}
