import Foundation

/// Milestone 1 placeholder architecture for a future pure-interpreter retro console runtime.
///
/// IMPORTANT: This runtime intentionally DOES NOT emulate console ROMs yet.
public final class RetroRuntime: GameRuntime, @unchecked Sendable {
    public static let runtimeID = "com.ideck.runtime.retro"

    public let identifier: String = RetroRuntime.runtimeID
    public let name: String = "Retro Interpreter Runtime"
    public let version: String = "0.1.0-placeholder"
    public let supportedPlatforms: [GamePlatform] = [.retroConsole]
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
                "User-owned retro file cataloging (.gb, .gbc, .gba, .nes, .sfc, .md, etc.)",
                "Sandboxed storage & SHA-256 verification",
                "Strict No-JIT interpreter-only policy compliance"
            ],
            unavailableFeatures: [
                "CPU / PPU / APU interpreter emulation cores (not yet integrated in Milestone 1)",
                "Metal framebuffer scaling shaders for emulated video (not yet implemented)",
                "Interpreter save states & rewind buffer (not yet implemented)",
                "JIT dynamic recompilers (permanently prohibited by NoJITPolicy)"
            ],
            architectureNotes: "Placeholder runtime for Milestone 1. Future integration will strictly use AOT-compiled pure interpreter cores with Metal frame presentation."
        )
    }

    public func detectCompatibility(for game: GameRecord) -> CompatibilityReport {
        guard game.platform == .retroConsole else {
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
            summary: "Placeholder runtime — retro interpreter core is not integrated in Milestone 1.",
            details: [
                "File has been validated as non-executable data and stored locally.",
                "Planned execution mode: Interpreter-Only (No JIT).",
                "Launching will become available once an audited interpreter core is added."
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
            reason: "Retro pure-interpreter cores are not integrated in Milestone 1."
        )
    }

    public func stop(session: GameSessionHandle) async {}
}
