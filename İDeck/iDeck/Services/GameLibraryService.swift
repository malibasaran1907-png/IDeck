import Foundation
import Combine

/// Manages the user's local game catalog, persistence synchronization, filtering,
/// sorting, favorites, play-time metrics, and seeding of the built-in `iDeck Demo`.
@MainActor
public final class GameLibraryService: ObservableObject {
    @Published public private(set) var games: [GameRecord] = []
    @Published public private(set) var lastErrorMessage: String?

    public let persistenceBackendName: String

    private let store: any GamePersistenceStore
    private let storageManager: SandboxStorageManager
    private let saveStateService: SaveStateService

    public init(
        store: any GamePersistenceStore,
        storageManager: SandboxStorageManager,
        saveStateService: SaveStateService
    ) {
        self.store = store
        self.storageManager = storageManager
        self.saveStateService = saveStateService
        self.persistenceBackendName = store.backendName
        loadLibrary()
    }

    public func loadLibrary() {
        do {
            var loaded = try store.fetchAllGames()
            // Ensure the bundled AOT-compiled native demo is always present (never copyrighted assets).
            if !loaded.contains(where: { $0.id == GameRecord.builtInDemoID }) {
                let demo = GameRecord.makeBuiltInDemoRecord()
                try store.upsert(demo)
                loaded.insert(demo, at: 0)
            }
            games = loaded.sorted { $0.dateAdded > $1.dateAdded }
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = "Failed to load game library: \(error.localizedDescription)"
            if games.isEmpty {
                games = [GameRecord.makeBuiltInDemoRecord()]
            }
        }
    }

    public func addOrUpdate(_ record: GameRecord) throws {
        try store.upsert(record)
        if let idx = games.firstIndex(where: { $0.id == record.id }) {
            games[idx] = record
        } else {
            games.insert(record, at: 0)
        }
    }

    public func toggleFavorite(for gameID: UUID) {
        guard var game = games.first(where: { $0.id == gameID }) else { return }
        game.isFavorite.toggle()
        try? addOrUpdate(game)
    }

    public func recordSessionCompleted(for gameID: UUID, durationSeconds: TimeInterval, playedAt: Date = Date()) {
        guard var game = games.first(where: { $0.id == gameID }) else { return }
        game.lastPlayedAt = playedAt
        game.playTimeSeconds += max(0, durationSeconds)
        game.launchCount += 1
        try? addOrUpdate(game)
    }

    public func removeGame(id: UUID) throws {
        guard let game = games.first(where: { $0.id == id }) else { return }
        // Built-in demo cannot be permanently uninstalled in Milestone 1 so users always have a testable native game.
        guard !game.isBuiltInDemo else { return }

        try store.deleteGame(id: id)
        try? storageManager.removeGameDirectory(for: id)
        try? saveStateService.deleteAllSaves(for: id)
        games.removeAll { $0.id == id }
    }

    public func game(for id: UUID) -> GameRecord? {
        games.first { $0.id == id }
    }

    // MARK: - Home Collections

    public var recentlyPlayedGames: [GameRecord] {
        games
            .filter { $0.lastPlayedAt != nil }
            .sorted { ($0.lastPlayedAt ?? .distantPast) > ($1.lastPlayedAt ?? .distantPast) }
    }

    public var favoriteGames: [GameRecord] {
        games
            .filter { $0.isFavorite }
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    public var installedGames: [GameRecord] {
        games
            .filter { $0.isInstalled }
            .sorted { $0.dateAdded > $1.dateAdded }
    }

    public var recommendedLocalGames: [GameRecord] {
        let curated = games.filter { $0.isRecommended || $0.compatibilityStatus == .playable }
        return curated.isEmpty ? games : curated
    }

    // MARK: - Library Filtering & Sorting

    public func filteredGames(
        searchQuery: String,
        platform: GamePlatform?,
        favoritesOnly: Bool,
        sortOrder: LibrarySortOrder
    ) -> [GameRecord] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)

        let filtered = games.filter { game in
            if let platform, game.platform != platform {
                return false
            }
            if favoritesOnly && !game.isFavorite {
                return false
            }
            if !trimmed.isEmpty {
                let matchesTitle = game.title.localizedCaseInsensitiveContains(trimmed)
                let matchesSubtitle = game.subtitle.localizedCaseInsensitiveContains(trimmed)
                let matchesPlatform = game.platform.displayName.localizedCaseInsensitiveContains(trimmed)
                if !(matchesTitle || matchesSubtitle || matchesPlatform) {
                    return false
                }
            }
            return true
        }

        switch sortOrder {
        case .recentlyPlayed:
            return filtered.sorted { lhs, rhs in
                let lDate = lhs.lastPlayedAt ?? .distantPast
                let rDate = rhs.lastPlayedAt ?? .distantPast
                if lDate != rDate { return lDate > rDate }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
        case .titleAscending:
            return filtered.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .dateAdded:
            return filtered.sorted { $0.dateAdded > $1.dateAdded }
        case .playTime:
            return filtered.sorted { lhs, rhs in
                if lhs.playTimeSeconds != rhs.playTimeSeconds {
                    return lhs.playTimeSeconds > rhs.playTimeSeconds
                }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
        case .compatibility:
            return filtered.sorted { lhs, rhs in
                if lhs.compatibilityStatus.sortPriority != rhs.compatibilityStatus.sortPriority {
                    return lhs.compatibilityStatus.sortPriority < rhs.compatibilityStatus.sortPriority
                }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
        }
    }
}
