import Foundation

/// Active runtime session presentation state observed by the root Gaming Mode UI.
public struct ActiveGameSession: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let game: GameRecord
    public let handle: GameSessionHandle
    public let startedAt: Date

    public init(game: GameRecord, handle: GameSessionHandle) {
        self.id = handle.id
        self.game = game
        self.handle = handle
        self.startedAt = handle.startedAt
    }
}

/// Orchestrates game launching, policy verification, active session lifecycle,
/// play-time accounting, and post-session resource cleanup.
@MainActor
public final class GameSessionManager: ObservableObject {
    @Published public private(set) var activeSession: ActiveGameSession?
    @Published public private(set) var lastLaunchError: String?
    @Published public private(set) var isLaunching: Bool = false

    private let runtimeRegistry: RuntimeRegistry
    private let compatibilityService: CompatibilityService
    private let libraryService: GameLibraryService
    private let storageManager: SandboxStorageManager
    private let performanceService: PerformanceService
    private let policy: NoJITPolicy

    public init(
        runtimeRegistry: RuntimeRegistry,
        compatibilityService: CompatibilityService,
        libraryService: GameLibraryService,
        storageManager: SandboxStorageManager,
        performanceService: PerformanceService,
        policy: NoJITPolicy = .shared
    ) {
        self.runtimeRegistry = runtimeRegistry
        self.compatibilityService = compatibilityService
        self.libraryService = libraryService
        self.storageManager = storageManager
        self.performanceService = performanceService
        self.policy = policy
    }

    public func clearLaunchError() {
        lastLaunchError = nil
    }

    /// Validates policy & compatibility, initializes the assigned runtime, and launches a game session.
    @discardableResult
    public func launch(game: GameRecord, masterVolume: Double) async -> Bool {
        if activeSession != nil {
            await stopActiveSession()
        }

        isLaunching = true
        lastLaunchError = nil
        defer { isLaunching = false }

        let report = compatibilityService.evaluate(game: game)
        guard report.canLaunch, let runtimeID = report.runtimeIdentifier,
              let runtime = runtimeRegistry.runtime(forIdentifier: runtimeID) else {
            lastLaunchError = report.summary
            return false
        }

        do {
            // Re-verify No-JIT compliance immediately before launch.
            try policy.enforceCompliance(for: runtime.auditDescriptor)
            try await runtime.initializeRuntime()

            let resolvedURL: URL?
            if let relPath = game.relativeFilePath {
                resolvedURL = storageManager.resolvedGameFileURL(relativePath: relPath)
            } else {
                resolvedURL = nil
            }

            let context = GameLaunchContext(
                resolvedFileURL: resolvedURL,
                graphicsPreset: performanceService.effectiveGraphicsPreset,
                masterVolume: masterVolume
            )

            let handle = try await runtime.launch(game: game, context: context)
            activeSession = ActiveGameSession(game: game, handle: handle)
            return true
        } catch {
            lastLaunchError = error.localizedDescription
            return false
        }
    }

    /// Stops the active session, records elapsed play time, and frees memory/runtime resources.
    public func stopActiveSession() async {
        guard let session = activeSession else { return }
        let elapsed = Date().timeIntervalSince(session.startedAt)

        if let runtime = runtimeRegistry.runtime(forIdentifier: session.handle.runtimeIdentifier) {
            await runtime.stop(session: session.handle)
        }

        libraryService.recordSessionCompleted(for: session.game.id, durationSeconds: elapsed)
        activeSession = nil
        performanceService.releasePostSessionResources()
    }
}
