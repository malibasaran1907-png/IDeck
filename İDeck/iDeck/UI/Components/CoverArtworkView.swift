import SwiftUI

/// Displays downsampled cached artwork if available, or a polished procedural
/// SteamOS-style game cover card with zero copyrighted assets.
public struct CoverArtworkView: View {
    let game: GameRecord
    let artworkCache: ArtworkCacheService
    var cornerRadius: CGFloat = 14
    var showTitleOverlay: Bool = true

    public init(
        game: GameRecord,
        artworkCache: ArtworkCacheService,
        cornerRadius: CGFloat = 14,
        showTitleOverlay: Bool = true
    ) {
        self.game = game
        self.artworkCache = artworkCache
        self.cornerRadius = cornerRadius
        self.showTitleOverlay = showTitleOverlay
    }

    public var body: some View {
        ZStack(alignment: .bottomLeading) {
            #if canImport(UIKit)
            if let image = artworkCache.loadArtwork(named: game.coverArtworkFileName, maxPixelDimension: 512) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                proceduralCover
            }
            #else
            proceduralCover
            #endif

            if showTitleOverlay {
                LinearGradient(
                    colors: [.clear, Color.black.opacity(0.84)],
                    startPoint: .center,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text(game.platform.shortTag)
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(.white.opacity(0.9))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color(hex: game.artworkAccentHex).opacity(0.45)))

                    Text(game.title)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(2)
                }
                .padding(12)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private var proceduralCover: some View {
        let primary = Color(hex: game.artworkAccentHex)
        let secondary = Color(hex: game.artworkSecondaryHex)

        return ZStack {
            LinearGradient(
                colors: [secondary, primary.opacity(0.55), Color.black.opacity(0.92)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Subtle geometric highlight rings
            Circle()
                .fill(primary.opacity(0.28))
                .frame(width: 140, height: 140)
                .blur(radius: 24)
                .offset(x: 42, y: -46)

            VStack {
                Image(systemName: game.platform.symbolName)
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
                    .shadow(color: primary.opacity(0.7), radius: 12)
                if game.isBuiltInDemo {
                    Text("AOT NATIVE")
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .foregroundColor(.cyan)
                        .padding(.top, 4)
                }
            }
            .offset(y: -14)
        }
    }
}
