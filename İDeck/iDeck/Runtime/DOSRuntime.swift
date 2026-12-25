import Foundation

/// Milestone 1 placeholder architecture for a future pure-interpreter DOS runtime.
///
/// IMPORTANT: This runtime intentionally DOES NOT execute DOS games yet.
/// It defines capabilities, No-JIT interpreter compliance metadata, and honest
/// compatibility reporting so the library, importer, and settings screens can
/// validate the architecture before emulator integration in a future milestone.
public final class DOSRuntime: GameRuntime, @unchecked Sendable {
    public static let runtimeID = "com.ideck.runtime.dos"

    public let identifier: String = DOSRuntime.runtimeID
    public let name: String = "DOS Interpreter Runtime"
    public let version: String = "0.1.0-placeholder"
    public let supportedPlatforms: [GamePlatform] = [.dos]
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
                "Platform file recognition (.dosz, .img, .ima, .iso)",
                "No-JIT interpreter-only policy registration",
                "Library metadata and compatibility inspection"
            ],
            unavailableFeatures: [
                "Pure-interpreter x86 CPU emulation (planned for future milestone — not yet implemented)",
                "VGA / Sound Blaster audio-video pipeline (not yet implemented)",
                "DOS save states and virtual keyboard overlay (not yet implemented)",
                "Dynamic x86 recompiler / JIT (permanently prohibited by NoJITPolicy)"
            ],
            architectureNotes: "Placeholder runtime for Milestone 1. Future integration will exclusively use a pure C/C++ interpreter core compiled AOT without dynamic recompilation."
        )
    }

    public func detectCompatibility(for game: GameRecord) -> CompatibilityReport {
        guard game.platform == .dos else {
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
            summary: "Placeholder runtime — DOS interpreter core is not integrated in Milestone 1.",
            details: [
                "File is indexed safely inside the app sandbox.",
                "Planned execution mode: Interpreter-Only (No JIT).",
                "iDeck will never substitute a JIT dynarec when the interpreter is unavailable."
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
            reason: "DOS pure-interpreter integration is scheduled after Milestone 1."
        )
    }

    public func stop(session: GameSessionHandle) async {}
}
