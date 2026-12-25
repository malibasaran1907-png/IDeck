import XCTest
@testable import iDeck

final class NoJITPolicyTests: XCTestCase {
    private let policy = NoJITPolicy()

    func testApprovesAheadOfTimeAndInterpreterRuntimes() throws {
        let native = RuntimeAuditDescriptor(
            identifier: "test.native",
            name: "Test Native",
            executionMode: .aheadOfTimeNative
        )
        let interpreter = RuntimeAuditDescriptor(
            identifier: "test.interpreter",
            name: "Test Interpreter",
            executionMode: .interpreterOnly
        )

        XCTAssertTrue(policy.audit(descriptor: native).isCompliant)
        XCTAssertTrue(policy.audit(descriptor: interpreter).isCompliant)
        XCTAssertNoThrow(try policy.enforceCompliance(for: native))
        XCTAssertNoThrow(try policy.enforceCompliance(for: interpreter))
    }

    func testRejectsJITAndDynamicExecutableMemory() {
        let jitDescriptor = RuntimeAuditDescriptor(
            identifier: "test.jit",
            name: "Prohibited Dynarec",
            executionMode: .jitCompilation,
            requiresJIT: true,
            usesDynamicExecutableMemory: true
        )

        let result = policy.audit(descriptor: jitDescriptor)
        XCTAssertFalse(result.isCompliant)
        XCTAssertGreaterThanOrEqual(result.violations.count, 3)

        XCTAssertThrowsError(try policy.enforceCompliance(for: jitDescriptor)) { error in
            guard case NoJITPolicyError.runtimeRejected = error else {
                XCTFail("Expected runtimeRejected error, got \(error)")
                return
            }
        }
    }

    func testRejectsSilentJITFallback() {
        let sneakyRuntime = RuntimeAuditDescriptor(
            identifier: "test.fallback",
            name: "Sneaky Fallback Runtime",
            executionMode: .interpreterOnly,
            allowsSilentJITFallback: true
        )

        XCTAssertFalse(policy.audit(descriptor: sneakyRuntime).isCompliant)
        XCTAssertThrowsError(try policy.enforceCompliance(for: sneakyRuntime)) { error in
            XCTAssertEqual(error as? NoJITPolicyError, .silentJITFallbackProhibited(runtimeName: "Sneaky Fallback Runtime"))
        }
    }

    func testRejectsPrivateAPIsAndJailbreakDependencies() {
        let descriptor = RuntimeAuditDescriptor(
            identifier: "test.private",
            name: "Private API Core",
            executionMode: .interpreterOnly,
            usesPrivateAPIs: true,
            requiresJailbreak: true,
            downloadsExecutableCode: true
        )

        let result = policy.audit(descriptor: descriptor)
        XCTAssertFalse(result.isCompliant)
        let capabilities = Set(result.violations.map(\.capability))
        XCTAssertTrue(capabilities.contains(.privateIOSAPIs))
        XCTAssertTrue(capabilities.contains(.jailbreakAPIs))
        XCTAssertTrue(capabilities.contains(.downloadedExecutablePlugins))
    }

    func testRejectsMachOAndExecutableExtensionsOnImport() {
        let machO64LE = Data([0xCF, 0xFA, 0xED, 0xFE, 0x0C, 0x00, 0x00, 0x01])
        XCTAssertThrowsError(try policy.validateImportedFile(fileName: "disguised.gb", headerBytes: machO64LE))

        let shebang = Data("#!/bin/sh\necho hi".utf8)
        XCTAssertThrowsError(try policy.validateImportedFile(fileName: "script.dat", headerBytes: shebang))

        let benignData = Data([0x00, 0x01, 0x02, 0x03, 0x47, 0x42, 0x52, 0x4F])
        XCTAssertThrowsError(try policy.validateImportedFile(fileName: "plugin.dylib", headerBytes: benignData))
        XCTAssertNoThrow(try policy.validateImportedFile(fileName: "homebrew.gb", headerBytes: benignData))
    }

    func testJITRemainsProhibitedAcrossAllAppleDevicesIncludingIPadAirM5() {
        XCTAssertFalse(policy.isJITPermitted(forDeviceClass: "iPhone 13 (A15 Bionic)", physicalMemoryGB: 4.0))
        XCTAssertFalse(policy.isJITPermitted(forDeviceClass: "iPad Air M5 (Apple M5)", physicalMemoryGB: 8.0))
        XCTAssertFalse(policy.isJITPermitted(forDeviceClass: "iPad Pro M-Series", physicalMemoryGB: 16.0))
    }
}
