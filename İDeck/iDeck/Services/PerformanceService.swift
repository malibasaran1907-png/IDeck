import Foundation
import Combine
#if canImport(Metal)
import Metal
#endif
#if canImport(UIKit)
import UIKit
#endif

/// Universal Apple device form factor detected via public UIKit idioms.
public enum AppleDeviceFormFactor: String, Codable, Sendable {
    case iPhone = "iPhone"
    case iPad = "iPad"
    case other = "Apple Device"
}

/// Hardware capability tier inferred dynamically from RAM, CPU cores, Metal GPU family,
/// and device idiom — never assuming all devices share identical hardware and never
/// treating higher tiers as exempt from No-JIT rules.
public enum DeviceCapabilityTier: String, Codable, Sendable {
    case legacy = "Legacy / Low-Memory"
    case baselineMobile = "Baseline Mobile (iPhone 13 / A15 Class)"
    case highPerformanceMobile = "High-Performance Mobile"
    case appleSiliconTablet = "Apple Silicon iPad (M-Series Class)"

    public var recommendedGraphicsPreset: GraphicsQualityPreset {
        switch self {
        case .legacy: return .performance
        case .baselineMobile: return .balanced
        case .highPerformanceMobile, .appleSiliconTablet: return .quality
        }
    }

    public var referenceRoleDescription: String {
        switch self {
        case .legacy:
            return "Conservative memory & shader profile for older iPhones."
        case .baselineMobile:
            return "Baseline compatibility target (iPhone 13 / A15 Bionic class)."
        case .highPerformanceMobile:
            return "Enhanced mobile GPU/RAM headroom (strictly No-JIT)."
        case .appleSiliconTablet:
            return "High-performance iPad class (iPad Air M5 class — strictly No-JIT)."
        }
    }
}

/// Snapshot of runtime hardware capabilities and live thermal/memory telemetry.
public struct DeviceTelemetrySnapshot: Equatable, Sendable {
    public let formFactor: AppleDeviceFormFactor
    public let deviceDisplayName: String
    public let osVersionDescription: String
    public let physicalMemoryGB: Double
    public let processorCount: Int
    public let metalDeviceName: String
    public let supportsMetal: Bool
    public let supportsAppleGPUFamily7Plus: Bool
    public let supportsAppleGPUFamily8Plus: Bool
    public let capabilityTier: DeviceCapabilityTier
    public let thermalStateDescription: String
    public let thermalStateLevel: Int
    public let isLowPowerModeEnabled: Bool
    public let memoryWarningCount: Int
    public let lastMemoryWarningAt: Date?

    public init(
        formFactor: AppleDeviceFormFactor = .iPhone,
        deviceDisplayName: String = "iOS Device",
        osVersionDescription: String = "iOS 16+",
        physicalMemoryGB: Double,
        processorCount: Int,
        metalDeviceName: String,
        supportsMetal: Bool,
        supportsAppleGPUFamily7Plus: Bool,
        supportsAppleGPUFamily8Plus: Bool = false,
        capabilityTier: DeviceCapabilityTier,
        thermalStateDescription: String,
        thermalStateLevel: Int,
        isLowPowerModeEnabled: Bool,
        memoryWarningCount: Int,
        lastMemoryWarningAt: Date? = nil
    ) {
        self.formFactor = formFactor
        self.deviceDisplayName = deviceDisplayName
        self.osVersionDescription = osVersionDescription
        self.physicalMemoryGB = physicalMemoryGB
        self.processorCount = processorCount
        self.metalDeviceName = metalDeviceName
        self.supportsMetal = supportsMetal
        self.supportsAppleGPUFamily7Plus = supportsAppleGPUFamily7Plus
        self.supportsAppleGPUFamily8Plus = supportsAppleGPUFamily8Plus
        self.capabilityTier = capabilityTier
        self.thermalStateDescription = thermalStateDescription
        self.thermalStateLevel = thermalStateLevel
        self.isLowPowerModeEnabled = isLowPowerModeEnabled
        self.memoryWarningCount = memoryWarningCount
        self.lastMemoryWarningAt = lastMemoryWarningAt
    }
}

/// Timestamped entry recorded during thermal or memory-pressure observation on a device.
public struct ThermalMemoryEvent: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let category: String
    public let detail: String
    public let thermalState: String

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        category: String,
        detail: String,
        thermalState: String
    ) {
        self.id = id
        self.timestamp = timestamp
        self.category = category
        self.detail = detail
        self.thermalState = thermalState
    }
}

