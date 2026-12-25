import XCTest
@testable import iDeck

@MainActor
final class CompatibilityServiceTests: XCTestCase {
    private var tempDir: URL!
    private var storage: SandboxStorageManager!
    private var registry: RuntimeRegistry!
    private var service: CompatibilityService!

    override func setUp() async throws {
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("iDeckCompatTests_\(UUID().uuidString)", isDirectory: true)
        storage = SandboxStorageManager(customRootURL: tempDir)
        registry = RuntimeRegistry()
        registry.registerDefaultRuntimes()
        service = CompatibilityService(runtimeRegistry: registry, storageManager: storage)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    func testBuiltInDemoEvaluatesAsPlayable() {
        let demo = GameRecord.makeBuiltInDemoRecord()
        let report = service.evaluate(game: demo)

        XCTAssertEqual(report.status, .playable)
        XCTAssertTrue(report.canLaunch)
        XCTAssertEqual(report.runtimeIdentifier, NativeRuntime.runtimeID)
    }

    func testImportedRetroGameWithValidFileReportsRuntimeNotReady() throws {
        let gameID = UUID()
        let dir = storage.gamesDirectory.appendingPathComponent(gameID.uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let fileURL = dir.appendingPathComponent("homebrew.gb")
        try Data([0x11, 0x22, 0x33, 0x44]).write(to: fileURL)

        let record = GameRecord(
            id: gameID,
            title: "Homebrew Sample",
            platform: .retroConsole,
            runtimeIdentifier: RetroRuntime.runtimeID,
            compatibilityStatus: .runtimeNotReady,
            relativeFilePath: "\(gameID.uuidString)/homebrew.gb"
        )

        let report = service.evaluate(game: record)
        XCTAssertEqual(report.status, .runtimeNotReady)
        XCTAssertFalse(report.canLaunch)
    }

    func testMissingSandboxedFileReportsIncompatible() {
        let record = GameRecord(
            title: "Missing File Game",
            platform: .dos,
            runtimeIdentifier: DOSRuntime.runtimeID,
            compatibilityStatus: .runtimeNotReady,
            relativeFilePath: "nonexistent/file.dosz"
        )

        let report = service.evaluate(game: record)
        XCTAssertEqual(report.status, .incompatible)
        XCTAssertFalse(report.canLaunch)
    }
}
