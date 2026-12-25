import Foundation

/// Execution strategies declared by game runtimes and dependencies.
///
/// iDeck enforces a strict No-JIT policy: only `.aheadOfTimeNative` and
/// `.interpreterOnly` are permitted. Any dynamic code generation strategy is
/// unconditionally rejected at audit and registration time.
public enum RuntimeExecutionMode: String, Codable, CaseIterable, Hashable, Sendable {
    /// Compiled ahead-of-time inside the signed iOS application bundle (e.g., Swift / SpriteKit / Metal).
    case aheadOfTimeNative = "ahead_of_time_native"
    /// Pure interpreter-based execution operating strictly on data memory, with zero dynamic machine code.
    case interpreterOnly = "interpreter_only"
    /// Prohibited: Just-In-Time compilation or dynamic recompilation (dynarec).
    case jitCompilation = "jit_compilation"
    /// Prohibited: Runtime-generated machine code or executable heap pages.
    case dynamicExecutableMemory = "dynamic_executable_memory"
    /// Prohibited: Downloaded or externally loaded executable binaries/plugins.
    case downloadedExecutablePlugin = "downloaded_executable_plugin"

    public var displayName: String {
        switch self {
        case .aheadOfTimeNative:
            return "Ahead-of-Time Native (AOT)"
        case .interpreterOnly:
            return "Interpreter-Only (No JIT)"
        case .jitCompilation:
            return "JIT Compilation (PROHIBITED)"
        case .dynamicExecutableMemory:
            return "Dynamic Executable Memory (PROHIBITED)"
        case .downloadedExecutablePlugin:
            return "Downloaded Executable Plugin (PROHIBITED)"
        }
    }

    public var isPermittedByNoJITPolicy: Bool {
        switch self {
        case .aheadOfTimeNative, .interpreterOnly:
            return true
        case .jitCompilation, .dynamicExecutableMemory, .downloadedExecutablePlugin:
            return false
        }
    }
}

/// Prohibited capabilities explicitly banned by iDeck's security architecture.
public enum ProhibitedCapability: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case jitCompilation = "JIT Compilation"
    case mapJIT = "MAP_JIT Memory Mapping"
    case dynamicExecutableMemory = "Dynamic Executable Memory (W^X Violation)"
    case jitEnablers = "External JIT Enablers / Debugger Attach Hacks"
    case jailbreakAPIs = "Jailbreak-Only APIs"
    case privateIOSAPIs = "Private / Undocumented iOS APIs"
    case downloadedExecutablePlugins = "Downloaded Executable Plugins"
    case runtimeGeneratedMachineCode = "Runtime-Generated Machine Code"
    case unsignedExecutableCode = "Unsigned Executable Code"

    public var id: String { rawValue }

    public var rationale: String {
        switch self {
        case .jitCompilation:
            return "Disallowed by iOS App Store guidelines and iDeck's strict no-JIT mandate."
        case .mapJIT:
            return "Requires entitlements unavailable to standard App Store and independently signed iOS apps."
        case .dynamicExecutableMemory:
            return "Violates iOS W^X code-signing enforcement and introduces unacceptable security risks."
        case .jitEnablers:
            return "iDeck must run natively on stock iOS without external tether tools or debugger exploits."
        case .jailbreakAPIs:
            return "iDeck must never require a jailbroken device."
        case .privateIOSAPIs:
            return "All functionality must rely strictly on public Apple SDK frameworks."
        case .downloadedExecutablePlugins:
            return "Only signed, ahead-of-time compiled code inside the app bundle may execute."
        case .runtimeGeneratedMachineCode:
            return "All emulation cores must execute via pure interpreters, never dynarecs."
        case .unsignedExecutableCode:
            return "Imported user files are treated strictly as inert data, never executable code."
        }
    }
}

/// Declarative manifest describing a runtime or third-party dependency for auditing.
public struct RuntimeAuditDescriptor: Equatable, Hashable, Sendable {
    public let identifier: String
    public let name: String
    public let executionMode: RuntimeExecutionMode
    public let requiresJIT: Bool
    public let usesDynamicExecutableMemory: Bool
    public let usesPrivateAPIs: Bool
    public let requiresJailbreak: Bool
    public let downloadsExecutableCode: Bool
    public let allowsSilentJITFallback: Bool

