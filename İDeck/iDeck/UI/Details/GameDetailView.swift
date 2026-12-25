import SwiftUI

/// Screen C: Game Details screen displaying cover art, platform, assigned runtime,
/// compatibility assessment, launch button, and local save slot metadata.
public struct GameDetailView: View {
    let gameID: UUID
    let onDismiss: () -> Void

    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.adaptiveLayout) private var layout
    @State private var saveSlots: [SaveSlotMetadata] = []
    @State private var showRemoveConfirmation: Bool = false

    public init(gameID: UUID, onDismiss: @escaping () -> Void) {
        self.gameID = gameID
        self.onDismiss = onDismiss
    }

    private var palette: iDeckThemePalette {
        iDeckThemePalette.palette(for: env.settings.theme)
    }

    private var game: GameRecord? {
        env.libraryService.game(for: gameID)
    }

    public var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            if let game {
                let report = env.compatibilityService.evaluate(game: game)
                let runtime = env.runtimeRegistry.runtime(forIdentifier: game.runtimeIdentifier)
                    ?? env.runtimeRegistry.runtime(for: game.platform)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 22) {
                        headerBar(game: game)
                        heroSection(game: game, report: report, runtime: runtime)
                        compatibilitySection(report: report)
                        saveInformationSection(game: game)
                        fileMetadataSection(game: game)
                    }
                    .padding(layout.contentHorizontalPadding)
                }
                .onAppear {
                    saveSlots = env.saveStateService.loadSlots(for: game.id)
                }
                .confirmationDialog(
                    "Remove '\(game.title)' from iDeck?",
                    isPresented: $showRemoveConfirmation,
                    titleVisibility: .visible
                ) {
                    Button("Remove Game & Local Copy", role: .destructive) {
                        try? env.libraryService.removeGame(id: game.id)
                        onDismiss()
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("This removes the copied game file and save data from iDeck's sandbox.")
                }
            } else {
                VStack(spacing: 12) {
                    Text("Game not found")
                        .font(.headline)
                        .foregroundColor(palette.textPrimary)
                    Button("Close", action: onDismiss)
                }
            }
        }
    }

    private func headerBar(game: GameRecord) -> some View {
        HStack {
            Button(action: onDismiss) {
                Label("Back", systemImage: "chevron.left")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(palette.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(palette.surface))
                    .overlay(Capsule().stroke(palette.borderSubtle, lineWidth: 1))
            }

            Spacer()

            Button {
                env.libraryService.toggleFavorite(for: game.id)
            } label: {
                Label(game.isFavorite ? "Favorited" : "Add Favorite", systemImage: game.isFavorite ? "star.fill" : "star")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(game.isFavorite ? .yellow : palette.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(palette.surface))
                    .overlay(Capsule().stroke(palette.borderSubtle, lineWidth: 1))
            }

            if !game.isBuiltInDemo {
                Button(role: .destructive) {
                    showRemoveConfirmation = true
                } label: {
                    Image(systemName: "trash")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.red)
                        .padding(9)
                        .background(Circle().fill(palette.surface))
                }
            }
        }
    }

    private func heroSection(game: GameRecord, report: CompatibilityReport, runtime: (any GameRuntime)?) -> some View {
        let stackVertically = layout.isCompact && !layout.isLandscape
        let containerLayout = stackVertically
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 22))

        return containerLayout {
            CoverArtworkView(
                game: game,
                artworkCache: env.artworkCache,
                cornerRadius: 18,
                showTitleOverlay: false
            )
            .frame(width: layout.detailCoverWidth, height: layout.detailCoverHeight)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(palette.accent.opacity(0.6), lineWidth: 1.5)
            )

            VStack(alignment: .leading, spacing: 10) {
                Text(game.title)
                    .font(.system(size: layout.isCompact ? 24 : 32, weight: .black, design: .rounded))
                    .foregroundColor(palette.textPrimary)

                if !game.subtitle.isEmpty {
                    Text(game.subtitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(palette.accent)
                }

                Text(game.summary)
                    .font(.subheadline)
                    .foregroundColor(palette.textSecondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        infoChip(label: "Platform", value: game.platform.displayName)
                        infoChip(label: "Runtime", value: runtime?.name ?? "Unassigned")
                        infoChip(label: "Execution", value: runtime?.executionMode.displayName ?? "Unknown")
                        infoChip(label: "Saves", value: "Local Device Only")
                    }
                }

                HStack(spacing: 12) {
                    Button {
                        Task {
                            let launched = await env.sessionManager.launch(
                                game: game,
                                masterVolume: env.settings.masterVolume
                            )
                            if launched {
                                onDismiss()
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: report.canLaunch ? "play.fill" : "lock.fill")
                            Text(report.canLaunch ? "Launch Game" : "Not Runnable in Milestone 1")
                                .fontWeight(.bold)
                        }
                        .foregroundColor(report.canLaunch ? palette.background : palette.textSecondary)
                        .padding(.horizontal, layout.isCompact ? 16 : 22)
                        .padding(.vertical, 12)
                        .background(
                            Capsule().fill(report.canLaunch ? palette.accent : palette.elevatedSurface)
                        )
                    }
                    .disabled(!report.canLaunch || env.sessionManager.isLaunching)

                    CompatibilityBadge(status: report.status, compact: layout.isCompact)
                }
                .padding(.top, 4)

                if let error = env.sessionManager.lastLaunchError {
                    Text(error)
                        .font(.caption.weight(.medium))
                        .foregroundColor(.orange)
                }
            }
            if !stackVertically {
                Spacer(minLength: 0)
            }
        }
        .padding(layout.isCompact ? 16 : 22)
        .background(RoundedRectangle(cornerRadius: 20).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(palette.borderSubtle, lineWidth: 1))
    }

    private func infoChip(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(palette.textSecondary)
            Text(value)
                .font(.caption.weight(.semibold))
                .foregroundColor(palette.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 10).fill(palette.elevatedSurface))
    }

    private func compatibilitySection(report: CompatibilityReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Compatibility & Runtime Diagnostics")
                .font(.headline)
                .foregroundColor(palette.textPrimary)

            Text(report.summary)
                .font(.subheadline)
                .foregroundColor(palette.textSecondary)

            ForEach(report.details, id: \.self) { detail in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.caption)
                        .foregroundColor(palette.accent)
                        .padding(.top, 2)
                    Text(detail)
                        .font(.caption)
                        .foregroundColor(palette.textPrimary)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(palette.borderSubtle, lineWidth: 1))
    }

    private func saveInformationSection(game: GameRecord) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Save Information")
                    .font(.headline)
                    .foregroundColor(palette.textPrimary)
                Spacer()
                Text("\(saveSlots.count) slot(s)")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(palette.textSecondary)
            }

            if saveSlots.isEmpty {
                Text("No local save data recorded yet. Saves are stored locally and independently on this \(env.performanceService.telemetry.formFactor.rawValue) (no cloud sync).")
                    .font(.caption)
                    .foregroundColor(palette.textSecondary)
            } else {
                ForEach(saveSlots) { slot in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Slot \(slot.slotIndex + 1) — \(slot.label)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(palette.textPrimary)
                            Text(slot.summaryText)
                                .font(.caption)
                                .foregroundColor(palette.textSecondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(slot.formattedSize)
                                .font(.caption2.monospaced())
                                .foregroundColor(palette.accent)
                            Text(slot.updatedAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption2)
                                .foregroundColor(palette.textSecondary)
                        }
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(palette.elevatedSurface))
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(palette.borderSubtle, lineWidth: 1))
    }

    private func fileMetadataSection(game: GameRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Session & Sandbox Metadata")
                .font(.headline)
                .foregroundColor(palette.textPrimary)

            metadataRow(label: "Play Time", value: game.formattedPlayTime)
            metadataRow(label: "Launch Count", value: "\(game.launchCount)")
            metadataRow(label: "Storage Size", value: game.formattedFileSize)
            if let fileName = game.originalFileName {
                metadataRow(label: "Source File", value: fileName)
            }
            if let sha = game.fileSHA256 {
                metadataRow(label: "SHA-256", value: String(sha.prefix(24)) + "…")
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(palette.borderSubtle, lineWidth: 1))
    }

    private func metadataRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundColor(palette.textSecondary)
            Spacer()
            Text(value)
                .font(.caption.monospaced())
                .foregroundColor(palette.textPrimary)
        }
    }
}
