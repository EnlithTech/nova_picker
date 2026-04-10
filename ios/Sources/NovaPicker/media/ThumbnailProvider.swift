import Photos
import UIKit
import AVFoundation

class ThumbnailProvider {

    private let cache: ThumbnailCache
    private let imageManager = PHCachingImageManager()

    init(cache: ThumbnailCache) {
        self.cache = cache
    }

    // ─────────────────────────────────────────────────────────
    // Public API
    // ─────────────────────────────────────────────────────────

    /// Returns JPEG bytes for the thumbnail of the asset identified
    /// by [assetId] at the requested [width] × [height] pixels.
    ///
    /// Cache order:
    ///   1. L1 memory cache
    ///   2. L2 disk cache
    ///   3. PHImageManager / AVAssetImageGenerator
    func getThumbnail(
        assetId: String,
        isVideo: Bool,
        width: Int,
        height: Int
    ) async throws -> FlutterStandardTypedData? {
        let cacheKey = "\(assetId)_\(width)x\(height)"

        // L1 — memory cache
        if let cached = await cache.getMemory(key: cacheKey) {
            return FlutterStandardTypedData(bytes: cached)
        }

        // L2 — disk cache
        if let cached = await cache.getDisk(key: cacheKey) {
            await cache.putMemory(key: cacheKey, data: cached)
            return FlutterStandardTypedData(bytes: cached)
        }

        // Generate thumbnail
        guard let image = try await generateThumbnail(
            assetId: assetId,
            isVideo: isVideo,
            width: width,
            height: height
        ) else {
            return nil
        }

        guard let jpegData = image.jpegData(compressionQuality: 0.85) else {
            return nil
        }

        // Write to both cache layers
        await cache.putMemory(key: cacheKey, data: jpegData)
        await cache.putDisk(key: cacheKey, data: jpegData)

        return FlutterStandardTypedData(bytes: jpegData)
    }

    /// Returns a list of evenly-spaced video frame thumbnails
    /// for the video trimmer scrubber.
    func getVideoFrames(
        assetId: String,
        frameCount: Int,
        width: Int,
        height: Int
    ) async throws -> [FlutterStandardTypedData] {
        // Fetch the PHAsset
        let fetchResult = PHAsset.fetchAssets(
            withLocalIdentifiers: [assetId],
            options: nil
        )
        guard let asset = fetchResult.firstObject,
              asset.mediaType == .video else {
            return []
        }

        // Get the AVAsset
        let avAsset = try await requestAVAsset(for: asset)

        let duration = avAsset.duration
        let durationSeconds = CMTimeGetSeconds(duration)
        guard durationSeconds > 0 else { return [] }

        let generator = AVAssetImageGenerator(asset: avAsset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: width, height: height)
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.5, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.5, preferredTimescale: 600)

        let interval = durationSeconds / Double(frameCount + 1)
        var times: [NSValue] = []
        for i in 1...frameCount {
            let timeSeconds = interval * Double(i)
            let cmTime = CMTime(seconds: timeSeconds, preferredTimescale: 600)
            times.append(NSValue(time: cmTime))
        }

        var results: [FlutterStandardTypedData] = []

        for timeValue in times {
            let time = timeValue.timeValue
            do {
                let cgImage = try generator.copyCGImage(at: time, actualTime: nil)
                let uiImage = UIImage(cgImage: cgImage)
                if let jpegData = uiImage.jpegData(compressionQuality: 0.75) {
                    results.append(FlutterStandardTypedData(bytes: jpegData))
                }
            } catch {
                // Skip frames that fail — return whatever we have
            }
        }

        return results
    }

    // ─────────────────────────────────────────────────────────
    // Image thumbnail generation
    // ─────────────────────────────────────────────────────────

    private func generateThumbnail(
        assetId: String,
        isVideo: Bool,
        width: Int,
        height: Int
    ) async throws -> UIImage? {
        // Fetch PHAsset by localIdentifier
        let fetchResult = PHAsset.fetchAssets(
            withLocalIdentifiers: [assetId],
            options: nil
        )
        guard let asset = fetchResult.firstObject else { return nil }

        return try await withCheckedThrowingContinuation { continuation in
            let targetSize = CGSize(width: width, height: height)
            let options = PHImageRequestOptions()
            options.deliveryMode = .highQualityFormat
            options.resizeMode = .exact
            options.isSynchronous = false
            options.isNetworkAccessAllowed = true

            imageManager.requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFill,
                options: options
            ) { image, info in
                if let error = info?[PHImageErrorKey] as? Error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: image)
            }
        }
    }

    // ─────────────────────────────────────────────────────────
    // AVAsset request
    // ─────────────────────────────────────────────────────────

    private func requestAVAsset(for asset: PHAsset) async throws -> AVAsset {
        try await withCheckedThrowingContinuation { continuation in
            let options = PHVideoRequestOptions()
            options.deliveryMode = .highQualityFormat
            options.isNetworkAccessAllowed = true

            PHImageManager.default().requestAVAsset(
                forVideo: asset,
                options: options
            ) { avAsset, _, info in
                if let error = info?[PHImageErrorKey] as? Error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let avAsset = avAsset else {
                    continuation.resume(
                        throwing: NSError(
                            domain: "NovaPicker",
                            code: -1,
                            userInfo: [NSLocalizedDescriptionKey: "AVAsset not available"]
                        )
                    )
                    return
                }
                continuation.resume(returning: avAsset)
            }
        }
    }
}