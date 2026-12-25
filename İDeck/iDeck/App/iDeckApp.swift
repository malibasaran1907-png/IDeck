import SwiftUI

/// Main SwiftUI entry point for iDeck — iOS Gaming Environment (Milestone 1).
@main
public struct iDeckApp: App {
    @StateObject private var environment = AppEnvironment()

    public init() {}

    public var body: some Scene {
        WindowGroup {
            RootGamingView()
                .environmentObject(environment)
        }
    }
}
