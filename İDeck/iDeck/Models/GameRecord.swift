import Foundation

/// Canonical domain model for a game entry stored in the iDeck library.
///
/// Decoupled from persistence frameworks so `SwiftData` (iOS 17+) and the
/// iOS 16 sandboxed JSON store share one clean, thread-safe value type.
public struct GameRecord: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var subtitle: String
    public var summary: String
    public var platform: GamePlatform
    public var runtimeIdentifier: String
    public var compatibilityStatus: CompatibilityStatus
    public var isFavorite: Bool
    public var isInstalled: Bool
    public var isBuiltInDemo: Bool
    public var isRecommended: Bool

    /// Path relative to the app's sandboxed Documents/Games directory (nil for built-in AOT demos).
    public var relativeFilePath: String?
    public var originalFileName: String?
    public var fileSizeBytes: Int64
    public var fileSHA256: String?

    /// Optional custom cover artwork filename stored in the artwork cache directory.
    public var coverArtworkFileName: String?
    /// Hex color pair used to render procedural cover artwork when no user image is assigned.
    public var artworkAccentHex: String
    public var artworkSecondaryHex: String

    public var dateAdded: Date
    public var lastPlayedAt: Date?
    public var playTimeSeconds: TimeInterval
    public var launchCount: Int

    public init(
        id: UUID = UUID(),
        title: String,
        subtitle: String = "",
        summary: String = "",
        platform: GamePlatform,
        runtimeIdentifier: String,
        compatibilityStatus: CompatibilityStatus,
        isFavorite: Bool = false,
        isInstalled: Bool = true,
        isBuiltInDemo: Bool = false,
        isRecommended: Bool = false,
        relativeFilePath: String? = nil,
        originalFileName: String? = nil,
        fileSizeBytes: Int64 = 0,
        fileSHA256: String? = nil,
        coverArtworkFileName: String? = nil,
        artworkAccentHex: String = "#1A9FFF",
        artworkSecondaryHex: String = "#0F2942",
        dateAdded: Date = Date(),
        lastPlayedAt: Date? = nil,
        playTimeSeconds: TimeInterval = 0,
        launchCount: Int = 0
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.summary = summary
        self.platform = platform
        self.runtimeIdentifier = runtimeIdentifier
        self.compatibilityStatus = compatibilityStatus
        self.isFavorite = isFavorite
        self.isInstalled = isInstalled
        self.isBuiltInDemo = isBuiltInDemo
        self.isRecommended = isRecommended
        self.relativeFilePath = relativeFilePath
        self.originalFileName = originalFileName
        self.fileSizeBytes = fileSizeBytes
        self.fileSHA256 = fileSHA256
        self.coverArtworkFileName = coverArtworkFileName
        self.artworkAccentHex = artworkAccentHex
        self.artworkSecondaryHex = artworkSecondaryHex
        self.dateAdded = dateAdded
        self.lastPlayedAt = lastPlayedAt
        self.playTimeSeconds = playTimeSeconds
        self.launchCount = launchCount
    }

    public var formattedPlayTime: String {
        let totalMinutes = Int(playTimeSeconds / 60)
        if totalMinutes < 1 {
            return playTimeSeconds > 0 ? "< 1 min" : "Not played"
        }
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }

    public var formattedFileSize: String {
        if isBuiltInDemo && fileSizeBytes == 0 {
            return "Bundled (Native AOT)"
        }
        return ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file)
    }

    /// Deterministic identifier for the bundled `iDeck Demo` native demonstration game.
    public static let builtInDemoID = UUID(uuidString: "A1D3C400-0001-4000-8000-000000000001")!

    /// Factory for the bundled, AOT-compiled native demonstration game.
    public static func makeBuiltInDemoRecord(now: Date = Date()) -> GameRecord {
        GameRecord(
            id: builtInDemoID,
            title: "iDeck Demo",
            subtitle: "Native 2D Platformer Showcase",
            summary: "An original, ahead-of-time compiled 2D SpriteKit game crafted for iDeck Milestone 1. Leap across neon platforms, collect data shards, and test seamless controller and touch input — 100% local and strictly JIT-free.",
            platform: .nativeIOS,
            runtimeIdentifier: "com.ideck.runtime.native",
            compatibilityStatus: .playable,
            isFavorite: true,
            isInstalled: true,
            isBuiltInDemo: true,
            isRecommended: true,
            relativeFilePath: nil,
            originalFileName: "iDeckDemo.native",
            fileSizeBytes: 0,
            fileSHA256: nil,
            coverArtworkFileName: nil,
            artworkAccentHex: "#00D4FF",
            artworkSecondaryHex: "#1E1B4B",
            dateAdded: now,
            lastPlayedAt: nil,
            playTimeSeconds: 0,
            launchCount: 0
        )
    }
}

/// Sorting options available in the Library screen.
public enum LibrarySortOrder: String, CaseIterable, Identifiable, Sendable {
    case recentlyPlayed = "Recently Played"
    case titleAscending = "Title (A–Z)"
    case dateAdded = "Recently Added"
    case playTime = "Most Played"
    case compatibility = "Compatibility"

    public var id: String { rawValue }
}
