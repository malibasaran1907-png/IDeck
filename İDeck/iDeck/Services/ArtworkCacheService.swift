import Foundation
#if canImport(UIKit)
import UIKit
import ImageIO
#endif

/// Memory-bounded cover artwork cache supporting downsampled decoding and automatic
/// eviction under low-memory pressure to keep Gaming Mode smooth on older iPhones.
public final class ArtworkCacheService: @unchecked Sendable {
    #if canImport(UIKit)
    private let memoryCache = NSCache<NSString, UIImage>()
    #endif
    private let storageManager: SandboxStorageManager
    private var memoryWarningObserver: NSObjectProtocol?

    public init(storageManager: SandboxStorageManager, maxCostBytes: Int = 24 * 1024 * 1024) {
        self.storageManager = storageManager
        #if canImport(UIKit)
        memoryCache.totalCostLimit = maxCostBytes
        memoryCache.countLimit = 80
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.evictMemoryCache()
        }
        #endif
    }

    deinit {
        if let observer = memoryWarningObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    public func evictMemoryCache() {
        #if canImport(UIKit)
        memoryCache.removeAllObjects()
        #endif
    }

    public func clearAllCachedArtwork() throws {
        evictMemoryCache()
        try storageManager.clearArtworkCache()
    }

    #if canImport(UIKit)
    /// Loads a cached image for a cover artwork filename, downsampling to `maxPixelDimension`
    /// so large user-imported images never spike RAM.
    public func loadArtwork(named fileName: String?, maxPixelDimension: CGFloat = 512) -> UIImage? {
        guard let fileName, !fileName.isEmpty else { return nil }
        let cacheKey = "\(fileName)_\(Int(maxPixelDimension))" as NSString
        if let cached = memoryCache.object(forKey: cacheKey) {
            return cached
        }

        let fileURL = storageManager.artworkCacheDirectory.appendingPathComponent(fileName)
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let downsampled = Self.downsampleImage(at: fileURL, maxPixelDimension: maxPixelDimension) else {
            return nil
        }

        let estimatedCost = Int(downsampled.size.width * downsampled.size.height * downsampled.scale * downsampled.scale * 4)
        memoryCache.setObject(downsampled, forKey: cacheKey, cost: estimatedCost)
        return downsampled
    }

    /// Saves a downsampled JPEG representation of user-provided artwork into the sandboxed cache.
    public func storeArtwork(data: Data, for gameID: UUID) throws -> String {
        let fileName = "\(gameID.uuidString).jpg"
        let targetURL = storageManager.artworkCacheDirectory.appendingPathComponent(fileName)

        if let image = UIImage(data: data),
           let compressed = image.jpegData(compressionQuality: 0.82) {
            try compressed.write(to: targetURL, options: [.atomic])
        } else {
            try data.write(to: targetURL, options: [.atomic])
        }

        evictMemoryCache()
        return fileName
    }

    private static func downsampleImage(at url: URL, maxPixelDimension: CGFloat) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let imageSource = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else {
            return nil
        }
        let downsampleOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(64, maxPixelDimension)
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, downsampleOptions as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
    #endif
}