    public init(
        identifier: String,
        name: String,
        executionMode: RuntimeExecutionMode,
        requiresJIT: Bool = false,
        usesDynamicExecutableMemory: Bool = false,
        usesPrivateAPIs: Bool = false,
        requiresJailbreak: Bool = false,
        downloadsExecutableCode: Bool = false,
        allowsSilentJITFallback: Bool = false
    ) {
        self.identifier = identifier
        self.name = name
        self.executionMode = executionMode
        self.requiresJIT = requiresJIT
        self.usesDynamicExecutableMemory = usesDynamicExecutableMemory
        self.usesPrivateAPIs = usesPrivateAPIs
        self.requiresJailbreak = requiresJailbreak
        self.downloadsExecutableCode = downloadsExecutableCode
        self.allowsSilentJITFallback = allowsSilentJITFallback
    }
}

/// Policy violation discovered during a runtime, dependency, or file import audit.
public struct NoJITViolation: Identifiable, Equatable, Hashable, Sendable {
    public let id: UUID
    public let subject: String
    public let capability: ProhibitedCapability
    public let detail: String

    public init(
        id: UUID = UUID(),
        subject: String,
        capability: ProhibitedCapability,
        detail: String
    ) {
        self.id = id
        self.subject = subject
        self.capability = capability
        self.detail = detail
    }
}

/// Result of auditing a runtime, dependency list, or imported file against `NoJITPolicy`.
public struct NoJITAuditResult: Equatable, Sendable {
    public let subject: String
    public let isCompliant: Bool
    public let violations: [NoJITViolation]
    public let auditedAt: Date

    public init(
        subject: String,
        violations: [NoJITViolation],
        auditedAt: Date = Date()
    ) {
        self.subject = subject
        self.isCompliant = violations.isEmpty
        self.violations = violations
        self.auditedAt = auditedAt
    }
}

/// Errors thrown when an operation attempts to violate `NoJITPolicy`.
public enum NoJITPolicyError: LocalizedError, Equatable, Sendable {
    case runtimeRejected(name: String, violations: [NoJITViolation])
    case prohibitedExecutableImport(fileName: String, reason: String)
    case silentJITFallbackProhibited(runtimeName: String)

    public var errorDescription: String? {
        switch self {
        case let .runtimeRejected(name, violations):
            let reasons = violations.map { $0.capability.rawValue }.joined(separator: ", ")
            return "Runtime '\(name)' was rejected by NoJITPolicy: \(reasons)."
        case let .prohibitedExecutableImport(fileName, reason):
            return "Import blocked for '\(fileName)': \(reason)"
        case let .silentJITFallbackProhibited(runtimeName):
            return "Runtime '\(runtimeName)' cannot silently fall back to JIT when an interpreter is unavailable."
        }
    }
}

/// Central security policy enforcing iDeck's strict No-JIT, public-API-only,
/// and non-executable-import guarantees.
///
/// Design invariants:
/// 1. JIT compilation, `MAP_JIT`, dynamic executable memory, private APIs,
///    jailbreak dependencies, and downloaded executable plugins are strictly prohibited.
/// 2. All emulation runtimes MUST be interpreter-based; native engines MUST be AOT-compiled.
/// 3. If an interpreter is unavailable, iDeck MUST report unavailability instead of
///    silently substituting a JIT backend.
/// 4. Imported user files are inspected and rejected if they appear to be native executable
///    binaries (e.g., Mach-O headers, `.dylib`, `.framework`, `.app`, `.ipa`).
public final class NoJITPolicy: Sendable {
    public static let shared = NoJITPolicy()

    public static let policyVersion = "1.0.0"

