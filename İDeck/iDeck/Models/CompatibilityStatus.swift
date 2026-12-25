import Foundation

/// Represents the assessed playability and runtime compatibility of a game record.
public enum CompatibilityStatus: String, Codable, CaseIterable, Hashable, Sendable {
    /// Fully playable on this device using an approved AOT or interpreter-only runtime.
    case playable = "playable"
    /// Supported by an interpreter runtime, though performance or controller mapping may be limited.
    case experimental = "experimental"
    /// Platform architecture is registered, but the interpreter core is not yet integrated (Milestone 1 placeholder).
    case runtimeNotReady = "runtime_not_ready"
    /// Incompatible with the current device capabilities or missing game assets.
    case incompatible = "incompatible"
    /// Blocked because execution would violate iDeck's mandatory No-JIT / public-API policy.
    case prohibitedByPolicy = "prohibited_by_policy"

    public var displayTitle: String {
        switch self {
        case .playable:
            return "Verified Playable"
        case .experimental:
            return "Experimental"
        case .runtimeNotReady:
            return "Runtime Placeholder"
        case .incompatible:
            return "Incompatible"
        case .prohibitedByPolicy:
            return "Blocked (No-JIT Policy)"
        }
    }

    public var shortLabel: String {
        switch self {
        case .playable:
            return "Verified"
        case .experimental:
            return "Experimental"
        case .runtimeNotReady:
            return "Not Yet Runnable"
        case .incompatible:
            return "Incompatible"
        case .prohibitedByPolicy:
            return "Blocked"
        }
    }

    public var symbolName: String {
        switch self {
        case .playable:
            return "checkmark.seal.fill"
        case .experimental:
            return "exclamationmark.triangle.fill"
        case .runtimeNotReady:
            return "clock.badge.exclamationmark.fill"
        case .incompatible:
            return "xmark.octagon.fill"
        case .prohibitedByPolicy:
            return "shield.slash.fill"
        }
    }

    public var sortPriority: Int {
        switch self {
        case .playable: return 0
        case .experimental: return 1
        case .runtimeNotReady: return 2
        case .incompatible: return 3
        case .prohibitedByPolicy: return 4
        }
    }
}

/// Detailed result returned by `CompatibilityService` when inspecting a game.
public struct CompatibilityReport: Equatable, Hashable, Sendable {
    public let status: CompatibilityStatus
    public let runtimeIdentifier: String?
    public let runtimeName: String
    public let summary: String
    public let details: [String]
    public let canLaunch: Bool

    public init(
        status: CompatibilityStatus,
        runtimeIdentifier: String?,
        runtimeName: String,
        summary: String,
        details: [String],
        canLaunch: Bool
    ) {
        self.status = status
        self.runtimeIdentifier = runtimeIdentifier
        self.runtimeName = runtimeName
        self.summary = summary
        self.details = details
        self.canLaunch = canLaunch
    }
}
