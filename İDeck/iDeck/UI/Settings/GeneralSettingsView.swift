import SwiftUI

/// Screen F: General Settings — themes, UI scaling, graphics/thermal telemetry,
/// audio controls, sandbox storage inspection, and About iDeck.
public struct GeneralSettingsView: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.adaptiveLayout) private var layout
    @State private var storageReport: StorageUsageReport = StorageUsageReport()
    @State private var cacheClearedNotice: Bool = false

    public init() {}

    private var palette: iDeckThemePalette {
        iDeckThemePalette.palette(for: env.settings.theme)
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                appearanceSection
                graphicsAndPerformanceSection
                interpreterBenchmarkSection
                audioSection
                storageSection
                aboutSection
            }
            .padding(layout.contentHorizontalPadding)
        }
        .onAppear {
            storageReport = env.storageManager.computeUsageReport()
            env.performanceService.refreshTelemetry()
        }
    }

    private var appearanceSection: some View {
        settingsCard(title: "Theme & Interface Scaling", icon: "paintbrush.fill") {
            VStack(alignment: .leading, spacing: 12) {
                Text("Gaming Mode Theme")
                    .font(.caption.weight(.bold))
                    .foregroundColor(palette.textSecondary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 10)], spacing: 10) {
                    ForEach(AppThemeStyle.allCases) { style in
                        let stylePalette = iDeckThemePalette.palette(for: style)
                        let selected = env.settings.theme == style
                        Button {
                            env.updateSettings { $0.theme = style }
                        } label: {
                            HStack(spacing: 10) {
                                Circle()
                                    .fill(stylePalette.accent)
                                    .frame(width: 18, height: 18)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(style.rawValue)
                                        .font(.caption.weight(.bold))
                                        .foregroundColor(palette.textPrimary)
                                    Text(style.subtitle)
                                        .font(.caption2)
                                        .foregroundColor(palette.textSecondary)
                                        .lineLimit(2)
                                }
                                Spacer()
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 12).fill(palette.elevatedSurface))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(selected ? palette.accent : palette.borderSubtle, lineWidth: selected ? 2 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Divider().background(palette.borderSubtle)

                HStack {
                    Text("Interface Scale")
                        .font(.subheadline)
                        .foregroundColor(palette.textPrimary)
                    Spacer()
                    Picker("Interface Scale", selection: Binding(
                        get: { env.settings.interfaceScale },
                        set: { value in env.updateSettings { $0.interfaceScale = value } }
                    )) {
                        ForEach(InterfaceScaleOption.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 340)
                }

                Toggle(isOn: Binding(
                    get: { env.settings.showControllerHints },
                    set: { value in env.updateSettings { $0.showControllerHints = value } }
                )) {
                    Text("Show Bottom Controller Button Hints Bar")
                        .font(.subheadline)
                        .foregroundColor(palette.textPrimary)
                }
                .tint(palette.accent)
            }
        }
    }

    private var graphicsAndPerformanceSection: some View {
        let telemetry = env.performanceService.telemetry

        return settingsCard(title: "Graphics, Metal & Thermal Telemetry", icon: "gauge.with.dots.needle.67percent") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Graphics Preset")
                        .font(.subheadline)
                        .foregroundColor(palette.textPrimary)
                    Spacer()
                    Picker("Graphics Preset", selection: Binding(
                        get: { env.settings.graphicsPreset },
                        set: { value in env.updateSettings { $0.graphicsPreset = value } }
                    )) {
                        ForEach(GraphicsQualityPreset.allCases) { preset in
                            Text(preset.rawValue).tag(preset)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(palette.accent)
                }

                Toggle(isOn: Binding(
                    get: { env.settings.enableMetalBackdrop },
                    set: { value in env.updateSettings { $0.enableMetalBackdrop = value } }
                )) {
                    Text("Enable Metal Ambient Background Shader")
                        .font(.subheadline)
                        .foregroundColor(palette.textPrimary)
                }
                .tint(palette.accent)

                Divider().background(palette.borderSubtle)

                telemetryRow("Device Form Factor", value: "\(telemetry.formFactor.rawValue) (\(telemetry.osVersionDescription))")
                telemetryRow("Adaptive Layout Mode", value: layout.mode.rawValue)
                telemetryRow("Hardware Capability Tier", value: telemetry.capabilityTier.rawValue)
                telemetryRow("Metal GPU", value: telemetry.metalDeviceName)
                telemetryRow("Memory & CPU", value: String(format: "%.1f GB RAM • %d Cores", telemetry.physicalMemoryGB, telemetry.processorCount))
                telemetryRow("Thermal State", value: telemetry.thermalStateDescription)
                telemetryRow("Low Power Mode", value: telemetry.isLowPowerModeEnabled ? "Enabled (Throttled)" : "Off")
                telemetryRow("Memory Warnings Observed", value: "\(telemetry.memoryWarningCount)")
                telemetryRow("Effective Quality", value: "\(env.performanceService.effectiveGraphicsPreset.rawValue) (\(env.performanceService.effectiveGraphicsPreset.targetFrameRate) FPS)")

                HStack(spacing: 10) {
                    Button {
                        env.performanceService.handleMemoryWarning(simulated: true)
                    } label: {
                        Label("Test Memory Pressure Recovery", systemImage: "memorychip")
                            .font(.caption.weight(.bold))
                            .foregroundColor(palette.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(palette.elevatedSurface))
                    }

                    Button {
                        env.performanceService.refreshTelemetry()
                    } label: {
                        Label("Refresh Telemetry", systemImage: "arrow.clockwise")
                            .font(.caption.weight(.bold))
                            .foregroundColor(palette.accent)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(palette.elevatedSurface))
                    }
                }
                .padding(.top, 4)

                if !env.performanceService.diagnosticLog.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("RECENT THERMAL & MEMORY EVENTS")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(palette.textSecondary)
                            .padding(.top, 4)
                        ForEach(env.performanceService.diagnosticLog.prefix(4)) { event in
                            Text("[\(event.category)] \(event.detail) • Thermal: \(event.thermalState)")
                                .font(.caption2.monospaced())
                                .foregroundColor(palette.textSecondary)
                                .lineLimit(2)
                        }
                    }
                }
            }
        }
    }

    private var interpreterBenchmarkSection: some View {
        settingsCard(title: "Pure-Interpreter Device Benchmark (No JIT)", icon: "speedometer") {
            VStack(alignment: .leading, spacing: 12) {
                Text("Benchmarks a strictly non-JIT switch-dispatch bytecode interpreter and 320×240 software raster pass independently on this device. Run separately on iPhone 13 (baseline) and iPad Air M5 to compare interpreter headroom.")
                    .font(.caption)
                    .foregroundColor(palette.textSecondary)

                HStack(spacing: 12) {
                    Button {
                        Task {
                            await env.benchmarkService.runBenchmark()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if env.benchmarkService.isRunning {
                                ProgressView()
                                    .tint(palette.background)
                            } else {
                                Image(systemName: "play.fill")
                            }
                            Text(env.benchmarkService.isRunning ? "Benchmarking…" : "Run Interpreter Benchmark")
                                .font(.caption.weight(.bold))
                        }
                        .foregroundColor(palette.background)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(palette.accent))
                    }
                    .disabled(env.benchmarkService.isRunning)

                    if !env.benchmarkService.recentResults.isEmpty {
                        Button("Clear History") {
                            env.benchmarkService.clearHistory()
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundColor(palette.textSecondary)
                    }
                }

                if let latest = env.benchmarkService.recentResults.first {
                    Divider().background(palette.borderSubtle)
                    telemetryRow("Latest Run Device", value: "\(latest.deviceFormFactor.rawValue) • \(latest.capabilityTier.rawValue)")
                    telemetryRow("Execution Mode", value: latest.executionMode.displayName)
                    telemetryRow("Interpreter Throughput", value: String(format: "%.1f M ops/sec (%.2fs)", latest.millionOpsPerSecond, latest.cpuDurationSeconds))
                    telemetryRow("Software Raster (320×240)", value: String(format: "%.1f FPS", latest.softwareRasterFPS))
                    telemetryRow("Thermal Before → After", value: "\(latest.thermalStateBefore) → \(latest.thermalStateAfter)")
                }
            }
        }
    }

    private var audioSection: some View {
        settingsCard(title: "Audio Settings", icon: "speaker.wave.2.fill") {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Master Volume: \(Int(env.settings.masterVolume * 100))%")
                        .font(.subheadline)
                        .foregroundColor(palette.textPrimary)
                    Slider(
                        value: Binding(
                            get: { env.settings.masterVolume },
                            set: { value in env.updateSettings { $0.masterVolume = value } }
                        ),
                        in: 0...1
                    )
                    .tint(palette.accent)
                }

                Toggle(isOn: Binding(
                    get: { env.settings.uiSoundEffectsEnabled },
                    set: { value in env.updateSettings { $0.uiSoundEffectsEnabled = value } }
                )) {
                    Text("Gaming Mode Navigation Sound Effects")
                        .font(.subheadline)
                        .foregroundColor(palette.textPrimary)
                }
                .tint(palette.accent)

                Toggle(isOn: Binding(
                    get: { env.settings.muteAudioInBackground },
                    set: { value in env.updateSettings { $0.muteAudioInBackground = value } }
                )) {
                    Text("Mute Audio When App Moves to Background")
                        .font(.subheadline)
                        .foregroundColor(palette.textPrimary)
                }
                .tint(palette.accent)
            }
        }
    }

    private var storageSection: some View {
        settingsCard(title: "Local Sandbox Storage", icon: "internaldrive.fill") {
            VStack(alignment: .leading, spacing: 10) {
                telemetryRow("Imported Games", value: StorageUsageReport.formatBytes(storageReport.gamesBytes))
                telemetryRow("Save States", value: StorageUsageReport.formatBytes(storageReport.savesBytes))
                telemetryRow("Artwork Cache", value: StorageUsageReport.formatBytes(storageReport.artworkCacheBytes))
                telemetryRow("Library Metadata", value: StorageUsageReport.formatBytes(storageReport.metadataBytes))
                telemetryRow("Total iDeck Usage", value: StorageUsageReport.formatBytes(storageReport.totalAppBytes))
                telemetryRow("Available Device Storage", value: StorageUsageReport.formatBytes(storageReport.deviceAvailableBytes))

                HStack(spacing: 12) {
                    Button {
                        try? env.artworkCache.clearAllCachedArtwork()
                        storageReport = env.storageManager.computeUsageReport()
                        cacheClearedNotice = true
                    } label: {
                        Label("Clear Artwork Cache", systemImage: "trash.circle")
                            .font(.caption.weight(.bold))
                            .foregroundColor(palette.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(palette.elevatedSurface))
                    }

                    Button {
                        storageReport = env.storageManager.computeUsageReport()
                    } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                            .font(.caption.weight(.bold))
                            .foregroundColor(palette.accent)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(palette.elevatedSurface))
                    }

                    if cacheClearedNotice {
                        Text("Cache cleared")
                            .font(.caption)
                            .foregroundColor(.green)
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    private var aboutSection: some View {
        settingsCard(title: "About iDeck", icon: "info.circle.fill") {
            VStack(alignment: .leading, spacing: 8) {
                telemetryRow("Application", value: "iDeck — Universal iOS & iPadOS Gaming Environment")
                telemetryRow("Milestone", value: "Milestone 1 + Universal iPhone/iPad Update (1.0.0)")
                telemetryRow("Target Devices", value: "Universal iPhone (Baseline: iPhone 13) & iPad (iPad Air M5)")
                telemetryRow("Architecture", value: "ARM64 Native • SwiftUI • SpriteKit • Metal")
                telemetryRow("Minimum OS", value: "iOS / iPadOS 16.0")
                telemetryRow("Persistence Backend", value: env.libraryService.persistenceBackendName)
                telemetryRow("Save Isolation", value: "Local & Independent Per Device (No Cloud Sync)")
                telemetryRow("Network Requirement", value: "Offline-First (Zero Internet Required)")
                telemetryRow("Execution Policy", value: "Strictly No-JIT on ALL Devices (iPhone & iPad)")
                telemetryRow("Distribution Targets", value: "App Store & Independently Signed IPA")
            }
        }
    }

    private func settingsCard<Content: View>(
        title: String,
        icon: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: icon)
                .font(.headline)
                .foregroundColor(palette.textPrimary)
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(palette.borderSubtle, lineWidth: 1))
    }

    private func telemetryRow(_ label: String, value: String) -> some View {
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
