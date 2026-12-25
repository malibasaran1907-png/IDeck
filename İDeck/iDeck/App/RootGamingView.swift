import SwiftUI

/// Universal Apple Gaming Mode shell supporting both:
/// - **Compact iPhone Gaming Mode** (`NavigationStack`, e.g., iPhone 13 & compact Split View)
/// - **Full-Screen iPad Gaming Mode** (`NavigationSplitView` with collapsible sidebar, e.g., iPad Air M5)
public struct RootGamingView: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var importFeedbackBanner: String?
    @State private var compactPath: [UUID] = []
    @State private var regularDetailPath: [UUID] = []
    @State private var splitViewVisibility: NavigationSplitViewVisibility = .all

    public init() {}

    private var palette: iDeckThemePalette {
        iDeckThemePalette.palette(for: env.settings.theme)
    }

    private var resolvedDynamicTypeSize: DynamicTypeSize {
        switch env.settings.interfaceScale {
        case .compact: return .small
        case .standard: return .medium
        case .large: return .xLarge
        case .extraLarge: return .xxLarge
        }
    }

    public var body: some View {
        GeometryReader { proxy in
            let layout = AdaptiveLayoutMetrics(
                horizontalSizeClass: horizontalSizeClass,
                viewportSize: proxy.size
            )

            Group {
                if layout.mode.usesNavigationSplitView {
                    regularPadSplitExperience(layout: layout)
                } else {
                    compactPhoneStackExperience(layout: layout)
                }
            }
            .environment(\.adaptiveLayout, layout)
        }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(resolvedDynamicTypeSize)
        .onChange(of: env.focusCoordinator.selectedGameForDetails?.id) { newID in
            syncSelectionToNavigationPaths(newID)
        }
        .onChange(of: compactPath) { newPath in
            if newPath.isEmpty && env.focusCoordinator.selectedGameForDetails != nil {
                env.focusCoordinator.selectedGameForDetails = nil
            }
        }
        .onChange(of: regularDetailPath) { newPath in
            if newPath.isEmpty && env.focusCoordinator.selectedGameForDetails != nil {
                env.focusCoordinator.selectedGameForDetails = nil
            }
        }
        .fullScreenCover(item: Binding(
            get: { env.sessionManager.activeSession },
            set: { newValue in
                if newValue == nil {
                    Task { await env.sessionManager.stopActiveSession() }
                }
            }
        )) { session in
            GameSessionContainerView(session: session) {
                Task { await env.sessionManager.stopActiveSession() }
            }
            .environmentObject(env)
        }
        #if canImport(UIKit)
        .sheet(isPresented: Binding(
            get: { env.focusCoordinator.isPresentingImportPicker },
            set: { env.focusCoordinator.isPresentingImportPicker = $0 }
        )) {
            DocumentPickerView(
                onPickURLs: { urls in
                    env.focusCoordinator.isPresentingImportPicker = false
                    guard let first = urls.first else { return }
                    Task {
                        do {
                            let imported = try await env.importService.importGame(from: first)
                            importFeedbackBanner = "Imported '\(imported.title)' (\(imported.platform.displayName))"
                            env.focusCoordinator.selectedTab = .library
                            env.focusCoordinator.focusedGameID = imported.id
                        } catch {
                            env.focusCoordinator.selectedTab = .library
                        }
                    }
                },
                onCancel: {
                    env.focusCoordinator.isPresentingImportPicker = false
                }
            )
        }
        #endif
    }

    // MARK: - Compact iPhone Gaming Mode (NavigationStack)

    private func compactPhoneStackExperience(layout: AdaptiveLayoutMetrics) -> some View {
        NavigationStack(path: $compactPath) {
            ZStack {
                ambientBackdrop

                VStack(spacing: 0) {
                    compactTopHeader(isLandscape: layout.isLandscape)
                    importFeedbackStrip

                    activeTabContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if env.settings.showControllerHints && layout.isLandscape {
                        ControllerHUDHintBar(
                            controllerService: env.controllerService,
                            selectedTab: env.focusCoordinator.selectedTab,
                            palette: palette
                        )
                    }

                    compactBottomTabBar
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { gameID in
                GameDetailView(gameID: gameID) {
                    compactPath.removeAll()
                    env.focusCoordinator.selectedGameForDetails = nil
                }
                .environmentObject(env)
                .toolbar(.hidden, for: .navigationBar)
            }
        }
    }

    private func compactTopHeader(isLandscape: Bool) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 7) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(palette.accent)
                        .frame(width: 26, height: 26)
                    Image(systemName: "dpad.fill")
                        .font(.system(size: 13, weight: .black))
                        .foregroundColor(palette.background)
                }

                VStack(alignment: .leading, spacing: 0) {
                    Text("iDeck")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .foregroundColor(palette.textPrimary)
                    Text(env.focusCoordinator.selectedTab.title.uppercased())
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(palette.accent)
                }
            }

            Spacer()

            HStack(spacing: 7) {
                if env.controllerService.hasConnectedController {
                    Image(systemName: "gamecontroller.fill")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.green)
                        .padding(6)
                        .background(Circle().fill(Color.green.opacity(0.16)))
                }

                if isLandscape {
                    Label("NO-JIT", systemImage: "checkmark.shield.fill")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(.green)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.green.opacity(0.14)))
                }

                Button {
                    env.focusCoordinator.isPresentingImportPicker = true
                } label: {
                    Image(systemName: "folder.badge.plus")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(palette.textPrimary)
                        .padding(7)
                        .background(Circle().fill(palette.elevatedSurface))
                }
                .accessibilityLabel("Import Game File")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(palette.surface.opacity(0.94))
        .overlay(
            Rectangle().frame(height: 1).foregroundColor(palette.borderSubtle),
            alignment: .bottom
        )
    }

    private var compactBottomTabBar: some View {
        HStack(spacing: 4) {
            ForEach(GamingTab.allCases) { tab in
                let isSelected = env.focusCoordinator.selectedTab == tab
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        env.focusCoordinator.selectedTab = tab
                        compactPath.removeAll()
                        env.focusCoordinator.selectedGameForDetails = nil
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.symbolName)
                            .font(.system(size: 16, weight: .bold))
                        Text(tab.title)
                            .font(.system(size: 10, weight: .bold))
                            .lineLimit(1)
                    }
                    .foregroundColor(isSelected ? palette.accent : palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(isSelected ? palette.accent.opacity(0.15) : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(palette.surface.opacity(0.96))
        .overlay(
            Rectangle().frame(height: 1).foregroundColor(palette.borderSubtle),
            alignment: .top
        )
    }

    // MARK: - Full-Screen iPad Gaming Mode (NavigationSplitView)

    private func regularPadSplitExperience(layout: AdaptiveLayoutMetrics) -> some View {
        NavigationSplitView(columnVisibility: $splitViewVisibility) {
            padSidebar
                .navigationSplitViewColumnWidth(min: 230, ideal: 260, max: 300)
                .toolbar(.hidden, for: .navigationBar)
        } detail: {
            NavigationStack(path: $regularDetailPath) {
                ZStack {
                    ambientBackdrop

                    VStack(spacing: 0) {
                        padDetailHeader(layout: layout)
                        importFeedbackStrip

                        activeTabContent
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        if env.settings.showControllerHints {
                            ControllerHUDHintBar(
                                controllerService: env.controllerService,
                                selectedTab: env.focusCoordinator.selectedTab,
                                palette: palette
                            )
                        }
                    }
                }
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: UUID.self) { gameID in
                    GameDetailView(gameID: gameID) {
                        regularDetailPath.removeAll()
                        env.focusCoordinator.selectedGameForDetails = nil
                    }
                    .environmentObject(env)
                    .toolbar(.hidden, for: .navigationBar)
                }
            }
        }
        .navigationSplitViewStyle(.balanced)
    }

    private var padSidebar: some View {
        ZStack {
            palette.surface.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 18) {
                // Brand header
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(palette.accent)
                            .frame(width: 36, height: 36)
                        Image(systemName: "dpad.fill")
                            .font(.system(size: 18, weight: .black))
                            .foregroundColor(palette.background)
                    }

                    VStack(alignment: .leading, spacing: 1) {
                        Text("iDeck")
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .foregroundColor(palette.textPrimary)
                        Text("FULL-SCREEN GAMING MODE")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundColor(palette.accent)
                    }
                }
                .padding(.top, 8)

                // Navigation items
                VStack(spacing: 6) {
                    ForEach(GamingTab.allCases) { tab in
                        let isSelected = env.focusCoordinator.selectedTab == tab
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) {
                                env.focusCoordinator.selectedTab = tab
                                regularDetailPath.removeAll()
                                env.focusCoordinator.selectedGameForDetails = nil
                            }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: tab.symbolName)
                                    .font(.subheadline.weight(.bold))
                                    .frame(width: 22)
                                Text(tab.title)
                                    .font(.subheadline.weight(.bold))
                                Spacer()
                                if tab == .library {
                                    Text("\(env.libraryService.games.count)")
                                        .font(.caption2.monospaced().weight(.bold))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(isSelected ? palette.background.opacity(0.22) : palette.elevatedSurface))
                                }
                            }
                            .foregroundColor(isSelected ? palette.background : palette.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(isSelected ? palette.accent : Color.clear)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Divider().background(palette.borderSubtle)

                Button {
                    env.focusCoordinator.isPresentingImportPicker = true
                } label: {
                    Label("Import Game File", systemImage: "folder.badge.plus")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(palette.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(RoundedRectangle(cornerRadius: 12).fill(palette.elevatedSurface))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.borderSubtle, lineWidth: 1))
                }
                .buttonStyle(.plain)

                Spacer()

                // Local device & No-JIT telemetry card
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.shield.fill")
                            .foregroundColor(.green)
                        Text("NO-JIT ENFORCED")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(.green)
                    }

                    Text(env.performanceService.telemetry.capabilityTier.rawValue)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(palette.textPrimary)
                        .lineLimit(2)

                    Text("Local Independent Saves • \(env.controllerService.hasConnectedController ? "Controller Ready" : "Touch Ready")")
                        .font(.caption2)
                        .foregroundColor(palette.textSecondary)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14).fill(palette.elevatedSurface.opacity(0.9)))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(palette.borderSubtle, lineWidth: 1))
            }
            .padding(16)
        }
    }

    private func padDetailHeader(layout: AdaptiveLayoutMetrics) -> some View {
        let isSidebarHidden = splitViewVisibility == .detailOnly

        return HStack(spacing: 14) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    splitViewVisibility = isSidebarHidden ? .all : .detailOnly
                }
            } label: {
                Label(
                    isSidebarHidden ? "Show Sidebar" : "Full-Screen Canvas",
                    systemImage: isSidebarHidden ? "sidebar.left" : "arrow.up.left.and.arrow.down.right"
                )
                .font(.caption.weight(.bold))
                .foregroundColor(palette.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(palette.elevatedSurface))
                .overlay(Capsule().stroke(palette.borderSubtle, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Text(env.focusCoordinator.selectedTab.title)
                .font(.title3.weight(.black))
                .foregroundColor(palette.textPrimary)

            Spacer()

            HStack(spacing: 10) {
                Label(
                    env.performanceService.telemetry.formFactor.rawValue,
                    systemImage: env.performanceService.telemetry.formFactor == .iPad ? "ipad.landscape" : "iphone"
                )
                .font(.caption2.weight(.bold))
                .foregroundColor(palette.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Capsule().fill(palette.elevatedSurface))

                Label("NO-JIT", systemImage: "checkmark.shield.fill")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(.green)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.green.opacity(0.14)))
            }
        }
        .padding(.horizontal, layout.contentHorizontalPadding)
        .padding(.vertical, 12)
        .background(palette.surface.opacity(0.88))
        .overlay(
            Rectangle().frame(height: 1).foregroundColor(palette.borderSubtle),
            alignment: .bottom
        )
    }

    // MARK: - Shared Helpers

    private var ambientBackdrop: some View {
        AmbientMetalBackgroundView(
            palette: palette,
            useMetal: env.performanceService.shouldRenderMetalBackdrop(
                userEnabled: env.settings.enableMetalBackdrop
            )
        )
    }

    @ViewBuilder
    private var importFeedbackStrip: some View {
        if let banner = importFeedbackBanner {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                Text(banner)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(palette.textPrimary)
                Spacer()
                Button("Dismiss") {
                    importFeedbackBanner = nil
                }
                .font(.caption2.weight(.bold))
                .foregroundColor(palette.accent)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .background(palette.elevatedSurface)
        }
    }

    @ViewBuilder
    private var activeTabContent: some View {
        switch env.focusCoordinator.selectedTab {
        case .home:
            HomeView()
        case .library:
            LibraryView()
        case .controllers:
            ControllerSettingsView()
        case .runtimes:
            RuntimeSettingsView()
        case .settings:
            GeneralSettingsView()
        }
    }

    private func syncSelectionToNavigationPaths(_ gameID: UUID?) {
        if let gameID {
            if compactPath != [gameID] {
                compactPath = [gameID]
            }
            if regularDetailPath != [gameID] {
                regularDetailPath = [gameID]
            }
        } else {
            if !compactPath.isEmpty { compactPath.removeAll() }
            if !regularDetailPath.isEmpty { regularDetailPath.removeAll() }
        }
    }
}
