import AVFoundation
import UIKit

class VideoRecordingDelegate: NSObject, AVCaptureFileOutputRecordingDelegate {

    /// Set by [CameraSessionManager] just before calling
    /// [AVCaptureMovieFileOutput.stopRecording].
    /// Called once with either the asset map or an error.
    var completion: ((Result<[String: Any?], Error>) -> Void)?

    // ─────────────────────────────────────────────────────────
    // AVCaptureFileOutputRecordingDelegate
    // ─────────────────────────────────────────────────────────

    func fileOutput(
        _ output: AVCaptureFileOutput,
        didStartRecordingTo fileURL: URL,
        from connections: [AVCaptureConnection]
    ) {
        // Recording has started — no action needed here.
        // The duration timer is managed in the Dart layer.
    }

    func fileOutput(
        _ output: AVCaptureFileOutput,
        didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection],
        error: Error?
    ) {
        // AVFoundation may pass a non-nil error even on success
        // when the recording was stopped normally (e.g. max duration
        // reached). We check the specific error code to distinguish
        // a real failure from a normal stop.
        if let error = error as NSError? {
            let isNormalStop =
                error.domain == AVFoundationErrorDomain &&
                error.code == AVError.Code.sessionWasInterrupted.rawValue

            let maxDurationReached =
                error.domain == AVFoundationErrorDomain &&
                error.code == AVError.Code.maximumDurationReached.rawValue

            if !isNormalStop && !maxDurationReached {
                completion?(.failure(error))
                return
            }
        }

        // ── Verify the output file exists ────────────────────
        guard FileManager.default.fileExists(atPath: outputFileURL.path) else {
            completion?(.failure(NovaPluginError(
                code: "CAMERA_ERROR",
                message: "Recorded video file not found at \(outputFileURL.path)"
            )))
            return
        }

        // ── Read video metadata ──────────────────────────────
        let asset = AVURLAsset(url: outputFileURL)
        let durationMs = Int(CMTimeGetSeconds(asset.duration) * 1000)

        var width = 0
        var height = 0

        if let videoTrack = asset.tracks(withMediaType: .video).first {
            let size = videoTrack.naturalSize
                .applying(videoTrack.preferredTransform)
            width = Int(abs(size.width))
            height = Int(abs(size.height))
        }

        // ── Read file size ───────────────────────────────────
        let fileSize = (try? outputFileURL.resourceValues(
            forKeys: [.fileSizeKey]
        ))?.fileSize ?? 0

        let fileName = outputFileURL.lastPathComponent
        let now = Int(Date().timeIntervalSince1970 * 1000)

        // ── Build asset map ──────────────────────────────────
        let assetMap: [String: Any?] = [
            "id": fileName,
            "type": "video",
            "fileName": fileName,
            "filePath": outputFileURL.path,
            "fileSize": fileSize,
            "width": width,
            "height": height,
            "durationMs": durationMs,
            "createdAt": now,
            "modifiedAt": now,
            "albumName": "Camera",
            "mimeType": "video/mp4",
            "isFromCamera": true,
        ]

        completion?(.success(assetMap))
    }
}