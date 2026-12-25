import Foundation

/// Ahead-of-Time (AOT) compiled native iOS runtime powering bundled Swift/SpriteKit/Metal games,
/// starting with `iDeck Demo` in Milestone 1.
public final class NativeRuntime: GameRuntime, @unchecked Sendable {
    public static let runtimeID = "com.ideck.runtime.native"

    public let identifier: String = NativeRuntime.runtimeID
    public let name: String = "iDeck Native Runtime"
    public let version: String = "1.0.0-m1"
    public let supportedPlatforms: [GamePlatform] = [.nativeIOS]
    public let executionMode: RuntimeExecutionMode = .aheadOfTimeNative
    public let isPlaceholder: Bool = false
    public let supportsSaveStates: Bool = true

    private let lock = NSLock()
    private var isInitialized = false
    private var activeSessionIDs: Set<UUID> = []

    public init() {}

    public var auditDescriptor: RuntimeAuditDescriptor {
        RuntimeAuditDescriptor(
            identifier: identifier,
            name: name,
            executionMode: .aheadOfTimeNative,
            requiresJIT: false,
            usesDynamicExecutableMemory: false,
            usesPrivateAPIs: false,
            requiresJailbreak: false,
            downloadsExecutableCode: false,
            allowsSilentJITFallback: false
        )
    }

    public func capabilityReport() -> RuntimeCapabilityReport {
        RuntimeCapabilityReport(
            runtimeIdentifier: identifier,
            runtimeName: name,
            version: version,
            executionMode: executionMode,
            supportedPlatforms: supportedPlatforms,
            isImplemented: true,
            supportsSaveStates: true,
            supportsHardwareControllers: true,
            supportsTouchControls: true,
            availableFeatures: [
                "Ahead-of-Time (AOT) ARM64 native Swift execution",
                "SpriteKit 2D hardware-accelerated rendering",
                "Metal ambient UI shaders",
                "GameController framework (Xbox, PlayStation, MFi)",
                "Responsive touch controls fallback",
                "Sandboxed JSON save state & high-score persistence"
            ],
            unavailableFeatures: [
                "Loading external unsigned Swift/Mach-O plugins (permanently prohibited by NoJITPolicy)",
                "Dynamic JIT code generation (permanently prohibited)"
            ],
            architectureNotes: "Executes bundled, App Store / IPA signed native Swift game modules with zero JIT or dynamic code loading."
        )
    }

    public func detectCompatibility(for game: GameRecord) -> CompatibilityReport {
        guard game.platform == .nativeIOS else {
            return CompatibilityReport(
                status: .incompatible,
                runtimeIdentifier: identifier,
                runtimeName: name,
                summary: "This game targets \(game.platform.displayName), not Native iOS.",
                details: ["Assign a platform-matched interpreter runtime instead."],
                canLaunch: false
            )
        }

        if game.isBuiltInDemo && game.id == GameRecord.builtInDemoID {
            return CompatibilityReport(
                status: .playable,
                runtimeIdentifier: identifier,
                runtimeName: name,
                summary: "Fully verified AOT native game bundled with iDeck Milestone 1.",
                details: [
                    "Execution: Ahead-of-Time Native ARM64 (No JIT)",
                    "Input: Hardware Controllers + On-Screen Touch Controls",
                    "Saves: Local sandboxed save slot supported"
                ],
                canLaunch: true
            )
        }

        return CompatibilityReport(
            status: .incompatible,
            runtimeIdentifier: identifier,
            runtimeName: name,
            summary: "External native binaries cannot be executed.",
            details: [
                "iOS code signing and iDeck's NoJITPolicy prohibit executing imported native code.",
                "Only native modules compiled ahead-of-time inside the signed app bundle can run."
            ],
            canLaunch: false
        )
    }

    public func initializeRuntime() async throws {
        lock.lock()
        isInitialized = true
        lock.unlock()
    }

    public func launch(game: GameRecord, context: GameLaunchContext) async throws -> GameSessionHandle {
        lock.lock()
        let initialized = isInitialized
        lock.unlock()

        guard initialized else {
            throw RuntimeError.notInitialized(runtimeName: name)
        }

        guard game.isBuiltInDemo, game.id == GameRecord.builtInDemoID else {
            throw RuntimeError.unsupportedGame(title: game.title, runtimeName: name)
        }

        let handle = GameSessionHandle(
            gameID: game.id,
            runtimeIdentifier: identifier,
            launchTarget: .nativeDemoGame(gameID: game.id)
        )

        lock.lock()
        activeSessionIDs.insert(handle.id)
        lock.unlock()

        return handle
    }

    public func stop(session: GameSessionHandle) async {
        lock.lock()
        activeSessionIDs.remove(session.id)
        lock.unlock()
    }
}
