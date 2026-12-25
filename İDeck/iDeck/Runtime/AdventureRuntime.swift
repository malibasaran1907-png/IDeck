import Foundation

/// Milestone 1 placeholder architecture for a future point-and-click / interactive fiction interpreter runtime.
///
/// IMPORTANT: This runtime intentionally DOES NOT run adventure game data files yet.
public final class AdventureRuntime: GameRuntime, @unchecked Sendable {
    public static let runtimeID = "com.ideck.runtime.adventure"

    public let identifier: String = AdventureRuntime.runtimeID
    public let name: String = "Adventure Interpreter Runtime"
    public let version: String = "0.1.0-placeholder"
    public let supportedPlatforms: [GamePlatform] = [.adventure]
    public let executionMode: RuntimeExecutionMode = .interpreterOnly
    public let isPlaceholder: Bool = true
    public let supportsSaveStates: Bool = false

    private let lock = NSLock()
    private var isInitialized = false

    public init() {}

    public var auditDescriptor: RuntimeAuditDescriptor {
        RuntimeAuditDescriptor(
            identifier: identifier,
            name: name,
            executionMode: .interpreterOnly,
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
            isImplemented: false,
            supportsSaveStates: false,
            supportsHardwareControllers: false,
            supportsTouchControls: false,
            availableFeatures: [
                "Adventure & interactive fiction data cataloging (.scumm, .z5, .z8, .ulx, .gblorb, .zblorb)",
                "No-JIT interpreter-only verification",
                "Local sandbox management"
            ],
            unavailableFeatures: [
                "Bytecode / script VM interpreter execution (not yet integrated in Milestone 1)",
                "Virtual cursor & point-and-click controller mapping (not yet implemented)",
                "Adventure save-game synchronization (not yet implemented)",
                "JIT bytecode compilation (permanently prohibited by NoJITPolicy)"
            ],
            architectureNotes: "Placeholder runtime for Milestone 1. Designed for future pure-interpreter classic adventure and interactive fiction virtual machines."
        )
    }

    public func detectCompatibility(for game: GameRecord) -> CompatibilityReport {
        guard game.platform == .adventure else {
            return CompatibilityReport(
                status: .incompatible,
                runtimeIdentifier: identifier,
                runtimeName: name,
                summary: "Game platform (\(game.platform.displayName)) is not supported by \(name).",
                details: [],
                canLaunch: false
            )
        }

        return CompatibilityReport(
            status: .runtimeNotReady,
            runtimeIdentifier: identifier,
            runtimeName: name,
            summary: "Placeholder runtime — adventure VM interpreter is not integrated in Milestone 1.",
            details: [
                "Game data is safely cataloged in your local library.",
                "Planned execution mode: Interpreter-Only (No JIT)."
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
        throw RuntimeError.runtimeNotYetImplemented(
            runtimeName: name,
            reason: "Adventure VM interpreter integration is scheduled for a future milestone."
        )
    }

    public func stop(session: GameSessionHandle) async {}
}
