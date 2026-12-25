import Foundation

#if canImport(SwiftData)
import SwiftData

/// SwiftData persistence entity representing a game in the user's library (iOS 17.0+).
@available(iOS 17.0, *)
@Model
public final class PersistentGameEntity {
    @Attribute(.unique) public var id: UUID
    public var title: String
    public var subtitle: String
    public var summary: String
    public var platformRawValue: String
    public var runtimeIdentifier: String
    public var compatibilityStatusRawValue: String
    public var isFavorite: Bool
    public var isInstalled: Bool
    public var isBuiltInDemo: Bool
    public var isRecommended: Bool
    public var relativeFilePath: String?
    public var originalFileName: String?
    public var fileSizeBytes: Int64
    public var fileSHA256: String?
    public var coverArtworkFileName: String?
    public var artworkAccentHex: String
    public var artworkSecondaryHex: String
    public var dateAdded: Date
    public var lastPlayedAt: Date?
    public var playTimeSeconds: Double
    public var launchCount: Int

    public init(from record: GameRecord) {
        self.id = record.id
        self.title = record.title
        self.subtitle = record.subtitle
        self.summary = record.summary
        self.platformRawValue = record.platform.rawValue
        self.runtimeIdentifier = record.runtimeIdentifier
        self.compatibilityStatusRawValue = record.compatibilityStatus.rawValue
        self.isFavorite = record.isFavorite
        self.isInstalled = record.isInstalled
        self.isBuiltInDemo = record.isBuiltInDemo
        self.isRecommended = record.isRecommended
        self.relativeFilePath = record.relativeFilePath
        self.originalFileName = record.originalFileName
        self.fileSizeBytes = record.fileSizeBytes
        self.fileSHA256 = record.fileSHA256
        self.coverArtworkFileName = record.coverArtworkFileName
        self.artworkAccentHex = record.artworkAccentHex
        self.artworkSecondaryHex = record.artworkSecondaryHex
        self.dateAdded = record.dateAdded
        self.lastPlayedAt = record.lastPlayedAt
        self.playTimeSeconds = record.playTimeSeconds
        self.launchCount = record.launchCount
    }

    public func update(from record: GameRecord) {
        self.title = record.title
        self.subtitle = record.subtitle
        self.summary = record.summary
        self.platformRawValue = record.platform.rawValue
        self.runtimeIdentifier = record.runtimeIdentifier
        self.compatibilityStatusRawValue = record.compatibilityStatus.rawValue
        self.isFavorite = record.isFavorite
        self.isInstalled = record.isInstalled
        self.isBuiltInDemo = record.isBuiltInDemo
        self.isRecommended = record.isRecommended
        self.relativeFilePath = record.relativeFilePath
        self.originalFileName = record.originalFileName
        self.fileSizeBytes = record.fileSizeBytes
        self.fileSHA256 = record.fileSHA256
        self.coverArtworkFileName = record.coverArtworkFileName
        self.artworkAccentHex = record.artworkAccentHex
        self.artworkSecondaryHex = record.artworkSecondaryHex
        self.dateAdded = record.dateAdded
        self.lastPlayedAt = record.lastPlayedAt
        self.playTimeSeconds = record.playTimeSeconds
        self.launchCount = record.launchCount
    }

    public func toDomainRecord() -> GameRecord {
        GameRecord(
            id: id,
            title: title,
            subtitle: subtitle,
            summary: summary,
            platform: GamePlatform(rawValue: platformRawValue) ?? .nativeIOS,
            runtimeIdentifier: runtimeIdentifier,
            compatibilityStatus: CompatibilityStatus(rawValue: compatibilityStatusRawValue) ?? .runtimeNotReady,
            isFavorite: isFavorite,
            isInstalled: isInstalled,
            isBuiltInDemo: isBuiltInDemo,
            isRecommended: isRecommended,
            relativeFilePath: relativeFilePath,
            originalFileName: originalFileName,
            fileSizeBytes: fileSizeBytes,
            fileSHA256: fileSHA256,
            coverArtworkFileName: coverArtworkFileName,
            artworkAccentHex: artworkAccentHex,
            artworkSecondaryHex: artworkSecondaryHex,
            dateAdded: dateAdded,
            lastPlayedAt: lastPlayedAt,
            playTimeSeconds: playTimeSeconds,
            launchCount: launchCount
        )
    }
}

/// Primary persistence backend on iOS 17.0+ using Apple's SwiftData framework.
@available(iOS 17.0, *)
@MainActor
public final class SwiftDataGameStore: GamePersistenceStore {
    public let backendName = "SwiftData (SQLite Sandboxed)"

    private let container: ModelContainer
    private let context: ModelContext

    public init(storageDirectory: URL, inMemory: Bool = false) throws {
        let schema = Schema([PersistentGameEntity.self])
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        } else {
            let storeURL = storageDirectory.appendingPathComponent("iDeckLibrary.store")
            configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        }
        self.container = try ModelContainer(for: schema, configurations: [configuration])
        self.context = ModelContext(container)
    }

    public func fetchAllGames() throws -> [GameRecord] {
        let descriptor = FetchDescriptor<PersistentGameEntity>(
            sortBy: [SortDescriptor(\.dateAdded, order: .reverse)]
        )
        let entities = try context.fetch(descriptor)
        return entities.map { $0.toDomainRecord() }
    }

    public func upsert(_ record: GameRecord) throws {
        let targetID = record.id
        let descriptor = FetchDescriptor<PersistentGameEntity>(
            predicate: #Predicate { $0.id == targetID }
        )
        if let existing = try context.fetch(descriptor).first {
            existing.update(from: record)
        } else {
            let entity = PersistentGameEntity(from: record)
            context.insert(entity)
        }
        try context.save()
    }

    public func deleteGame(id: UUID) throws {
        let targetID = id
        let descriptor = FetchDescriptor<PersistentGameEntity>(
            predicate: #Predicate { $0.id == targetID }
        )
        let matches = try context.fetch(descriptor)
        for entity in matches {
            context.delete(entity)
        }
        try context.save()
    }
}
#endif
