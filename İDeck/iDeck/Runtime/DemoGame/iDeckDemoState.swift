import Foundation

/// Mutable touch-control flags polled by `iDeckDemoScene` every frame.
public final class DemoTouchInputBuffer {
    public var moveLeft: Bool = false
    public var moveRight: Bool = false
    public var jumpQueued: Bool = false
    public var jumpHeld: Bool = false
    public var dashQueued: Bool = false

    public init() {}

    public func reset() {
        moveLeft = false
        moveRight = false
        jumpQueued = false
        jumpHeld = false
        dashQueued = false
    }
}

/// Observable HUD & persistence bridge for `iDeck Demo`.
@MainActor
public final class iDeckDemoState: ObservableObject {
    @Published public var score: Int = 0
    @Published public var highScore: Int = 0
    @Published public var shardsCollected: Int = 0
    @Published public var wave: Int = 1
    @Published public var isPaused: Bool = false
    @Published public var statusBanner: String?

    public let touchBuffer = DemoTouchInputBuffer()
    private let gameID: UUID
    private let saveStateService: SaveStateService

    public init(gameID: UUID, saveStateService: SaveStateService) {
        self.gameID = gameID
        self.saveStateService = saveStateService
        loadSavedProgress()
    }

    public func loadSavedProgress() {
        if let saved = try? saveStateService.loadPayload(DemoSavePayload.self, for: gameID, slotIndex: 0) {
            self.highScore = saved.highScore
            self.wave = max(1, saved.currentWave)
        }
    }

    public func addScore(_ points: Int) {
        score += points
        shardsCollected += 1
        if score > highScore {
            highScore = score
        }
    }

    public func advanceWave() {
        wave += 1
        statusBanner = "Wave \(wave) — Shards Respawned!"
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if self.statusBanner?.contains("Wave \(self.wave)") == true {
                self.statusBanner = nil
            }
        }
    }

    public func saveProgress() {
        let payload = DemoSavePayload(
            highScore: max(highScore, score),
            lastScore: score,
            shardsCollectedTotal: shardsCollected,
            currentWave: wave,
            savedAt: Date()
        )
        let summary = "Best: \(payload.highScore) pts • Wave \(payload.currentWave) • Last Run: \(payload.lastScore) pts"
        do {
            try saveStateService.save(
                payload: payload,
                for: gameID,
                slotIndex: 0,
                label: "Auto / Manual Progress",
                summaryText: summary,
                runtimeIdentifier: NativeRuntime.runtimeID
            )
            statusBanner = "Progress Saved Locally"
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_600_000_000)
                if self.statusBanner == "Progress Saved Locally" {
                    self.statusBanner = nil
                }
            }
        } catch {
            statusBanner = "Save Failed: \(error.localizedDescription)"
        }
    }

    public func resetRun() {
        score = 0
        shardsCollected = 0
        wave = 1
        isPaused = false
        touchBuffer.reset()
        statusBanner = nil
    }
}
