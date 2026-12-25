import Foundation

/// Breakdown of sandboxed storage consumed by iDeck.
public struct StorageUsageReport: Equatable, Sendable {
    public let gamesBytes: Int64
    public let savesBytes: Int64
    public let artworkCacheBytes: Int64
    public let metadataBytes: Int64
    public let deviceAvailableBytes: Int64

    public var totalAppBytes: Int64 {
        gamesBytes + savesBytes + artworkCacheBytes + metadataBytes
    }

    public init(
        gamesBytes: Int64 = 0,
        savesBytes: Int64 = 0,
        artworkCacheBytes: Int64 = 0,
        metadataBytes: Int64 = 0,
        deviceAvailableBytes: Int64 = 0
    ) {
        self.gamesBytes = gamesBytes
        self.savesBytes = savesBytes
        self.artworkCacheBytes = artworkCacheBytes
        self.metadataBytes = metadataBytes
        self.deviceAvailableBytes = deviceAvailableBytes
    }

    public static func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: max(0, bytes), countStyle: .file)
    }
}

/// Manages strictly sandboxed, device-local iOS/iPadOS app directories for imported game files,
/// independent local save states, artwork cache, and library metadata.
///
/// Saves and libraries are intentionally local and independent per device (no iCloud / CloudKit sync).
public final class SandboxStorageManager: Sendable {
    public let isLocalIndependentStorageOnly: Bool = true
    public let rootDirectory: URL
    public let gamesDirectory: URL
    public let savesDirectory: URL
    public let artworkCacheDirectory: URL
    public let metadataDirectory: URL

    /// Creates a storage manager rooted at the standard iOS sandbox directories,
    /// or at a custom base URL (useful for isolated unit tests).
    public init(customRootURL: URL? = nil, fileManager: FileManager = .default) {
        if let customRootURL {
            self.rootDirectory = customRootURL
            self.gamesDirectory = customRootURL.appendingPathComponent("Games", isDirectory: true)
            self.savesDirectory = customRootURL.appendingPathComponent("Saves", isDirectory: true)
            self.artworkCacheDirectory = customRootURL.appendingPathComponent("ArtworkCache", isDirectory: true)
            self.metadataDirectory = customRootURL.appendingPathComponent("Metadata", isDirectory: true)
        } else {
            let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? docs
            let caches = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? docs

            let appRoot = appSupport.appendingPathComponent("iDeck", isDirectory: true)
            self.rootDirectory = appRoot
            self.gamesDirectory = docs.appendingPathComponent("Games", isDirectory: true)
            self.savesDirectory = appRoot.appendingPathComponent("Saves", isDirectory: true)
            self.artworkCacheDirectory = caches.appendingPathComponent("ArtworkCache", isDirectory: true)
            self.metadataDirectory = appRoot.appendingPathComponent("Metadata", isDirectory: true)
        }

        ensureDirectoriesExist(using: fileManager)
    }

    public func ensureDirectoriesExist(using fileManager: FileManager = .default) {
        let dirs = [rootDirectory, gamesDirectory, savesDirectory, artworkCacheDirectory, metadataDirectory]
        for dir in dirs {
            if !fileManager.fileExists(atPath: dir.path) {
                try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
            }
        }
    }

    /// Resolves a game's sandboxed file URL safely, preventing directory traversal outside `gamesDirectory`.
    public func resolvedGameFileURL(relativePath: String) -> URL? {
        let candidate = gamesDirectory.appendingPathComponent(relativePath).standardizedFileURL
        let basePath = gamesDirectory.standardizedFileURL.path
        guard candidate.path.hasPrefix(basePath) else {
            return nil
        }
        return candidate
    }

    public func saveDirectory(for gameID: UUID, fileManager: FileManager = .default) -> URL {
        let dir = savesDirectory.appendingPathComponent(gameID.uuidString, isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    public func removeGameDirectory(for gameID: UUID, fileManager: FileManager = .default) throws {
        let dir = gamesDirectory.appendingPathComponent(gameID.uuidString, isDirectory: true)
        if fileManager.fileExists(atPath: dir.path) {
            try fileManager.removeItem(at: dir)
        }
    }

    public func clearArtworkCache(fileManager: FileManager = .default) throws {
        if fileManager.fileExists(atPath: artworkCacheDirectory.path) {
            let contents = try fileManager.contentsOfDirectory(at: artworkCacheDirectory, includingPropertiesForKeys: nil)
            for item in contents {
                try fileManager.removeItem(at: item)
            }
        }
    }

    public func computeUsageReport(fileManager: FileManager = .default) -> StorageUsageReport {
        let gamesBytes = directorySize(at: gamesDirectory, fileManager: fileManager)
        let savesBytes = directorySize(at: savesDirectory, fileManager: fileManager)
        let artworkBytes = directorySize(at: artworkCacheDirectory, fileManager: fileManager)
        let metadataBytes = directorySize(at: metadataDirectory, fileManager: fileManager)
        let availableBytes = availableDeviceSpaceBytes()

        return StorageUsageReport(
            gamesBytes: gamesBytes,
            savesBytes: savesBytes,
            artworkCacheBytes: artworkBytes,
            metadataBytes: metadataBytes,
            deviceAvailableBytes: availableBytes
        )
    }

    private func directorySize(at url: URL, fileManager: FileManager) -> Int64 {
        guard let enumerator = fileManager.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                  values.isRegularFile == true,
                  let size = values.fileSize else {
                continue
            }
            total += Int64(size)
        }
        return total
    }

    private func availableDeviceSpaceBytes() -> Int64 {
        do {
            let values = try gamesDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey])
            if let important = values.volumeAvailableCapacityForImportantUsage {
                return important
            }
            if let standard = values.volumeAvailableCapacity {
                return Int64(standard)
            }
        } catch {
            return 0
        }
        return 0
    }
}
