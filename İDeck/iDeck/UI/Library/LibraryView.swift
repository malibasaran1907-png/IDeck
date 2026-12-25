import SwiftUI

/// Screen B: Searchable, filterable, sortable Library cover grid with Apple document picker import.
public struct LibraryView: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.adaptiveLayout) private var layout

    @State private var searchQuery: String = ""
    @State private var selectedPlatform: GamePlatform? = nil
    @State private var favoritesOnly: Bool = false
    @State private var sortOrder: LibrarySortOrder = .recentlyPlayed

    public init() {}

    private var palette: iDeckThemePalette {
        iDeckThemePalette.palette(for: env.settings.theme)
    }

    private var displayedGames: [GameRecord] {
        env.libraryService.filteredGames(
            searchQuery: searchQuery,
            platform: selectedPlatform,
            favoritesOnly: favoritesOnly,
            sortOrder: sortOrder
        )
    }

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: layout.gridMinimumItemWidth, maximum: 240), spacing: layout.isCompact ? 14 : 20)]
    }

    public var body: some View {
        VStack(spacing: 14) {
            filterToolbar

            if let importError = env.importService.lastImportError {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .foregroundColor(.orange)
                    Text(importError)
                        .font(.caption.weight(.medium))
                        .foregroundColor(palette.textPrimary)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.orange.opacity(0.16)))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.orange.opacity(0.45), lineWidth: 1))
                .padding(.horizontal, layout.contentHorizontalPadding)
            }

            if displayedGames.isEmpty {
                emptyStateView
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVGrid(columns: gridColumns, spacing: layout.isCompact ? 14 : 20) {
                        ForEach(displayedGames) { game in
                            GameCoverCard(
                                game: game,
                                isFocused: env.focusCoordinator.focusedGameID == game.id,
                                palette: palette,
                                artworkCache: env.artworkCache,
                                width: nil,
                                height: layout.gridCardHeight
                            ) {
                                env.focusCoordinator.focusedGameID = game.id
                                env.focusCoordinator.selectedGameForDetails = game
                            }
                        }
                    }
                    .padding(.horizontal, layout.contentHorizontalPadding)
                    .padding(.top, 6)
                    .padding(.bottom, 32)
                }
            }
        }
        .padding(.top, 14)
        .onAppear {
            env.focusCoordinator.ensureValidFocus(within: displayedGames.map(\.id))
        }
        .onChange(of: displayedGames.map(\.id)) { newIDs in
            env.focusCoordinator.ensureValidFocus(within: newIDs)
        }
    }

    private var filterToolbar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(palette.textSecondary)
                    TextField("Search local library...", text: $searchQuery)
                        .foregroundColor(palette.textPrimary)
                        .disableAutocorrection(true)
                    if !searchQuery.isEmpty {
                        Button {
                            searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(palette.textSecondary)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 12).fill(palette.surface))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.borderSubtle, lineWidth: 1))

                Menu {
                    ForEach(LibrarySortOrder.allCases) { option in
                        Button {
                            sortOrder = option
                        } label: {
                            if sortOrder == option {
                                Label(option.rawValue, systemImage: "checkmark")
                            } else {
                                Text(option.rawValue)
                            }
                        }
                    }
                } label: {
                    Label(sortOrder.rawValue, systemImage: "arrow.up.arrow.down")
                        .font(.caption.weight(.bold))
                        .foregroundColor(palette.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(palette.surface))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.borderSubtle, lineWidth: 1))
                }

                Button {
                    env.focusCoordinator.isPresentingImportPicker = true
                } label: {
                    Label("Import File", systemImage: "plus.circle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundColor(palette.background)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(palette.accent))
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    filterChip(title: "All Platforms", isSelected: selectedPlatform == nil) {
                        selectedPlatform = nil
                    }

                    ForEach(GamePlatform.allCases) { platform in
                        filterChip(title: platform.displayName, isSelected: selectedPlatform == platform) {
                            selectedPlatform = (selectedPlatform == platform) ? nil : platform
                        }
                    }

                    Divider().frame(height: 20).background(palette.borderSubtle)

                    filterChip(title: "Favorites Only", icon: "star.fill", isSelected: favoritesOnly) {
                        favoritesOnly.toggle()
                    }
                }
            }
        }
        .padding(.horizontal, layout.contentHorizontalPadding)
    }

    private func filterChip(title: String, icon: String? = nil, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.caption2)
                }
                Text(title)
                    .font(.caption.weight(.semibold))
            }
            .foregroundColor(isSelected ? palette.background : palette.textPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(isSelected ? palette.accent : palette.surface))
            .overlay(Capsule().stroke(isSelected ? palette.accent : palette.borderSubtle, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var emptyStateView: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "tray.fill")
                .font(.system(size: 42))
                .foregroundColor(palette.accent.opacity(0.8))
            Text("No Matching Games")
                .font(.title3.weight(.bold))
                .foregroundColor(palette.textPrimary)
            Text("Adjust your search filters or import a legally owned game file via Apple's document picker.")
                .font(.subheadline)
                .foregroundColor(palette.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            Button {
                searchQuery = ""
                selectedPlatform = nil
                favoritesOnly = false
            } label: {
                Text("Reset Filters")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(palette.background)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(palette.accent))
            }
            Spacer()
        }
        .padding(24)
    }
}
