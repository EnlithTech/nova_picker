import AVFoundation
import UIKit

class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {

    /// Called once with either the asset map or an error.
    private let completion: (Result<[String: Any?], Error>) -> Void

    init(completion: @escaping (Result<[String: Any?], Error>) -> Void) {
        self.completion = completion
    }

    // ─────────────────────────────────────────────────────────
    // AVCapturePhotoCaptureDelegate
    // ─────────────────────────────────────────────────────────

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        if let error = error {
            completion(.failure(error))
            return
        }

        // ── Get JPEG data ────────────────────────────────────
        guard let photoData = photo.fileDataRepresentation() else {
            completion(.failure(NovaPluginError(
                code: "CAMERA_ERROR",
                message: "Photo capture produced no data"
            )))
            return
        }

        // ── Correct orientation ──────────────────────────────
        let correctedData = correctOrientation(data: photoData) ?? photoData

        // ── Write to temp file ───────────────────────────────
        let timestamp = Int(Date().timeIntervalSince1970 * 1000)
        let fileName = "nova_photo_\(timestamp).jpg"
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(fileName)

        do {
            try correctedData.write(to: outputURL, options: .atomic)
        } catch {
            completion(.failure(error))
            return
        }

        // ── Read image dimensions ────────────────────────────
        var width = 0
        var height = 0
        if let image = UIImage(data: correctedData) {
            width = Int(image.size.width * image.scale)
            height = Int(image.size.height * image.scale)
        }

        // ── Build asset map ──────────────────────────────────
        let assetMap: [String: Any?] = [
            "id": fileName,
            "type": "image",
            "fileName": fileName,
            "filePath": outputURL.path,
            "fileSize": correctedData.count,
            "width": width,
            "height": height,
            "durationMs": nil,
            "createdAt": Int(Date().timeIntervalSince1970 * 1000),
            "modifiedAt": Int(Date().timeIntervalSince1970 * 1000),
            "albumName": "Camera",
            "mimeType": "image/jpeg",
            "isFromCamera": true,
        ]

        completion(.success(assetMap))
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
        error: Error?
    ) {
        if let error = error {
            completion(.failure(error))
        }
    }

    // ─────────────────────────────────────────────────────────
    // Orientation correction
    // ─────────────────────────────────────────────────────────

    /// Re-draws the JPEG so that the EXIF orientation tag is baked
    /// into the pixel data. This ensures the image displays correctly
    /// in all contexts regardless of EXIF support.
    private func correctOrientation(data: Data) -> Data? {
        guard let image = UIImage(data: data) else { return nil }

        // If the orientation is already up, no correction needed
        guard image.imageOrientation != .up else { return data }

        UIGraphicsBeginImageContextWithOptions(image.size, false, image.scale)
        defer { UIGraphicsEndImageContext() }

        image.draw(in: CGRect(origin: .zero, size: image.size))
        let normalised = UIGraphicsGetImageFromCurrentImageContext()

        return normalised?.jpegData(compressionQuality: 0.95)
    }
}