import Foundation

/// Central registry managing all `GameRuntime` implementations in iDeck.
///
/// Enforces `NoJITPolicy` upon registration: any runtime requiring JIT,
/// dynamic executable memory, private APIs, or silent JIT fallback is rejected.
@MainActor
public final class RuntimeRegistry: ObservableObject {
    @Published public private(set) var registeredRuntimes: [any GameRuntime] = []
    @Published public private(set) var auditResults: [NoJITAuditResult] = []
    @Published public private(set) var rejectedRuntimeNames: [String] = []

    private let policy: NoJITPolicy
    private var runtimesByID: [String: any GameRuntime] = [:]

    public init(policy: NoJITPolicy = .shared) {
        self.policy = policy
    }

    /// Registers the standard Milestone 1 runtimes (Native AOT + 3 honest interpreter placeholders).
    public func registerDefaultRuntimes() {
        let defaults: [any GameRuntime] = [
            NativeRuntime(),
            DOSRuntime(),
            RetroRuntime(),
            AdventureRuntime()
        ]
        for runtime in defaults {
            try? register(runtime)
        }
    }

    /// Audits and registers a runtime. Throws `NoJITPolicyError` if the runtime violates No-JIT rules.
    public func register(_ runtime: any GameRuntime) throws {
        let audit = policy.audit(descriptor: runtime.auditDescriptor)
        auditResults.removeAll { $0.subject == runtime.name }
        auditResults.append(audit)

        do {
            try policy.enforceCompliance(for: runtime.auditDescriptor)
        } catch {
            if !rejectedRuntimeNames.contains(runtime.name) {
                rejectedRuntimeNames.append(runtime.name)
            }
            throw error
        }

        runtimesByID[runtime.identifier] = runtime
        if let existingIndex = registeredRuntimes.firstIndex(where: { $0.identifier == runtime.identifier }) {
            registeredRuntimes[existingIndex] = runtime
        } else {
            registeredRuntimes.append(runtime)
        }
    }

    public func runtime(forIdentifier identifier: String) -> (any GameRuntime)? {
        runtimesByID[identifier]
    }

    /// Returns the first registered, policy-compliant runtime supporting a given platform.
    /// Never substitutes a JIT backend if no compliant runtime is available.
    public func runtime(for platform: GamePlatform) -> (any GameRuntime)? {
        registeredRuntimes.first { $0.supportedPlatforms.contains(platform) }
    }

    public func allCapabilityReports() -> [RuntimeCapabilityReport] {
        registeredRuntimes.map { $0.capabilityReport() }
    }
}
