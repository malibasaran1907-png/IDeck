import Foundation
import CryptoKit

/// Errors thrown while validating and importing user-owned game files into the iDeck sandbox.
public enum GameImportError: LocalizedError, Equatable, Sendable {
    case fileUnreadable(String)
    case emptyFile(String)
    case fileTooLarge(fileName: String, maxAllowedMB: Int)
    case unsupportedExtension(String)
    case prohibitedExecutable(String)
    case duplicateGame(existingTitle: String)
    case copyFailed(String)

    public var errorDescription: String? {
        switch self {
        case let .fileUnreadable(name):
            return "Could not access '\(name)'. Verify permissions and try again."
        case let .emptyFile(name):
            return "'\(name)' is empty (0 bytes) and cannot be imported."
        case let .fileTooLarge(fileName, maxAllowedMB):
            return "'\(fileName)' exceeds the Milestone 1 single-file import limit of \(maxAllowedMB) MB."
        case let .unsupportedExtension(ext):
            return "File extension '.\(ext)' is not recognized by any registered iDeck platform."
        case let .prohibitedExecutable(reason):
            return reason
        case let .duplicateGame(existingTitle):
            return "This exact file is already in your library as '\(existingTitle)'."
        case let .copyFailed(detail):
            return "Failed to copy file into iDeck sandbox: \(detail)"
        }
    }
}

/// Validates and copies user-selected game files from the system document picker
/// into iDeck's sandboxed `Documents/Games/<gameID>/` directory.
///
/// Strictly enforces `NoJITPolicy`: rejects native executables, libraries, scripts,
/// and never executes imported files.
@MainActor
public final class GameImportService: ObservableObject {
    @Published public private(set) var isImporting: Bool = false
    @Published public private(set) var lastImportedGame: GameRecord?
    @Published public private(set) var lastImportError: String?

    /// Conservative Milestone 1 safety limit (256 MB) to guard low-memory devices during SHA-256 hashing.
    public static let maxImportFileSizeBytes: Int64 = 256 * 1024 * 1024

    private let storageManager: SandboxStorageManager
    private let libraryService: GameLibraryService
    private let runtimeRegistry: RuntimeRegistry
    private let policy: NoJITPolicy

    private static let palettePairs: [(String, String)] = [
        ("#38BDF8", "#0F172A"),
        ("#A855F7", "#1E1B4B"),
        ("#F59E0B", "#291509"),
        ("#10B981", "#062A22"),
        ("#EC4899", "#2D0E24")
    ]

    public init(
        storageManager: SandboxStorageManager,
        libraryService: GameLibraryService,
        runtimeRegistry: RuntimeRegistry,
        policy: NoJITPolicy = .shared
    ) {
        self.storageManager = storageManager
        self.libraryService = libraryService
        self.runtimeRegistry = runtimeRegistry
        self.policy = policy
    }

