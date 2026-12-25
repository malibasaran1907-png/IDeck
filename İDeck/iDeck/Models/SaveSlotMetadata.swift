import Foundation

/// Metadata describing a persisted save slot inside the sandboxed Saves directory.
public struct SaveSlotMetadata: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: UUID
    public let gameID: UUID
    public var slotIndex: Int
    public var label: String
    public var updatedAt: Date
    public var sizeBytes: Int64
    public var summaryText: String
    public var runtimeIdentifier: String

    public init(
        id: UUID = UUID(),
        gameID: UUID,
        slotIndex: Int,
        label: String,
        updatedAt: Date = Date(),
        sizeBytes: Int64 = 0,
        summaryText: String = "",
        runtimeIdentifier: String
    ) {
        self.id = id
        self.gameID = gameID
        self.slotIndex = slotIndex
        self.label = label
        self.updatedAt = updatedAt
        self.sizeBytes = sizeBytes
        self.summaryText = summaryText
        self.runtimeIdentifier = runtimeIdentifier
    }

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

/// Codable save payload used by the bundled `iDeck Demo` native game.
public struct DemoSavePayload: Codable, Equatable, Sendable {
    public var highScore: Int
    public var lastScore: Int
    public var shardsCollectedTotal: Int
    public var currentWave: Int
    public var savedAt: Date

    public init(
        highScore: Int = 0,
        lastScore: Int = 0,
        shardsCollectedTotal: Int = 0,
        currentWave: Int = 1,
        savedAt: Date = Date()
    ) {
        self.highScore = highScore
        self.lastScore = lastScore
        self.shardsCollectedTotal = shardsCollectedTotal
        self.currentWave = currentWave
        self.savedAt = savedAt
    }
}
