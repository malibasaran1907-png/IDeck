import XCTest
@testable import iDeck

@MainActor
final class InterpreterBenchmarkServiceTests: XCTestCase {
    private var tempDir: URL!
    private var storage: SandboxStorageManager!
    private var performance: PerformanceService!
    private var benchmark: InterpreterBenchmarkService!

    override func setUp() async throws {
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("iDeckBenchTests_\(UUID().uuidString)", isDirectory: true)
        storage = SandboxStorageManager(customRootURL: tempDir)
        performance = PerformanceService()
        benchmark = InterpreterBenchmarkService(storageManager: storage, performanceService: performance)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    func testRunsPureInterpreterBenchmarkAndPersistsLocally() async {
        let first = await benchmark.runBenchmark(instructionCount: 50_000, rasterFrames: 2)
        let second = await benchmark.runBenchmark(instructionCount: 50_000, rasterFrames: 2)

        XCTAssertNotNil(first)
        XCTAssertNotNil(second)
        XCTAssertEqual(first?.executionMode, .interpreterOnly)
        XCTAssertGreaterThan(first?.millionOpsPerSecond ?? 0, 0)
        XCTAssertGreaterThan(first?.softwareRasterFPS ?? 0, 0)
        // Deterministic workload must produce the same checksum across runs.
        XCTAssertEqual(first?.checksum, second?.checksum)
        XCTAssertEqual(benchmark.recentResults.count, 2)
    }
}