    /// Imports a single file URL (e.g., returned from `UIDocumentPickerViewController`).
    @discardableResult
    public func importGame(from sourceURL: URL, preferredPlatform: GamePlatform? = nil) async throws -> GameRecord {
        isImporting = true
        lastImportError = nil
        defer { isImporting = false }

        let didAccessScope = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if didAccessScope {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        do {
            let record = try performValidatedImport(from: sourceURL, preferredPlatform: preferredPlatform)
            lastImportedGame = record
            return record
        } catch {
            lastImportError = error.localizedDescription
            throw error
        }
    }

    private func performValidatedImport(from sourceURL: URL, preferredPlatform: GamePlatform?) throws -> GameRecord {
        let fileManager = FileManager.default
        let fileName = sourceURL.lastPathComponent
        let fileExtension = sourceURL.pathExtension.lowercased()

        guard fileManager.fileExists(atPath: sourceURL.path) else {
            throw GameImportError.fileUnreadable(fileName)
        }

        let attributes = try fileManager.attributesOfItem(atPath: sourceURL.path)
        let fileSize = (attributes[.size] as? NSNumber)?.int64Value ?? 0
        guard fileSize > 0 else {
            throw GameImportError.emptyFile(fileName)
        }
        guard fileSize <= Self.maxImportFileSizeBytes else {
            throw GameImportError.fileTooLarge(
                fileName: fileName,
                maxAllowedMB: Int(Self.maxImportFileSizeBytes / (1024 * 1024))
            )
        }

        // Read header bytes for binary signature inspection before copying.
        let headerBytes = try readHeaderBytes(from: sourceURL, count: 64)
        do {
            try policy.validateImportedFile(fileName: fileName, headerBytes: headerBytes)
        } catch let policyError as NoJITPolicyError {
            throw GameImportError.prohibitedExecutable(policyError.localizedDescription)
        }

        guard let platform = preferredPlatform ?? GamePlatform.infer(fromFileExtension: fileExtension) else {
            throw GameImportError.unsupportedExtension(fileExtension.isEmpty ? "unknown" : fileExtension)
        }

        // Compute streaming SHA-256 checksum to prevent duplicate imports without spiking memory.
        let checksum = try computeSHA256(for: sourceURL)
        if let existing = libraryService.games.first(where: { $0.fileSHA256 == checksum }) {
            throw GameImportError.duplicateGame(existingTitle: existing.title)
        }

        let gameID = UUID()
        let sanitizedFileName = Self.sanitizeFileName(fileName)
        let relativeDirectory = gameID.uuidString
        let relativePath = "\(relativeDirectory)/\(sanitizedFileName)"
        let destinationDirectory = storageManager.gamesDirectory.appendingPathComponent(relativeDirectory, isDirectory: true)
        let destinationURL = destinationDirectory.appendingPathComponent(sanitizedFileName)

        do {
            try fileManager.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)
            if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }
            try fileManager.copyItem(at: sourceURL, to: destinationURL)
        } catch {
            throw GameImportError.copyFailed(error.localizedDescription)
        }

        let assignedRuntime = runtimeRegistry.runtime(for: platform)
        let runtimeID = assignedRuntime?.identifier ?? "com.ideck.runtime.unassigned"
        let displayTitle = Self.deriveTitle(from: fileName)
        let palette = Self.palettePairs[abs(displayTitle.hashValue) % Self.palettePairs.count]

        let initialRecord = GameRecord(
            id: gameID,
            title: displayTitle,
            subtitle: "\(platform.displayName) • Imported File",
            summary: "User-owned \(platform.displayName) file stored locally inside iDeck's sandbox. No executable code is run from this file.",
            platform: platform,
            runtimeIdentifier: runtimeID,
            compatibilityStatus: assignedRuntime?.isPlaceholder == false ? .playable : .runtimeNotReady,
            isFavorite: false,
            isInstalled: true,
            isBuiltInDemo: false,
            isRecommended: false,
            relativeFilePath: relativePath,
            originalFileName: fileName,
            fileSizeBytes: fileSize,
            fileSHA256: checksum,
            artworkAccentHex: palette.0,
            artworkSecondaryHex: palette.1,
            dateAdded: Date()
        )

        var evaluatedRecord = initialRecord
        if let assignedRuntime {
            let report = assignedRuntime.detectCompatibility(for: initialRecord)
            evaluatedRecord.compatibilityStatus = report.status
        }

        try libraryService.addOrUpdate(evaluatedRecord)
        return evaluatedRecord
    }

    private func readHeaderBytes(from url: URL, count: Int) throws -> Data {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        return try handle.read(upToCount: count) ?? Data()
    }

    private func computeSHA256(for url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var hasher = SHA256()
        let chunkSize = 256 * 1024
        while true {
            let chunk = try handle.read(upToCount: chunkSize) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func sanitizeFileName(_ raw: String) -> String {
        let forbidden = CharacterSet(charactersIn: "/:\\?%*|\"<>")
        let components = raw.components(separatedBy: forbidden)
        let cleaned = components.joined(separator: "_").trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "imported_game.dat" : cleaned
    }

    private static func deriveTitle(from fileName: String) -> String {
        let stem = URL(fileURLWithPath: fileName).deletingPathExtension().lastPathComponent
        let spaced = stem
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return spaced.isEmpty ? "Untitled Game" : spaced
    }
}