/// Monitors thermal state, low-power mode, memory warnings, and Metal hardware capabilities
/// independently on each Apple device (baseline iPhone 13 through high-performance iPad Air M5).
@MainActor
public final class PerformanceService: ObservableObject {
    @Published public private(set) var telemetry: DeviceTelemetrySnapshot
    @Published public private(set) var effectiveGraphicsPreset: GraphicsQualityPreset
    @Published public private(set) var diagnosticLog: [ThermalMemoryEvent] = []

    private let artworkCache: ArtworkCacheService?
    private var observers: [NSObjectProtocol] = []
    private var memoryWarningCount: Int = 0
    private var lastMemoryWarningAt: Date?
    private var userRequestedPreset: GraphicsQualityPreset = .automatic

    public init(artworkCache: ArtworkCacheService? = nil) {
        self.artworkCache = artworkCache
        let initialSnapshot = Self.captureSnapshot(memoryWarningCount: 0, lastMemoryWarningAt: nil)
        self.telemetry = initialSnapshot
        self.effectiveGraphicsPreset = Self.resolveEffectivePreset(
            requested: .automatic,
            snapshot: initialSnapshot
        )
        appendEvent(
            category: "Session Start",
            detail: "\(initialSnapshot.formFactor.rawValue) • \(initialSnapshot.capabilityTier.rawValue)",
            thermalState: initialSnapshot.thermalStateDescription
        )
        registerObservers()
    }

    deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    public func applyUserGraphicsPreset(_ preset: GraphicsQualityPreset) {
        userRequestedPreset = preset
        refreshTelemetry()
    }

    public func refreshTelemetry() {
        let previousThermal = telemetry.thermalStateDescription
        let snapshot = Self.captureSnapshot(
            memoryWarningCount: memoryWarningCount,
            lastMemoryWarningAt: lastMemoryWarningAt
        )
        telemetry = snapshot
        effectiveGraphicsPreset = Self.resolveEffectivePreset(
            requested: userRequestedPreset,
            snapshot: snapshot
        )
        if snapshot.thermalStateDescription != previousThermal {
            appendEvent(
                category: "Thermal Change",
                detail: "Transitioned from \(previousThermal) to \(snapshot.thermalStateDescription)",
                thermalState: snapshot.thermalStateDescription
            )
        }
    }

    /// Invoked when a game session finishes to reclaim caches and minimize resident memory.
    public func releasePostSessionResources() {
        artworkCache?.evictMemoryCache()
        refreshTelemetry()
        appendEvent(
            category: "Post-Session Cleanup",
            detail: "Evicted in-memory artwork cache and refreshed device telemetry.",
            thermalState: telemetry.thermalStateDescription
        )
    }

    /// Safe diagnostic hook to verify memory-pressure cache eviction behavior on physical devices.
    public func handleMemoryWarning(simulated: Bool = false) {
        memoryWarningCount += 1
        lastMemoryWarningAt = Date()
        artworkCache?.evictMemoryCache()
        refreshTelemetry()
        appendEvent(
            category: simulated ? "Memory Pressure Test" : "OS Memory Warning",
            detail: "Evicted artwork cache (total warnings: \(memoryWarningCount)).",
            thermalState: telemetry.thermalStateDescription
        )
    }

    /// Whether the ambient Metal background shader should actively render given device capability and thermal state.
    public func shouldRenderMetalBackdrop(userEnabled: Bool) -> Bool {
        guard userEnabled, telemetry.supportsMetal else { return false }
        if telemetry.isLowPowerModeEnabled { return false }
        if telemetry.thermalStateLevel >= 2 { return false }
        return effectiveGraphicsPreset.enableMetalBackdrop
    }

    private func appendEvent(category: String, detail: String, thermalState: String) {
        let event = ThermalMemoryEvent(category: category, detail: detail, thermalState: thermalState)
        diagnosticLog.insert(event, at: 0)
        if diagnosticLog.count > 25 {
            diagnosticLog = Array(diagnosticLog.prefix(25))
        }
    }

    private func registerObservers() {
        let center = NotificationCenter.default

        observers.append(
            center.addObserver(
                forName: ProcessInfo.thermalStateDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.refreshTelemetry()
                }
            }
        )