    /// File extensions explicitly blocked from game file import to prevent importing executable packages/code.
    public static let prohibitedImportExtensions: Set<String> = [
        "dylib", "so", "dll", "framework", "xcframework", "app", "ipa",
        "pkg", "dmg", "deb", "exe", "msi", "sh", "command", "plist",
        "mobileprovision", "o", "a", "bc", "wasm"
    ]

    /// Known Mach-O / Fat binary magic headers (big & little endian, 32 & 64 bit) and ELF/PE headers.
    private static let prohibitedBinaryMagics: [(label: String, bytes: [UInt8])] = [
        ("Mach-O 32-bit BE", [0xFE, 0xED, 0xFA, 0xCE]),
        ("Mach-O 32-bit LE", [0xCE, 0xFA, 0xED, 0xFE]),
        ("Mach-O 64-bit BE", [0xFE, 0xED, 0xFA, 0xCF]),
        ("Mach-O 64-bit LE", [0xCF, 0xFA, 0xED, 0xFE]),
        ("Mach-O Universal Fat", [0xCA, 0xFE, 0xBA, 0xBE]),
        ("Mach-O Universal Fat LE", [0xBE, 0xBA, 0xFE, 0xCA]),
        ("ELF Executable", [0x7F, 0x45, 0x4C, 0x46]),
        ("Windows PE/MZ Executable", [0x4D, 0x5A])
    ]

    public init() {}

    /// All prohibited capabilities enforced by this policy.
    public var prohibitedCapabilities: [ProhibitedCapability] {
        ProhibitedCapability.allCases
    }

    /// Concise human-readable compliance statement for UI and diagnostics.
    public var complianceStatement: String {
        "iDeck strictly prohibits JIT compilation, MAP_JIT, dynamic executable memory, private APIs, jailbreak requirements, and downloaded executable code on ALL Apple devices — including high-performance Apple Silicon iPads (such as iPad Air M5) and iPhones (such as iPhone 13). Native games use AOT compilation; future emulators are strictly interpreter-only."
    }

    /// Explicitly asserts that higher-performance hardware (e.g., Apple M-series iPads)
    /// NEVER relaxes iDeck's No-JIT prohibition. Always returns `false`.
    public func isJITPermitted(forDeviceClass deviceClassDescription: String, physicalMemoryGB: Double) -> Bool {
        _ = deviceClassDescription
        _ = physicalMemoryGB
        return false
    }

    /// Audits a runtime or dependency descriptor and returns a full audit report.
    public func audit(descriptor: RuntimeAuditDescriptor) -> NoJITAuditResult {
        var violations: [NoJITViolation] = []

        if !descriptor.executionMode.isPermittedByNoJITPolicy {
            let capability: ProhibitedCapability
            switch descriptor.executionMode {
            case .jitCompilation:
                capability = .jitCompilation
            case .dynamicExecutableMemory:
                capability = .dynamicExecutableMemory
            case .downloadedExecutablePlugin:
                capability = .downloadedExecutablePlugins
            case .aheadOfTimeNative, .interpreterOnly:
                capability = .jitCompilation
            }
            violations.append(
                NoJITViolation(
                    subject: descriptor.name,
                    capability: capability,
                    detail: "Declared prohibited execution mode: \(descriptor.executionMode.displayName)."
                )
            )
        }

        if descriptor.requiresJIT {
            violations.append(
                NoJITViolation(
                    subject: descriptor.name,
                    capability: .jitCompilation,
                    detail: "Component declares `requiresJIT = true`."
                )
            )
        }

        if descriptor.usesDynamicExecutableMemory {
            violations.append(
                NoJITViolation(
                    subject: descriptor.name,
                    capability: .dynamicExecutableMemory,
                    detail: "Component requests dynamic executable memory / MAP_JIT."
                )
            )
        }

        if descriptor.usesPrivateAPIs {
            violations.append(
                NoJITViolation(
                    subject: descriptor.name,
                    capability: .privateIOSAPIs,
                    detail: "Component relies on private or undocumented iOS APIs."
                )
            )
        }

        if descriptor.requiresJailbreak {
            violations.append(
                NoJITViolation(
                    subject: descriptor.name,
                    capability: .jailbreakAPIs,
                    detail: "Component requires a jailbroken environment."
                )
            )
        }

        if descriptor.downloadsExecutableCode {
            violations.append(
                NoJITViolation(
                    subject: descriptor.name,
                    capability: .downloadedExecutablePlugins,
                    detail: "Component attempts to download or load external executable binaries."
                )
            )
        }

        if descriptor.allowsSilentJITFallback {
            violations.append(
                NoJITViolation(
                    subject: descriptor.name,
                    capability: .runtimeGeneratedMachineCode,
                    detail: "Component permits silent fallback to a JIT runtime when an interpreter is unavailable."
                )
            )
        }

        return NoJITAuditResult(subject: descriptor.name, violations: violations)
    }

