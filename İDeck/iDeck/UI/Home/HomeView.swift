import SwiftUI

/// Screen A: SteamOS-inspired Home screen featuring a dynamic hero showcase
/// and horizontal game collections (Recently Played, Favorites, Installed, Recommended).
public struct HomeView: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.adaptiveLayout) private var layout

    public init() {}

    private var palette: iDeckThemePalette {
        iDeckThemePalette.palette(for: env.settings.theme)
    }

    private var heroGame: GameRecord? {
        if let focusedID = env.focusCoordinator.focusedGameID,
           let focused = env.libraryService.game(for: focusedID) {
            return focused
        }
        return env.libraryService.recentlyPlayedGames.first
            ?? env.libraryService.recommendedLocalGames.first
            ?? env.libraryService.games.first
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: layout.sectionSpacing) {
                if let hero = heroGame {
                    heroBanner(for: hero)
                }

                if !env.libraryService.recentlyPlayedGames.isEmpty {
                    collectionRow(
                        title: "Recently Played",
                        subtitle: "Jump right back into your latest sessions",
                        icon: "clock.arrow.circlepath",
                        games: env.libraryService.recentlyPlayedGames
                    )
                }

                collectionRow(
                    title: "Favorites",
                    subtitle: "Pinned titles for instant controller access",
                    icon: "star.fill",
                    games: env.libraryService.favoriteGames,
                    emptyHint: "Press Y or tap the star on any game to pin it here."
                )

                collectionRow(
                    title: "Installed Games",
                    subtitle: "Stored locally inside your offline iDeck sandbox",
                    icon: "internaldrive.fill",
                    games: env.libraryService.installedGames
                )

                collectionRow(
                    title: "Recommended Local Games",
                    subtitle: "Verified AOT native experiences ready without network or JIT",
                    icon: "sparkles",
                    games: env.libraryService.recommendedLocalGames
                )
            }
            .padding(.horizontal, layout.contentHorizontalPadding)
            .padding(.top, layout.isCompact ? 12 : 18)
            .padding(.bottom, 32)
        }
        .onAppear {
            env.focusCoordinator.ensureValidFocus(within: env.libraryService.games.map(\.id))
        }
    }

    private func heroBanner(for game: GameRecord) -> some View {
        let report = env.compatibilityService.evaluate(game: game)

        return ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [
                    Color(hex: game.artworkSecondaryHex),
                    Color(hex: game.artworkAccentHex).opacity(0.45),
                    palette.surface
                ],
                startPoint: .topTrailing,
                endPoint: .bottomLeading
            )

            HStack(spacing: layout.isCompact ? 14 : 22) {
                CoverArtworkView(
                    game: game,
                    artworkCache: env.artworkCache,
                    cornerRadius: 16,
                    showTitleOverlay: false
                )
                .frame(width: layout.heroCoverWidth, height: layout.heroCoverHeight)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(palette.accent.opacity(0.65), lineWidth: 1.5)
                )
                .shadow(color: .black.opacity(0.45), radius: 12, y: 6)

                VStack(alignment: .leading, spacing: layout.isCompact ? 8 : 10) {
                    HStack(spacing: 8) {
                        Text(game.platform.displayName.uppercased())
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundColor(palette.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(palette.accent.opacity(0.18)))

                        CompatibilityBadge(status: report.status, compact: true)
                    }

                    Text(game.title)
                        .font(.system(size: layout.isCompact ? 22 : 30, weight: .black, design: .rounded))
                        .foregroundColor(palette.textPrimary)
                        .lineLimit(1)

                    Text(game.summary)
                        .font(layout.isCompact ? .caption : .subheadline)
                        .foregroundColor(palette.textSecondary)
                        .lineLimit(2)

                    HStack(spacing: 10) {
                        Button {
                            if report.canLaunch {
                                Task {
                                    await env.sessionManager.launch(game: game, masterVolume: env.settings.masterVolume)
                                }
                            } else {
                                env.focusCoordinator.selectedGameForDetails = game
                            }
                        } label: {
                            Label(report.canLaunch ? "Play Now" : "Inspect", systemImage: report.canLaunch ? "play.fill" : "info.circle.fill")
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(palette.background)
                                .padding(.horizontal, layout.isCompact ? 14 : 18)
                                .padding(.vertical, layout.isCompact ? 8 : 10)
                                .background(Capsule().fill(palette.accent))
                        }

                        if !layout.isCompact || layout.isLandscape {
                            Button {
                                env.focusCoordinator.selectedGameForDetails = game
                            } label: {
                                Label("Details", systemImage: "slider.horizontal.3")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(palette.textPrimary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, layout.isCompact ? 8 : 10)
                                    .background(Capsule().fill(palette.elevatedSurface))
                                    .overlay(Capsule().stroke(palette.borderSubtle, lineWidth: 1))
                            }
                        }

                        Button {
                            env.libraryService.toggleFavorite(for: game.id)
                        } label: {
                            Image(systemName: game.isFavorite ? "star.fill" : "star")
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(game.isFavorite ? .yellow : palette.textSecondary)
                                .padding(layout.isCompact ? 8 : 10)
                                .background(Circle().fill(palette.elevatedSurface))
                        }
                    }
                    .padding(.top, 2)
                }

                Spacer(minLength: 0)
            }
            .padding(layout.isCompact ? 14 : 22)
        }
        .frame(minHeight: layout.isCompact ? 164 : 224)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(palette.borderSubtle, lineWidth: 1)
        )
    }

    private func collectionRow(
        title: String,
        subtitle: String,
        icon: String,
        games: [GameRecord],
        emptyHint: String? = nil
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundColor(palette.accent)
                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundColor(palette.textPrimary)
                Text("(\(games.count))")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(palette.textSecondary)
                Spacer()
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(palette.textSecondary)
                    .lineLimit(1)
            }

            if games.isEmpty {
                Text(emptyHint ?? "No games in this collection yet.")
                    .font(.subheadline)
                    .foregroundColor(palette.textSecondary)
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14).fill(palette.surface.opacity(0.75)))
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 16) {
                        ForEach(games) { game in
                            GameCoverCard(
                                game: game,
                                isFocused: env.focusCoordinator.focusedGameID == game.id,
                                palette: palette,
                                artworkCache: env.artworkCache,
                                width: layout.carouselCardWidth,
                                height: layout.carouselCardHeight
                            ) {
                                env.focusCoordinator.focusedGameID = game.id
                                env.focusCoordinator.selectedGameForDetails = game
                            }
                        }
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 4)
                }
            }
        }
    }
}