        observers.append(
            center.addObserver(
                forName: Notification.Name.NSProcessInfoPowerStateDidChange,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.refreshTelemetry()
                }
            }
        )

        #if canImport(UIKit)
        observers.append(
            center.addObserver(
                forName: UIApplication.didReceiveMemoryWarningNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.handleMemoryWarning(simulated: false)
                }
            }
        )
        #endif
    }

    public static func resolveEffectivePreset(
        requested: GraphicsQualityPreset,
        snapshot: DeviceTelemetrySnapshot
    ) -> GraphicsQualityPreset {
        if snapshot.thermalStateLevel >= 2 || snapshot.isLowPowerModeEnabled {
            return .performance
        }
        if requested == .automatic {
            return snapshot.capabilityTier.recommendedGraphicsPreset
        }
        return requested
    }

    public static func classifyCapabilityTier(
        formFactor: AppleDeviceFormFactor,
        physicalMemoryGB: Double,
        processorCount: Int,
        supportsMetal: Bool,
        supportsAppleGPUFamily7Plus: Bool,
        supportsAppleGPUFamily8Plus: Bool
    ) -> DeviceCapabilityTier {
        if physicalMemoryGB < 3.2 || !supportsMetal {
            return .legacy
        }
        if formFactor == .iPad && physicalMemoryGB >= 7.0 && processorCount >= 8 && supportsAppleGPUFamily7Plus {
            return .appleSiliconTablet
        }
        if physicalMemoryGB >= 5.5 && supportsAppleGPUFamily8Plus {
            return .highPerformanceMobile
        }
        // Baseline target (e.g., iPhone 13 with 4 GB RAM, 6-core A15 Bionic, Apple GPU Family 7/8).
        return .baselineMobile
    }

    private static func captureSnapshot(
        memoryWarningCount: Int,
        lastMemoryWarningAt: Date?
    ) -> DeviceTelemetrySnapshot {
        let info = ProcessInfo.processInfo
        let ramGB = Double(info.physicalMemory) / 1_073_741_824.0
        let cores = info.processorCount

        var formFactor: AppleDeviceFormFactor = .other
        var deviceName = "Apple Device"
        var osVersion = info.operatingSystemVersionString

        #if canImport(UIKit)
        let uiDevice = UIDevice.current
        deviceName = uiDevice.model
        osVersion = "\(uiDevice.systemName) \(uiDevice.systemVersion)"
        switch uiDevice.userInterfaceIdiom {
        case .phone: formFactor = .iPhone
        case .pad: formFactor = .iPad
        default: formFactor = .other
        }
        #endif

        var metalName = "Unavailable"
        var hasMetal = false
        var family7Plus = false
        var family8Plus = false

        #if canImport(Metal)
        if let device = MTLCreateSystemDefaultDevice() {
            hasMetal = true
            metalName = device.name
            family7Plus = device.supportsFamily(.apple7)
            family8Plus = device.supportsFamily(.apple8)
        }
        #endif

        let tier = classifyCapabilityTier(
            formFactor: formFactor,
            physicalMemoryGB: ramGB,
            processorCount: cores,
            supportsMetal: hasMetal,
            supportsAppleGPUFamily7Plus: family7Plus,
            supportsAppleGPUFamily8Plus: family8Plus
        )

        let (thermalDesc, thermalLevel): (String, Int)
        switch info.thermalState {
        case .nominal:
            (thermalDesc, thermalLevel) = ("Nominal", 0)
        case .fair:
            (thermalDesc, thermalLevel) = ("Fair", 1)
        case .serious:
            (thermalDesc, thermalLevel) = ("Serious (Throttling)", 2)
        case .critical:
            (thermalDesc, thermalLevel) = ("Critical (Cooling Required)", 3)
        @unknown default:
            (thermalDesc, thermalLevel) = ("Unknown", 0)
        }

        return DeviceTelemetrySnapshot(
            formFactor: formFactor,
            deviceDisplayName: deviceName,
            osVersionDescription: osVersion,
            physicalMemoryGB: ramGB,
            processorCount: cores,
            metalDeviceName: metalName,
            supportsMetal: hasMetal,
            supportsAppleGPUFamily7Plus: family7Plus,
            supportsAppleGPUFamily8Plus: family8Plus,
            capabilityTier: tier,
            thermalStateDescription: thermalDesc,
            thermalStateLevel: thermalLevel,
            isLowPowerModeEnabled: info.isLowPowerModeEnabled,
            memoryWarningCount: memoryWarningCount,
            lastMemoryWarningAt: lastMemoryWarningAt
        )
    }
}
