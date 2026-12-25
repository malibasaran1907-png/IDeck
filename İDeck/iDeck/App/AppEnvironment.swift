import Foundation
import Combine

/// Root dependency container uniting all iDeck Milestone 1 services and user settings.
///
/// Forwards `objectWillChange` from child `ObservableObject` services so SwiftUI views
/// holding `@EnvironmentObject var env: AppEnvironment` update cleanly on every state change.
@MainActor
public final class AppEnvironment: ObservableObject {
    @Published public var settings: AppSettings

    public let noJITPolicy: NoJITPolicy
    public let storageManager: SandboxStorageManager
    public let artworkCache: ArtworkCacheService
    public let performanceService: PerformanceService
    public let benchmarkService: InterpreterBenchmarkService
    public let runtimeRegistry: RuntimeRegistry
    public let saveStateService: SaveStateService
    public let libraryService: GameLibraryService
    public let importService: GameImportService
    public let compatibilityService: CompatibilityService
    public let sessionManager: GameSessionManager
    public let controllerService: ControllerService
    public let focusCoordinator: GamingFocusCoordinator

    private let settingsKey = "com.ideck.appSettings.v1"
    private var cancellables: Set<AnyCancellable> = []

    public init(
        storageManager: SandboxStorageManager? = nil,
        persistenceStore: (any GamePersistenceStore)? = nil
    ) {
        let loadedSettings = Self.loadSettings(key: "com.ideck.appSettings.v1")
        self.settings = loadedSettings

        let resolvedStorage = storageManager ?? SandboxStorageManager()
        let resolvedPolicy = NoJITPolicy.shared
        let resolvedArtwork = ArtworkCacheService(storageManager: resolvedStorage)
        let resolvedPerf = PerformanceService(artworkCache: resolvedArtwork)
        resolvedPerf.applyUserGraphicsPreset(loadedSettings.graphicsPreset)
        let resolvedBenchmark = InterpreterBenchmarkService(
            storageManager: resolvedStorage,
            performanceService: resolvedPerf,
            policy: resolvedPolicy
        )

        let resolvedRegistry = RuntimeRegistry(policy: resolvedPolicy)
        resolvedRegistry.registerDefaultRuntimes()

        let resolvedSaves = SaveStateService(storageManager: resolvedStorage)
        let resolvedStore = persistenceStore ?? GamePersistenceStoreFactory.makeDefaultStore(storageManager: resolvedStorage)
        let resolvedLibrary = GameLibraryService(
            store: resolvedStore,
            storageManager: resolvedStorage,
            saveStateService: resolvedSaves
        )
        let resolvedImporter = GameImportService(
            storageManager: resolvedStorage,
            libraryService: resolvedLibrary,
            runtimeRegistry: resolvedRegistry,
            policy: resolvedPolicy
        )
        let resolvedCompatibility = CompatibilityService(
            runtimeRegistry: resolvedRegistry,
            policy: resolvedPolicy,
            storageManager: resolvedStorage,
            performanceService: resolvedPerf
        )
        let resolvedSession = GameSessionManager(
            runtimeRegistry: resolvedRegistry,
            compatibilityService: resolvedCompatibility,
            libraryService: resolvedLibrary,
            storageManager: resolvedStorage,
            performanceService: resolvedPerf,
            policy: resolvedPolicy
        )
        let resolvedControllers = ControllerService()
        let resolvedFocus = GamingFocusCoordinator(controllerService: resolvedControllers)

        self.noJITPolicy = resolvedPolicy
        self.storageManager = resolvedStorage
        self.artworkCache = resolvedArtwork
        self.performanceService = resolvedPerf
        self.benchmarkService = resolvedBenchmark
        self.runtimeRegistry = resolvedRegistry
        self.saveStateService = resolvedSaves
        self.libraryService = resolvedLibrary
        self.importService = resolvedImporter
        self.compatibilityService = resolvedCompatibility
        self.sessionManager = resolvedSession
        self.controllerService = resolvedControllers
        self.focusCoordinator = resolvedFocus

        configureFocusCallbacks()
        forwardChildChanges()
    }

    public func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        var copy = settings
        mutate(&copy)
        settings = copy
        performanceService.applyUserGraphicsPreset(copy.graphicsPreset)
        persistSettings(copy)
    }

    private func configureFocusCallbacks() {
        focusCoordinator.configureNavigationCallbacks(
            gameIDsProvider: { [weak self] in
                self?.libraryService.games.map(\.id) ?? []
            },
            onOpenGame: { [weak self] gameID in
                guard let self, let record = self.libraryService.game(for: gameID) else { return }
                self.focusCoordinator.selectedGameForDetails = record
            },
            onToggleFavorite: { [weak self] gameID in
                self?.libraryService.toggleFavorite(for: gameID)
            }
        )
    }

    private func forwardChildChanges() {
        let publishers: [AnyPublisher<Void, Never>] = [
            libraryService.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            importService.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            runtimeRegistry.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            saveStateService.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            sessionManager.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            controllerService.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            focusCoordinator.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            performanceService.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            benchmarkService.objectWillChange.map { _ in () }.eraseToAnyPublisher()
        ]

        for publisher in publishers {
            publisher
                .sink { [weak self] _ in
                    self?.objectWillChange.send()
                }
                .store(in: &cancellables)
        }
    }

    private func persistSettings(_ value: AppSettings) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: settingsKey)
        }
    }

    private static func loadSettings(key: String) -> AppSettings {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return decoded
    }
}
