import Foundation
import Combine

/// Primary top-level sections of SteamOS-inspired Gaming Mode.
public enum GamingTab: Int, CaseIterable, Identifiable, Hashable, Sendable {
    case home = 0
    case library = 1
    case controllers = 2
    case runtimes = 3
    case settings = 4

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .home: return "Home"
        case .library: return "Library"
        case .controllers: return "Controllers"
        case .runtimes: return "Runtimes"
        case .settings: return "Settings"
        }
    }

    public var symbolName: String {
        switch self {
        case .home: return "house.fill"
        case .library: return "square.grid.2x2.fill"
        case .controllers: return "gamecontroller.fill"
        case .runtimes: return "cpu.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

/// Manages iOS 16+ controller-friendly focus state across Gaming Mode tabs,
/// game cover cards, and modal detail views.
///
/// Built explicitly as a SwiftUI-independent coordinator so full D-pad / analog stick
/// focus navigation works smoothly on iOS 16.0+ (where SwiftUI's `.focusable` is unavailable)
/// while remaining 100% touch-friendly when no controller is paired.
@MainActor
public final class GamingFocusCoordinator: ObservableObject {
    @Published public var selectedTab: GamingTab = .home
    @Published public var focusedGameID: UUID?
    @Published public var selectedGameForDetails: GameRecord?
    @Published public var isPresentingImportPicker: Bool = false

    private var cancellables: Set<AnyCancellable> = []
    private var navigableGameIDsProvider: () -> [UUID] = { [] }
    private var openGameHandler: (UUID) -> Void = { _ in }
    private var toggleFavoriteHandler: (UUID) -> Void = { _ in }

    public init(controllerService: ControllerService) {
        controllerService.navigationEvents
            .sink { [weak self] event in
                self?.handle(event)
            }
            .store(in: &cancellables)
    }

    public func configureNavigationCallbacks(
        gameIDsProvider: @escaping () -> [UUID],
        onOpenGame: @escaping (UUID) -> Void,
        onToggleFavorite: @escaping (UUID) -> Void
    ) {
        self.navigableGameIDsProvider = gameIDsProvider
        self.openGameHandler = onOpenGame
        self.toggleFavoriteHandler = onToggleFavorite
    }

    public func ensureValidFocus(within ids: [UUID]) {
        guard !ids.isEmpty else {
            focusedGameID = nil
            return
        }
        if let current = focusedGameID, ids.contains(current) {
            return
        }
        focusedGameID = ids.first
    }

    public func handle(_ event: GamingNavigationEvent) {
        switch event {
        case .previousTab:
            guard selectedGameForDetails == nil else { return }
            let all = GamingTab.allCases
            let prevIndex = (selectedTab.rawValue - 1 + all.count) % all.count
            selectedTab = all[prevIndex]

        case .nextTab:
            guard selectedGameForDetails == nil else { return }
            let all = GamingTab.allCases
            let nextIndex = (selectedTab.rawValue + 1) % all.count
            selectedTab = all[nextIndex]

        case .moveLeft, .moveUp:
            guard selectedGameForDetails == nil, selectedTab == .home || selectedTab == .library else { return }
            moveFocus(offset: -1)

        case .moveRight, .moveDown:
            guard selectedGameForDetails == nil, selectedTab == .home || selectedTab == .library else { return }
            moveFocus(offset: 1)

        case .confirm:
            if selectedGameForDetails == nil,
               selectedTab == .home || selectedTab == .library,
               let id = focusedGameID {
                openGameHandler(id)
            }

        case .back:
            if selectedGameForDetails != nil {
                selectedGameForDetails = nil
            } else if selectedTab != .home {
                selectedTab = .home
            }

        case .favoriteToggle:
            if let detail = selectedGameForDetails {
                toggleFavoriteHandler(detail.id)
            } else if let id = focusedGameID {
                toggleFavoriteHandler(id)
            }

        case .secondaryAction:
            if selectedTab == .library && selectedGameForDetails == nil {
                isPresentingImportPicker = true
            }

        case .menu:
            break
        }
    }

    private func moveFocus(offset: Int) {
        let ids = navigableGameIDsProvider()
        guard !ids.isEmpty else {
            focusedGameID = nil
            return
        }
        guard let current = focusedGameID, let index = ids.firstIndex(of: current) else {
            focusedGameID = ids.first
            return
        }
        let nextIndex = (index + offset + ids.count) % ids.count
        focusedGameID = ids[nextIndex]
    }
}
