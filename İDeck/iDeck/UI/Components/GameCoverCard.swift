import SwiftUI

/// Large, controller-focusable game cover card used across Home horizontal carousels and Library grids.
public struct GameCoverCard: View {
    let game: GameRecord
    let isFocused: Bool
    let palette: iDeckThemePalette
    let artworkCache: ArtworkCacheService
    var width: CGFloat? = 186
    var height: CGFloat = 240
    let onSelect: () -> Void

    public init(
        game: GameRecord,
        isFocused: Bool,
        palette: iDeckThemePalette,
        artworkCache: ArtworkCacheService,
        width: CGFloat? = 186,
        height: CGFloat = 240,
        onSelect: @escaping () -> Void
    ) {
        self.game = game
        self.isFocused = isFocused
        self.palette = palette
        self.artworkCache = artworkCache
        self.width = width
        self.height = height
        self.onSelect = onSelect
    }

    public var body: some View {
        Button(action: onSelect) {
            ZStack(alignment: .topTrailing) {
                CoverArtworkView(
                    game: game,
                    artworkCache: artworkCache,
                    cornerRadius: 16,
                    showTitleOverlay: true
                )
                .frame(width: width, height: height)

                HStack(spacing: 6) {
                    if game.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.yellow)
                            .padding(6)
                            .background(Circle().fill(Color.black.opacity(0.65)))
                    }
                    CompatibilityBadge(status: game.compatibilityStatus, compact: true)
                }
                .padding(10)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(
                        isFocused ? palette.accent : palette.borderSubtle,
                        lineWidth: isFocused ? 3 : 1
                    )
            )
            .shadow(
                color: isFocused ? palette.accent.opacity(0.48) : Color.black.opacity(0.35),
                radius: isFocused ? 14 : 6,
                y: isFocused ? 6 : 3
            )
            .scaleEffect(isFocused ? 1.04 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.78), value: isFocused)
        }
        .buttonStyle(.plain)
    }
}
