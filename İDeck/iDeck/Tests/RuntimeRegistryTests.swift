import XCTest
@testable import iDeck

private final class MockProhibitedJITRuntime: GameRuntime, @unchecked Sendable {
    let identifier = "com.test.prohibited.jit"
    let name = "Illegal JIT Runtime"
    let version = "0.0.1"
    let supportedPlatforms: [GamePlatform] = [.retroConsole]
    let executionMode: RuntimeExecutionMode = .jitCompilation
    let isPlaceholder = false
    let supportsSaveStates = false

    var auditDescriptor: RuntimeAuditDescriptor {
        RuntimeAuditDescriptor(
            identifier: identifier,
            name: name,
            executionMode: .jitCompilation,
            requiresJIT: true,
            usesDynamicExecutableMemory: true
        )
    }

    func capabilityReport() -> RuntimeCapabilityReport {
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
            availableFeatures: [],
            unavailableFeatures: [],
            architectureNotes: ""
        )
    }

    func detectCompatibility(for game: GameRecord) -> CompatibilityReport {
        CompatibilityReport(
            status: .prohibitedByPolicy,
            runtimeIdentifier: identifier,
            runtimeName: name,
            summary: "Prohibited",
            details: [],
            canLaunch: false
        )
    }

    func initializeRuntime() async throws {}
    func launch(game: GameRecord, context: GameLaunchContext) async throws -> GameSessionHandle {
        throw RuntimeError.policyViolation("JIT prohibited")
    }
    func stop(session: GameSessionHandle) async {}
}

@MainActor
final class RuntimeRegistryTests: XCTestCase {
    func testDefaultRuntimesRegisterAndPassAudit() {
        let registry = RuntimeRegistry()
        registry.registerDefaultRuntimes()

        XCTAssertEqual(registry.registeredRuntimes.count, 4)
        XCTAssertNotNil(registry.runtime(forIdentifier: NativeRuntime.runtimeID))
        XCTAssertNotNil(registry.runtime(forIdentifier: DOSRuntime.runtimeID))
        XCTAssertNotNil(registry.runtime(forIdentifier: RetroRuntime.runtimeID))
        XCTAssertNotNil(registry.runtime(forIdentifier: AdventureRuntime.runtimeID))
        XCTAssertTrue(registry.auditResults.allSatisfy(\.isCompliant))
        XCTAssertTrue(registry.rejectedRuntimeNames.isEmpty)
    }

    func testRegistryRejectsJITRuntime() {
        let registry = RuntimeRegistry()
        let illegal = MockProhibitedJITRuntime()

        XCTAssertThrowsError(try registry.register(illegal))
        XCTAssertNil(registry.runtime(forIdentifier: illegal.identifier))
        XCTAssertTrue(registry.rejectedRuntimeNames.contains(illegal.name))
    }

    func testPlaceholderRuntimesHonestlyRefuseToLaunch() async {
        let placeholders: [any GameRuntime] = [DOSRuntime(), RetroRuntime(), AdventureRuntime()]
        let context = GameLaunchContext(resolvedFileURL: nil, graphicsPreset: .balanced, masterVolume: 0.8)

        for runtime in placeholders {
            XCTAssertTrue(runtime.isPlaceholder)
            let dummy = GameRecord(
                title: "Test Title",
                platform: runtime.supportedPlatforms[0],
                runtimeIdentifier: runtime.identifier,
                compatibilityStatus: .runtimeNotReady
            )
            do {
                _ = try await runtime.launch(game: dummy, context: context)
                XCTFail("\(runtime.name) must not pretend it can launch games in Milestone 1")
            } catch let error as RuntimeError {
                guard case .runtimeNotYetImplemented = error else {
                    XCTFail("Expected runtimeNotYetImplemented, got \(error)")
                    return
                }
            } catch {
                XCTFail("Unexpected error: \(error)")
            }
        }
    }

    func testNativeRuntimeLaunchesAndStopsDemoGame() async throws {
        let runtime = NativeRuntime()
        try await runtime.initializeRuntime()
        let demo = GameRecord.makeBuiltInDemoRecord()
        let context = GameLaunchContext(resolvedFileURL: nil, graphicsPreset: .balanced, masterVolume: 1.0)

        let handle = try await runtime.launch(game: demo, context: context)
        XCTAssertEqual(handle.gameID, GameRecord.builtInDemoID)
        XCTAssertEqual(handle.runtimeIdentifier, NativeRuntime.runtimeID)
        await runtime.stop(session: handle)
    }
}