    /// Validates a runtime descriptor and throws `NoJITPolicyError` if any violation is detected.
    public func enforceCompliance(for descriptor: RuntimeAuditDescriptor) throws {
        if descriptor.allowsSilentJITFallback {
            throw NoJITPolicyError.silentJITFallbackProhibited(runtimeName: descriptor.name)
        }
        let result = audit(descriptor: descriptor)
        guard result.isCompliant else {
            throw NoJITPolicyError.runtimeRejected(name: descriptor.name, violations: result.violations)
        }
    }

    /// Audits an entire list of dependencies/runtimes, returning all results.
    public func auditDependencies(_ descriptors: [RuntimeAuditDescriptor]) -> [NoJITAuditResult] {
        descriptors.map { audit(descriptor: $0) }
    }

    /// Validates a user-imported file (extension + header bytes) to ensure iDeck never accepts
    /// native executable binaries or scripts disguised as game data.
    public func validateImportedFile(fileName: String, headerBytes: Data) throws {
        let ext = URL(fileURLWithPath: fileName).pathExtension.lowercased()

        if Self.prohibitedImportExtensions.contains(ext) {
            throw NoJITPolicyError.prohibitedExecutableImport(
                fileName: fileName,
                reason: "Executable or script file type '.\(ext)' is blocked by NoJITPolicy."
            )
        }

        let prefixBytes = [UInt8](headerBytes.prefix(8))
        for magic in Self.prohibitedBinaryMagics {
            if prefixBytes.count >= magic.bytes.count && Array(prefixBytes.prefix(magic.bytes.count)) == magic.bytes {
                throw NoJITPolicyError.prohibitedExecutableImport(
                    fileName: fileName,
                    reason: "Detected prohibited native executable binary signature (\(magic.label))."
                )
            }
        }

        // Reject shell/script shebang files (`#!`)
        if prefixBytes.count >= 2 && prefixBytes[0] == 0x23 && prefixBytes[1] == 0x21 {
            throw NoJITPolicyError.prohibitedExecutableImport(
                fileName: fileName,
                reason: "Detected executable script header ('#!'). Arbitrary scripts are not allowed."
            )
        }
    }

    /// Audited list of all Apple SDK frameworks linked by Milestone 1.
    public var auditedFrameworkDependencies: [RuntimeAuditDescriptor] {
        [
            RuntimeAuditDescriptor(identifier: "apple.swiftui", name: "SwiftUI (Apple Public SDK)", executionMode: .aheadOfTimeNative),
            RuntimeAuditDescriptor(identifier: "apple.spritekit", name: "SpriteKit (Apple Public SDK)", executionMode: .aheadOfTimeNative),
            RuntimeAuditDescriptor(identifier: "apple.metal", name: "Metal & MetalKit (Apple Public SDK)", executionMode: .aheadOfTimeNative),
            RuntimeAuditDescriptor(identifier: "apple.gamecontroller", name: "GameController (Apple Public SDK)", executionMode: .aheadOfTimeNative),
            RuntimeAuditDescriptor(identifier: "apple.swiftdata", name: "SwiftData (Apple Public SDK, iOS 17+)", executionMode: .aheadOfTimeNative),
            RuntimeAuditDescriptor(identifier: "apple.cryptokit", name: "CryptoKit (Apple Public SDK)", executionMode: .aheadOfTimeNative)
        ]
    }
}
