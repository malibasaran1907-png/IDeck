import Foundation

/// Evaluates game compatibility by combining `RuntimeRegistry`, `NoJITPolicy`,
/// sandboxed file presence, and device hardware capability checks.
@MainActor
public final class CompatibilityService: ObservableObject {
    private let runtimeRegistry: RuntimeRegistry
    private let policy: NoJITPolicy
    private let storageManager: SandboxStorageManager
    private let performanceService: PerformanceService?

    public init(
        runtimeRegistry: RuntimeRegistry,
        policy: NoJITPolicy = .shared,
        storageManager: SandboxStorageManager,
        performanceService: PerformanceService? = nil
    ) {
        self.runtimeRegistry = runtimeRegistry
        self.policy = policy
        self.storageManager = storageManager
        self.performanceService = performanceService
    }

    public func evaluate(game: GameRecord) -> CompatibilityReport {
        // Locate runtime by explicit identifier or fall back to platform match (never JIT).
        let runtime = runtimeRegistry.runtime(forIdentifier: game.runtimeIdentifier)
            ?? runtimeRegistry.runtime(for: game.platform)

        guard let runtime else {
            return CompatibilityReport(
                status: .incompatible,
                runtimeIdentifier: nil,
                runtimeName: "Unavailable",
                summary: "No compliant runtime is installed for \(game.platform.displayName).",
                details: [
                    "iDeck will never silently substitute a JIT runtime when an interpreter is unavailable."
                ],
                canLaunch: false
            )
        }

        // Re-verify runtime against NoJITPolicy before reporting playable.
        let audit = policy.audit(descriptor: runtime.auditDescriptor)
        if !audit.isCompliant {
            return CompatibilityReport(
                status: .prohibitedByPolicy,
                runtimeIdentifier: runtime.identifier,
                runtimeName: runtime.name,
                summary: "Blocked by iDeck's mandatory No-JIT security policy.",
                details: audit.violations.map { "\($0.capability.rawValue): \($0.detail)" },
                canLaunch: false
            )
        }

        // For non-built-in games, verify the sandboxed file still exists on disk.
        if !game.isBuiltInDemo {
            guard let relPath = game.relativeFilePath,
                  let resolvedURL = storageManager.resolvedGameFileURL(relativePath: relPath),
                  FileManager.default.fileExists(atPath: resolvedURL.path) else {
                return CompatibilityReport(
                    status: .incompatible,
                    runtimeIdentifier: runtime.identifier,
                    runtimeName: runtime.name,
                    summary: "Game file is missing from the local sandbox.",
                    details: [
                        "Re-import your legally owned game file to restore access."
                    ],
                    canLaunch: false
                )
            }
        }

        var report = runtime.detectCompatibility(for: game)

        // Append hardware capability advisory when running on low-memory / constrained devices.
        if let telemetry = performanceService?.telemetry, report.canLaunch {
            var updatedDetails = report.details
            updatedDetails.append("Device Tier: \(telemetry.capabilityTier.rawValue) (\(String(format: "%.1f", telemetry.physicalMemoryGB)) GB RAM)")
            report = CompatibilityReport(
                status: report.status,
                runtimeIdentifier: report.runtimeIdentifier,
                runtimeName: report.runtimeName,
                summary: report.summary,
                details: updatedDetails,
                canLaunch: report.canLaunch
            )
        }

        return report
    }
}
