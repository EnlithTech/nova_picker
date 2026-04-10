import AVFoundation
import Photos
import UIKit

class VideoTrimmer {

    /// Trims the video identified by [assetId] / [filePath] from
    /// [startMs] to [endMs] milliseconds and writes the result to
    /// [outputPath].
    ///
    /// Resolves the source in this priority order:
    ///   1. PHAsset lookup by [assetId] (Photos library asset)
    ///   2. Direct file URL from [filePath]
    ///
    /// Returns a serialised MediaAsset map for the trimmed file.
    func trimVideo(
        assetId: String,
        filePath: String,
        startMs: Int,
        endMs: Int,
        outputPath: String
    ) async throws -> [String: Any?] {
        guard endMs > startMs else {
            throw NovaPluginError(
                code: "TRIM_ERROR",
                message: "endMs (\(endMs)) must be greater than startMs (\(startMs))"
            )
        }

        // ── Resolve source AVAsset ───────────────────────────
        let avAsset = try await resolveAVAsset(assetId: assetId, filePath: filePath)

        // ── Build time range ─────────────────────────────────
        let startTime = CMTime(value: CMTimeValue(startMs), timescale: 1000)
        let endTime = CMTime(value: CMTimeValue(endMs), timescale: 1000)
        let timeRange = CMTimeRange(start: startTime, end: endTime)

        // ── Configure export session ─────────────────────────
        guard let exportSession = AVAssetExportSession(
            asset: avAsset,
            presetName: AVAssetExportPresetPassthrough
        ) else {
            // Passthrough not supported — fall back to H.264
            return try await exportWithH264(
                avAsset: avAsset,
                timeRange: timeRange,
                outputPath: outputPath,
                startMs: startMs,
                endMs: endMs
            )
        }

        let outputURL = URL(fileURLWithPath: outputPath)

        // Remove existing file if present
        if FileManager.default.fileExists(atPath: outputPath) {
            try FileManager.default.removeItem(at: outputURL)
        }

        exportSession.outputURL = outputURL
        exportSession.outputFileType = .mp4
        exportSession.timeRange = timeRange
        exportSession.shouldOptimizeForNetworkUse = true

        // ── Export ───────────────────────────────────────────
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            exportSession.exportAsynchronously {
                switch exportSession.status {
                case .completed:
                    cont.resume()
                case .failed:
                    cont.resume(throwing: exportSession.error ?? NovaPluginError(
                        code: "TRIM_ERROR",
                        message: "Export failed with unknown error"
                    ))
                case .cancelled:
                    cont.resume(throwing: NovaPluginError(
                        code: "TRIM_ERROR",
                        message: "Export was cancelled"
                    ))
                default:
                    cont.resume(throwing: NovaPluginError(
                        code: "TRIM_ERROR",
                        message: "Export ended with unexpected status: \(exportSession.status.rawValue)"
                    ))
                }
            }
        }

