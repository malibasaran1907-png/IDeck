import SwiftUI

/// Hosts an active game session returned by `GameSessionManager`.
public struct GameSessionContainerView: View {
    let session: ActiveGameSession
    let onExit: () -> Void

    @EnvironmentObject private var env: AppEnvironment

    public init(session: ActiveGameSession, onExit: @escaping () -> Void) {
        self.session = session
        self.onExit = onExit
    }

    public var body: some View {
        switch session.handle.launchTarget {
        case .nativeDemoGame:
            iDeckDemoGameView(
                game: session.game,
                saveStateService: env.saveStateService,
                onExitSession: onExit
            )
            .environmentObject(env)
        }
    }
}
