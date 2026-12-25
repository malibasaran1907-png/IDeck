import Foundation

/// Abstraction over persistent storage for `GameRecord` items.
///
/// iOS 17+ devices use `SwiftDataGameStore` (backed by SwiftData `@Model`),
/// while iOS 16.0–16.7 devices seamlessly use `JSONGamePersistenceStore` so
/// the app maintains an iOS 16.0 deployment target without compilation issues.
@MainActor
public protocol GamePersistenceStore: AnyObject {
    var backendName: String { get }
    func fetchAllGames() throws -> [GameRecord]
    func upsert(_ record: GameRecord) throws
    func deleteGame(id: UUID) throws
}

/// Factory that resolves the optimal persistence backend for the running iOS version.
@MainActor
public enum GamePersistenceStoreFactory {
    public static func makeDefaultStore(storageManager: SandboxStorageManager) -> any GamePersistenceStore {
        #if canImport(SwiftData)
        if #available(iOS 17.0, *) {
            do {
                return try SwiftDataGameStore(storageDirectory: storageManager.metadataDirectory)
            } catch {
                // Fall back safely to sandboxed JSON persistence if SwiftData store initialization fails.
                return JSONGamePersistenceStore(storageDirectory: storageManager.metadataDirectory)
            }
        }
        #endif
        return JSONGamePersistenceStore(storageDirectory: storageManager.metadataDirectory)
    }
}

/// Sandboxed atomic JSON persistence store used on iOS 16.0–16.7 and as a resilient fallback.
@MainActor
public final class JSONGamePersistenceStore: GamePersistenceStore {
    public let backendName = "Sandboxed JSON Store (iOS 16 Compatible)"

    private let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(storageDirectory: URL, fileName: String = "games_library.json") {
        self.fileURL = storageDirectory.appendingPathComponent(fileName)
        self.encoder = JSONEncoder()
        self.encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder.dateEncodingStrategy = .iso8601
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
    }

    public func fetchAllGames() throws -> [GameRecord] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return []
        }
        let data = try Data(contentsOf: fileURL)
        return try decoder.decode([GameRecord].self, from: data)
    }

    public func upsert(_ record: GameRecord) throws {
        var records = try fetchAllGames()
        if let index = records.firstIndex(where: { $0.id == record.id }) {
            records[index] = record
        } else {
            records.append(record)
        }
        try persist(records)
    }

    public func deleteGame(id: UUID) throws {
        var records = try fetchAllGames()
        records.removeAll { $0.id == id }
        try persist(records)
    }

    private func persist(_ records: [GameRecord]) throws {
        let dir = fileURL.deletingLastPathComponent()
        if !FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        let data = try encoder.encode(records)
        try data.write(to: fileURL, options: [.atomic])
    }
}

/// In-memory persistence store used for fast, deterministic unit tests.
@MainActor
public final class InMemoryGamePersistenceStore: GamePersistenceStore {
    public let backendName = "In-Memory Test Store"
    private var storage: [UUID: GameRecord] = [:]

    public init(initialGames: [GameRecord] = []) {
        for game in initialGames {
            storage[game.id] = game
        }
    }

    public func fetchAllGames() throws -> [GameRecord] {
        Array(storage.values)
    }

    public func upsert(_ record: GameRecord) throws {
        storage[record.id] = record
    }

    public func deleteGame(id: UUID) throws {
        storage.removeValue(forKey: id)
    }
}