        return try buildAssetMap(
            outputPath: outputPath,
            startMs: startMs,
            endMs: endMs
        )
    }

    // ─────────────────────────────────────────────────────────
    // H.264 fallback export
    // ─────────────────────────────────────────────────────────

    private func exportWithH264(
        avAsset: AVAsset,
        timeRange: CMTimeRange,
        outputPath: String,
        startMs: Int,
        endMs: Int
    ) async throws -> [String: Any?] {
        guard let exportSession = AVAssetExportSession(
            asset: avAsset,
            presetName: AVAssetExportPreset1920x1080
        ) else {
            throw NovaPluginError(
                code: "TRIM_ERROR",
                message: "Could not create AVAssetExportSession"
            )
        }

        let outputURL = URL(fileURLWithPath: outputPath)

        if FileManager.default.fileExists(atPath: outputPath) {
            try FileManager.default.removeItem(at: outputURL)
        }

        exportSession.outputURL = outputURL
        exportSession.outputFileType = .mp4
        exportSession.timeRange = timeRange
        exportSession.shouldOptimizeForNetworkUse = true

        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            exportSession.exportAsynchronously {
                switch exportSession.status {
                case .completed:
                    cont.resume()
                case .failed:
                    cont.resume(throwing: exportSession.error ?? NovaPluginError(
                        code: "TRIM_ERROR",
                        message: "H.264 export failed"
                    ))
                case .cancelled:
                    cont.resume(throwing: NovaPluginError(
                        code: "TRIM_ERROR",
                        message: "H.264 export was cancelled"
                    ))
                default:
                    cont.resume(throwing: NovaPluginError(
                        code: "TRIM_ERROR",
                        message: "H.264 export unexpected status"
                    ))
                }
            }
        }

        return try buildAssetMap(
            outputPath: outputPath,
            startMs: startMs,
            endMs: endMs
        )
    }

    // ─────────────────────────────────────────────────────────
    // Source resolution
    // ─────────────────────────────────────────────────────────

    private func resolveAVAsset(
        assetId: String,
        filePath: String
    ) async throws -> AVAsset {
        // 1. Try Photos library lookup
        let fetchResult = PHAsset.fetchAssets(
            withLocalIdentifiers: [assetId],
            options: nil
        )

        if let phAsset = fetchResult.firstObject, phAsset.mediaType == .video {
            return try await withCheckedThrowingContinuation { continuation in
                let options = PHVideoRequestOptions()
                options.deliveryMode = .highQualityFormat
                options.isNetworkAccessAllowed = true

                PHImageManager.default().requestAVAsset(
                    forVideo: phAsset,
                    options: options
                ) { avAsset, _, info in
                    if let error = info?[PHImageErrorKey] as? Error {
                        continuation.resume(throwing: error)
                        return
                    }
                    guard let avAsset = avAsset else {
                        continuation.resume(throwing: NovaPluginError(
                            code: "TRIM_ERROR",
                            message: "Could not retrieve AVAsset for PHAsset \(assetId)"
                        ))
                        return
                    }
                    continuation.resume(returning: avAsset)
                }
            }
        }

        // 2. Fall back to direct file path
        let url: URL
        if filePath.hasPrefix("phasset://") {
            throw NovaPluginError(
                code: "TRIM_ERROR",
                message: "PHAsset \(assetId) not found in library"
            )
        } else if filePath.hasPrefix("content://") || filePath.hasPrefix("file://") {
            url = URL(string: filePath)!
        } else {
            url = URL(fileURLWithPath: filePath)
        }

        guard FileManager.default.fileExists(atPath: url.path) else {
            throw NovaPluginError(
                code: "TRIM_ERROR",
                message: "Video file not found at \(url.path)"
            )
        }

        return AVURLAsset(url: url)
    }

    // ─────────────────────────────────────────────────────────
    // Result map
    // ─────────────────────────────────────────────────────────

    private func buildAssetMap(
        outputPath: String,
        startMs: Int,
        endMs: Int
    ) throws -> [String: Any?] {
        let outputURL = URL(fileURLWithPath: outputPath)

        guard FileManager.default.fileExists(atPath: outputPath) else {
            throw NovaPluginError(
                code: "TRIM_ERROR",
                message: "Output file not found at \(outputPath)"
            )
        }

        let fileSize = (try? outputURL.resourceValues(
            forKeys: [.fileSizeKey]
        ))?.fileSize ?? 0

        let avAsset = AVURLAsset(url: outputURL)
        let durationMs = endMs - startMs

        var width = 0
        var height = 0
        if let track = avAsset.tracks(withMediaType: .video).first {
            let size = track.naturalSize.applying(track.preferredTransform)
            width = Int(abs(size.width))
            height = Int(abs(size.height))
        }

        let fileName = outputURL.lastPathComponent
        let now = Int(Date().timeIntervalSince1970 * 1000)

        return [
            "id": (outputURL.deletingPathExtension().lastPathComponent),
            "type": "video",
            "fileName": fileName,
            "filePath": outputPath,
            "fileSize": fileSize,
            "width": width,
            "height": height,
            "durationMs": durationMs,
            "createdAt": now,
            "modifiedAt": now,
            "albumName": "",
            "mimeType": "video/mp4",
            "isFromCamera": false,
        ]
    }
}