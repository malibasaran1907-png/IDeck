import XCTest
@testable import iDeck

@MainActor
final class GameImportServiceTests: XCTestCase {
    private var tempDir: URL!
    private var sourceDir: URL!
    private var storage: SandboxStorageManager!
    private var registry: RuntimeRegistry!
    private var library: GameLibraryService!
    private var importer: GameImportService!

    override func setUp() async throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("iDeckImportTests_\(UUID().uuidString)", isDirectory: true)
        tempDir = base.appendingPathComponent("Sandbox", isDirectory: true)
        sourceDir = base.appendingPathComponent("Incoming", isDirectory: true)
        try FileManager.default.createDirectory(at: sourceDir, withIntermediateDirectories: true)

        storage = SandboxStorageManager(customRootURL: tempDir)
        registry = RuntimeRegistry()
        registry.registerDefaultRuntimes()
        let saves = SaveStateService(storageManager: storage)
        library = GameLibraryService(
            store: InMemoryGamePersistenceStore(),
            storageManager: storage,
            saveStateService: saves
        )
        importer = GameImportService(
            storageManager: storage,
            libraryService: library,
            runtimeRegistry: registry
        )
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: tempDir.deletingLastPathComponent())
    }

    func testImportsValidRetroFileAndDetectsDuplicates() async throws {
        let sampleURL = sourceDir.appendingPathComponent("pixel_quest.gb")
        try Data("SAFE_HOMEBREW_DATA_PAYLOAD".utf8).write(to: sampleURL)

        let imported = try await importer.importGame(from: sampleURL)
        XCTAssertEqual(imported.title, "pixel quest")
        XCTAssertEqual(imported.platform, .retroConsole)
        XCTAssertEqual(imported.compatibilityStatus, .runtimeNotReady)
        XCTAssertNotNil(imported.fileSHA256)
        XCTAssertNotNil(imported.relativeFilePath)

        // Second import of identical file should fail as duplicate.
        do {
            _ = try await importer.importGame(from: sampleURL)
            XCTFail("Expected duplicateGame error")
        } catch let error as GameImportError {
            guard case .duplicateGame = error else {
                XCTFail("Expected duplicateGame, got \(error)")
                return
            }
        }
    }

    func testRejectsEmptyAndExecutableFiles() async throws {
        let emptyURL = sourceDir.appendingPathComponent("empty.gb")
        try Data().write(to: emptyURL)

        do {
            _ = try await importer.importGame(from: emptyURL)
            XCTFail("Expected emptyFile error")
        } catch let error as GameImportError {
            XCTAssertEqual(error, .emptyFile("empty.gb"))
        }

        let fakeMachO = sourceDir.appendingPathComponent("malicious.gb")
        try Data([0xCF, 0xFA, 0xED, 0xFE, 0x00, 0x00, 0x00, 0x00]).write(to: fakeMachO)

        do {
            _ = try await importer.importGame(from: fakeMachO)
            XCTFail("Expected prohibitedExecutable error")
        } catch let error as GameImportError {
            guard case .prohibitedExecutable = error else {
                XCTFail("Expected prohibitedExecutable, got \(error)")
                return
            }
        }
    }
}
