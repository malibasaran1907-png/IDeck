import XCTest
@testable import iDeck

@MainActor
final class SaveStateServiceTests: XCTestCase {
    private var tempDir: URL!
    private var storage: SandboxStorageManager!
    private var saveService: SaveStateService!

    override func setUp() async throws {
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("iDeckSaveTests_\(UUID().uuidString)", isDirectory: true)
        storage = SandboxStorageManager(customRootURL: tempDir)
        saveService = SaveStateService(storageManager: storage)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    func testSaveLoadAndDeleteDemoPayload() throws {
        let gameID = GameRecord.builtInDemoID
        let payload = DemoSavePayload(highScore: 1200, lastScore: 800, shardsCollectedTotal: 12, currentWave: 3)

        let metadata = try saveService.save(
            payload: payload,
            for: gameID,
            slotIndex: 0,
            label: "Quick Save",
            summaryText: "Best: 1200 pts",
            runtimeIdentifier: NativeRuntime.runtimeID
        )

        XCTAssertEqual(metadata.slotIndex, 0)
        XCTAssertGreaterThan(metadata.sizeBytes, 0)

        let slots = saveService.loadSlots(for: gameID)
        XCTAssertEqual(slots.count, 1)

        let reloaded = try saveService.loadPayload(DemoSavePayload.self, for: gameID, slotIndex: 0)
        XCTAssertEqual(reloaded.highScore, 1200)
        XCTAssertEqual(reloaded.currentWave, 3)

        try saveService.deleteSlot(for: gameID, slotIndex: 0)
        XCTAssertTrue(saveService.loadSlots(for: gameID).isEmpty)
    }
}
