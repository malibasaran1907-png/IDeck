import XCTest
@testable import iDeck

@MainActor
final class PerformanceServiceTests: XCTestCase {
    func testThermalPressureForcesPerformancePreset() {
        let hotSnapshot = DeviceTelemetrySnapshot(
            formFactor: .iPad,
            physicalMemoryGB: 8.0,
            processorCount: 8,
            metalDeviceName: "Apple M5 GPU",
            supportsMetal: true,
            supportsAppleGPUFamily7Plus: true,
            supportsAppleGPUFamily8Plus: true,
            capabilityTier: .appleSiliconTablet,
            thermalStateDescription: "Serious",
            thermalStateLevel: 2,
            isLowPowerModeEnabled: false,
            memoryWarningCount: 0
        )

        let resolved = PerformanceService.resolveEffectivePreset(requested: .quality, snapshot: hotSnapshot)
        XCTAssertEqual(resolved, .performance)
    }

    func testBaselineIPhone13AndIPadAirM5TierClassification() {
        let iphone13Tier = PerformanceService.classifyCapabilityTier(
            formFactor: .iPhone,
            physicalMemoryGB: 4.0,
            processorCount: 6,
            supportsMetal: true,
            supportsAppleGPUFamily7Plus: true,
            supportsAppleGPUFamily8Plus: true
        )
        XCTAssertEqual(iphone13Tier, .baselineMobile)
        XCTAssertEqual(iphone13Tier.recommendedGraphicsPreset, .balanced)

        let ipadM5Tier = PerformanceService.classifyCapabilityTier(
            formFactor: .iPad,
            physicalMemoryGB: 8.0,
            processorCount: 8,
            supportsMetal: true,
            supportsAppleGPUFamily7Plus: true,
            supportsAppleGPUFamily8Plus: true
        )
        XCTAssertEqual(ipadM5Tier, .appleSiliconTablet)
        XCTAssertEqual(ipadM5Tier.recommendedGraphicsPreset, .quality)
    }

    func testLegacyDeviceRecommendsPerformanceInAutomaticMode() {
        let legacySnapshot = DeviceTelemetrySnapshot(
            formFactor: .iPhone,
            physicalMemoryGB: 2.0,
            processorCount: 4,
            metalDeviceName: "Apple A11 GPU",
            supportsMetal: true,
            supportsAppleGPUFamily7Plus: false,
            capabilityTier: .legacy,
            thermalStateDescription: "Nominal",
            thermalStateLevel: 0,
            isLowPowerModeEnabled: false,
            memoryWarningCount: 0
        )

        let resolved = PerformanceService.resolveEffectivePreset(requested: .automatic, snapshot: legacySnapshot)
        XCTAssertEqual(resolved, .performance)
    }

    func testMemoryWarningIncrementsCounterAndLogsEvent() {
        let service = PerformanceService()
        let initialCount = service.telemetry.memoryWarningCount
        service.handleMemoryWarning(simulated: true)

        XCTAssertEqual(service.telemetry.memoryWarningCount, initialCount + 1)
        XCTAssertEqual(service.diagnosticLog.first?.category, "Memory Pressure Test")
    }
}
