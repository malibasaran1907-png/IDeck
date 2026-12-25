import Foundation

/// Supported game platforms within the iDeck environment.
///
/// Milestone 1 supports native AOT-compiled iOS games (such as `iDeck Demo`)
/// and defines metadata/import support for future interpreter-only platforms.
public enum GamePlatform: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case nativeIOS = "native_ios"
    case dos = "dos"
    case retroConsole = "retro_console"
    case adventure = "adventure"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .nativeIOS:
            return "Native iOS"
        case .dos:
            return "DOS"
        case .retroConsole:
            return "Retro"
        case .adventure:
            return "Adventure"
        }
    }

    public var shortTag: String {
        switch self {
        case .nativeIOS:
            return "NATIVE"
        case .dos:
            return "DOS"
        case .retroConsole:
            return "RETRO"
        case .adventure:
            return "ADV"
        }
    }

    public var symbolName: String {
        switch self {
        case .nativeIOS:
            return "sparkles.rectangle.stack.fill"
        case .dos:
            return "terminal.fill"
        case .retroConsole:
            return "gamecontroller.fill"
        case .adventure:
            return "map.fill"
        }
    }

    /// File extensions recognized during user-initiated game file import.
    /// Note: Executable native binaries (`.dylib`, `.app`, `.framework`, Mach-O) are strictly rejected by `NoJITPolicy`.
    public var recognizedExtensions: [String] {
        switch self {
        case .nativeIOS:
            return ["ideckdemo"]
        case .dos:
            return ["dosz", "img", "ima", "iso"]
        case .retroConsole:
            return ["gb", "gbc", "gba", "nes", "sfc", "smc", "md", "sms", "gg", "pce"]
        case .adventure:
            return ["scumm", "z5", "z8", "ulx", "gblorb", "zblorb", "dat"]
        }
    }

    /// Whether Milestone 1 includes a runnable execution backend for this platform.
    public var isRunnableInMilestone1: Bool {
        self == .nativeIOS
    }

    /// Infer a platform from a file extension (case-insensitive).
    public static func infer(fromFileExtension ext: String) -> GamePlatform? {
        let normalized = ext.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return nil }
        return Self.allCases.first { $0.recognizedExtensions.contains(normalized) }
    }
}
