import Foundation
import CryptoKit

actor ThumbnailCache {

    // ─────────────────────────────────────────────────────────
    // L1 — Memory cache (NSCache)
    // ─────────────────────────────────────────────────────────

    private let memoryCache: NSCache<NSString, NSData> = {
        let cache = NSCache<NSString, NSData>()
        cache.name = "com.novapicker.thumbnails.memory"
        // Cap at 50 MB in memory
        cache.totalCostLimit = 50 * 1024 * 1024
        return cache
    }()

    func getMemory(key: String) -> Data? {
        let nsKey = sanitiseKey(key) as NSString
        return memoryCache.object(forKey: nsKey) as Data?
    }

    func putMemory(key: String, data: Data) {
        let nsKey = sanitiseKey(key) as NSString
        memoryCache.setObject(
            data as NSData,
            forKey: nsKey,
            cost: data.count
        )
    }

    func evictMemory(key: String) {
        memoryCache.removeObject(forKey: sanitiseKey(key) as NSString)
    }

    func clearMemory() {
        memoryCache.removeAllObjects()
    }

    // ─────────────────────────────────────────────────────────
    // L2 — Disk cache
    // ─────────────────────────────────────────────────────────

    private let diskCacheURL: URL = {
        let caches = FileManager.default.urls(
            for: .cachesDirectory,
            in: .userDomainMask
        ).first!
        let dir = caches.appendingPathComponent("nova_thumbnails", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: dir,
            withIntermediateDirectories: true
        )
        return dir
    }()

    private let maxDiskBytes: Int = 100 * 1024 * 1024  // 100 MB
    private let trimTargetRatio: Double = 0.75

    func getDisk(key: String) -> Data? {
        let url = diskURL(for: key)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        // Touch the file to update access time for LRU eviction
        try? FileManager.default.setAttributes(
            [.modificationDate: Date()],
            ofItemAtPath: url.path
        )
        return try? Data(contentsOf: url)
    }

    func putDisk(key: String, data: Data) {
        let url = diskURL(for: key)
        try? data.write(to: url, options: .atomic)
        enforceDiskCacheSize()
    }

    func evictDisk(key: String) {
        let url = diskURL(for: key)
        try? FileManager.default.removeItem(at: url)
    }

    func clearDisk() {
        let contents = try? FileManager.default.contentsOfDirectory(
            at: diskCacheURL,
            includingPropertiesForKeys: nil
        )
        contents?.forEach { try? FileManager.default.removeItem(at: $0) }
    }

    // ─────────────────────────────────────────────────────────
    // Combined operations
    // ─────────────────────────────────────────────────────────

    /// Evicts all cache entries whose key starts with [assetId].
    /// Clears matching disk files and relies on NSCache's natural
    /// eviction for memory entries.
    func evict(assetId: String) {
        let prefix = md5(assetId)
        let contents = try? FileManager.default.contentsOfDirectory(
            at: diskCacheURL,
            includingPropertiesForKeys: nil
        )
        contents?.forEach { url in
            if url.lastPathComponent.hasPrefix(prefix) {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    /// Clears both L1 and L2 cache layers entirely.
    func clearAll() {
        clearMemory()
        clearDisk()
    }

    // ─────────────────────────────────────────────────────────
    // Disk size enforcement
    // ─────────────────────────────────────────────────────────

    private func enforceDiskCacheSize() {
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(
            at: diskCacheURL,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey]
        ) else { return }

        var totalSize = 0
        var fileInfos: [(url: URL, size: Int, date: Date)] = []

        for url in contents {
            let resources = try? url.resourceValues(
                forKeys: [.fileSizeKey, .contentModificationDateKey]
            )
            let size = resources?.fileSize ?? 0
            let date = resources?.contentModificationDate ?? Date.distantPast
            totalSize += size
            fileInfos.append((url: url, size: size, date: date))
        }

        guard totalSize > maxDiskBytes else { return }

        // Sort oldest first (LRU eviction)
        let sorted = fileInfos.sorted { $0.date < $1.date }
        let targetSize = Int(Double(maxDiskBytes) * trimTargetRatio)

        for info in sorted {
            guard totalSize > targetSize else { break }
            try? fm.removeItem(at: info.url)
            totalSize -= info.size
        }
    }

    // ─────────────────────────────────────────────────────────
    // Key helpers
    // ─────────────────────────────────────────────────────────

    private func sanitiseKey(_ key: String) -> String {
        return md5(key)
    }

    private func diskURL(for key: String) -> URL {
        diskCacheURL.appendingPathComponent(sanitiseKey(key))
    }

    private func md5(_ string: String) -> String {
        let data = Data(string.utf8)
        let digest = Insecure.MD5.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}