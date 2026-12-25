import SwiftUI
import SpriteKit
import Combine

/// Full-screen SwiftUI host for the playable `iDeck Demo` native SpriteKit game,
/// providing HUD telemetry, touch controls, hardware controller integration,
/// and a SteamOS-inspired pause overlay.
public struct iDeckDemoGameView: View {
    let game: GameRecord
    let onExitSession: () -> Void

    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @StateObject private var demoState: iDeckDemoState
    @State private var scene: iDeckDemoScene?
    @State private var showTouchControlsOverride: Bool = false

    public init(
        game: GameRecord,
        saveStateService: SaveStateService,
        onExitSession: @escaping () -> Void
    ) {
        self.game = game
        self.onExitSession = onExitSession
        _demoState = StateObject(wrappedValue: iDeckDemoState(gameID: game.id, saveStateService: saveStateService))
    }

    private var shouldShowTouchControls: Bool {
        !env.controllerService.hasConnectedController
            || env.settings.showTouchControlsWhenControllerConnected
            || showTouchControlsOverride
    }

    public var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let scene {
                SpriteView(
                    scene: scene,
                    preferredFramesPerSecond: env.performanceService.effectiveGraphicsPreset.targetFrameRate
                )
                .ignoresSafeArea()
            }

            VStack(spacing: 0) {
                topHUD
                if let banner = demoState.statusBanner {
                    Text(banner)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.cyan.opacity(0.28)))
                        .overlay(Capsule().stroke(Color.cyan.opacity(0.75), lineWidth: 1))
                        .padding(.top, 8)
                        .transition(.opacity)
                }

                Spacer()

                if shouldShowTouchControls && !demoState.isPaused {
                    touchControlsOverlay
                        .padding(.horizontal, 24)
                        .padding(.bottom, 18)
                }
            }

            if demoState.isPaused {
                pauseOverlay
            }
        }
        .onAppear {
            env.controllerService.isGameSessionCapturingInput = true
            let created = iDeckDemoScene(
                demoState: demoState,
                controllerService: env.controllerService,
                particleMultiplier: env.performanceService.effectiveGraphicsPreset.particleDensityMultiplier
            )
            scene = created
        }
        .onDisappear {
            env.controllerService.isGameSessionCapturingInput = false
            demoState.saveProgress()
            scene?.teardownResources()
            scene = nil
        }
        .onReceive(env.controllerService.navigationEvents) { event in
            if event == .menu {
                withAnimation(.easeInOut(duration: 0.18)) {
                    demoState.isPaused.toggle()
                }
            }
        }
    }

    private var topHUD: some View {
        HStack(spacing: 14) {
            HStack(spacing: 16) {
                hudMetric(label: "SCORE", value: "\(demoState.score)", accent: .cyan)
                hudMetric(label: "BEST", value: "\(demoState.highScore)", accent: .yellow)
                hudMetric(label: "WAVE", value: "\(demoState.wave)", accent: .green)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.62)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.14), lineWidth: 1))

            Spacer()

            if env.controllerService.hasConnectedController {
                Button {
                    showTouchControlsOverride.toggle()
                } label: {
                    Label(
                        showTouchControlsOverride ? "Hide Touch" : "Controller Active",
                        systemImage: "gamecontroller.fill"
                    )
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.cyan)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.black.opacity(0.62)))
                }
            }

            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    demoState.isPaused.toggle()
                }
            } label: {
                Label("Pause", systemImage: "pause.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.white.opacity(0.16)))
                    .overlay(Capsule().stroke(Color.white.opacity(0.28), lineWidth: 1))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
    }

    private func hudMetric(label: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.white.opacity(0.62))
            Text(value)
                .font(.system(size: 17, weight: .heavy, design: .monospaced))
                .foregroundColor(accent)
        }
    }

    private var touchControlsOverlay: some View {
        let scale: CGFloat = horizontalSizeClass == .regular ? 1.18 : 0.96

        return HStack {
            // Left / Right directional pads
            HStack(spacing: 14 * scale) {
                HoldableControlButton(
                    systemImage: "chevron.left",
                    size: 62 * scale,
                    tint: .cyan
                ) { pressed in
                    demoState.touchBuffer.moveLeft = pressed
                }

                HoldableControlButton(
                    systemImage: "chevron.right",
                    size: 62 * scale,
                    tint: .cyan
                ) { pressed in
                    demoState.touchBuffer.moveRight = pressed
                }
            }

            Spacer()

            // Dash & Jump action buttons
            HStack(spacing: 14 * scale) {
                HoldableControlButton(
                    title: "DASH",
                    size: 58 * scale,
                    tint: .purple
                ) { pressed in
                    if pressed {
                        demoState.touchBuffer.dashQueued = true
                    }
                }

                HoldableControlButton(
                    title: "JUMP",
                    size: 70 * scale,
                    tint: .green
                ) { pressed in
                    if pressed {
                        demoState.touchBuffer.jumpQueued = true
                    }
                    demoState.touchBuffer.jumpHeld = pressed
                }
            }
        }
    }

    private var pauseOverlay: some View {
        ZStack {
            Color.black.opacity(0.76).ignoresSafeArea()

            VStack(spacing: 16) {
                Text("PAUSED")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .tracking(2)

                Text("iDeck Demo • Native AOT Runtime (No JIT)")
                    .font(.caption)
                    .foregroundColor(.cyan)

                Divider().background(Color.white.opacity(0.2))

                VStack(spacing: 10) {
                    pauseMenuButton(title: "Resume Game", icon: "play.fill", tint: .cyan) {
                        demoState.isPaused = false
                    }
                    pauseMenuButton(title: "Save Progress", icon: "square.and.arrow.down.fill", tint: .green) {
                        demoState.saveProgress()
                    }
                    pauseMenuButton(title: "Restart Run", icon: "arrow.counterclockwise", tint: .orange) {
                        demoState.resetRun()
                        scene?.restartGame()
                    }
                    pauseMenuButton(title: "Exit to Gaming Mode", icon: "xmark.circle.fill", tint: .red) {
                        demoState.saveProgress()
                        onExitSession()
                    }
                }
            }
            .padding(26)
            .frame(maxWidth: 360)
            .background(
                RoundedRectangle(cornerRadius: 22)
                    .fill(Color(red: 0.08, green: 0.11, blue: 0.18))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22)
                    .stroke(Color.cyan.opacity(0.45), lineWidth: 1.5)
            )
            .shadow(color: .black.opacity(0.6), radius: 24)
        }
    }

    private func pauseMenuButton(title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(tint)
                    .frame(width: 22)
                Text(title)
                    .font(.headline)
                    .foregroundColor(.white)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.09)))
        }
    }
}

/// Touch-down / touch-up responsive control button using `DragGesture(minimumDistance: 0)`.
private struct HoldableControlButton: View {
    var title: String?
    var systemImage: String?
    let size: CGFloat
    let tint: Color
    let onChange: (Bool) -> Void

    @State private var isPressed = false

    var body: some View {
        ZStack {
            Circle()
                .fill(isPressed ? tint.opacity(0.42) : Color.black.opacity(0.55))
                .frame(width: size, height: size)
                .overlay(
                    Circle()
                        .stroke(tint.opacity(isPressed ? 0.95 : 0.55), lineWidth: isPressed ? 2.5 : 1.5)
                )

            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: size * 0.36, weight: .bold))
                    .foregroundColor(.white)
            } else if let title {
                Text(title)
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }
        }
        .scaleEffect(isPressed ? 0.93 : 1.0)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        isPressed = true
                        onChange(true)
                    }
                }
                .onEnded { _ in
                    isPressed = false
                    onChange(false)
                }
        )
    }
}
