import XCTest
@testable import iDeck

@MainActor
final class GameLibraryServiceTests: XCTestCase {
    private var tempDir: URL!
    private var storage: SandboxStorageManager!
    private var saves: SaveStateService!
    private var store: InMemoryGamePersistenceStore!
    private var library: GameLibraryService!

    override func setUp() async throws {
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("iDeckLibTests_\(UUID().uuidString)", isDirectory: true)
        storage = SandboxStorageManager(customRootURL: tempDir)
        saves = SaveStateService(storageManager: storage)
        store = InMemoryGamePersistenceStore()
        library = GameLibraryService(store: store, storageManager: storage, saveStateService: saves)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    func testSeedsBuiltInDemoOnFirstLaunch() {
        XCTAssertEqual(library.games.count, 1)
        XCTAssertEqual(library.games.first?.id, GameRecord.builtInDemoID)
        XCTAssertEqual(library.games.first?.title, "iDeck Demo")
    }

    func testFilteringSortingAndFavoriteToggle() throws {
        let dosGame = GameRecord(
            title: "Alpha DOS",
            platform: .dos,
            runtimeIdentifier: DOSRuntime.runtimeID,
            compatibilityStatus: .runtimeNotReady,
            isFavorite: false
        )
        let retroGame = GameRecord(
            title: "Zeta Retro",
            platform: .retroConsole,
            runtimeIdentifier: RetroRuntime.runtimeID,
            compatibilityStatus: .runtimeNotReady,
            isFavorite: true
        )

        try library.addOrUpdate(dosGame)
        try library.addOrUpdate(retroGame)

        let dosOnly = library.filteredGames(searchQuery: "", platform: .dos, favoritesOnly: false, sortOrder: .titleAscending)
        XCTAssertEqual(dosOnly.map(\.title), ["Alpha DOS"])

        let favs = library.filteredGames(searchQuery: "", platform: nil, favoritesOnly: true, sortOrder: .titleAscending)
        XCTAssertEqual(favs.map(\.title), ["iDeck Demo", "Zeta Retro"])

        library.toggleFavorite(for: dosGame.id)
        XCTAssertTrue(library.game(for: dosGame.id)?.isFavorite == true)

        let search = library.filteredGames(searchQuery: "zeta", platform: nil, favoritesOnly: false, sortOrder: .titleAscending)
        XCTAssertEqual(search.count, 1)
    }

    func testSessionPlayTimeTrackingAndDemoDeletionProtection() throws {
        library.recordSessionCompleted(for: GameRecord.builtInDemoID, durationSeconds: 185)
        let updated = library.game(for: GameRecord.builtInDemoID)
        XCTAssertEqual(updated?.launchCount, 1)
        XCTAssertNotNil(updated?.lastPlayedAt)
        XCTAssertEqual(updated?.playTimeSeconds ?? 0, 185, accuracy: 0.1)

        // Built-in demo should remain protected against accidental deletion.
        try library.removeGame(id: GameRecord.builtInDemoID)
        XCTAssertNotNil(library.game(for: GameRecord.builtInDemoID))
    }
}
