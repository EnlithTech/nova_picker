import AVFoundation
import Flutter
import UIKit
import Photos

class CameraSessionManager {

    // ── Session ───────────────────────────────────────────────
    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.novapicker.camera.session")

    // ── Inputs ────────────────────────────────────────────────
    private var videoInput: AVCaptureDeviceInput?
    private var audioInput: AVCaptureDeviceInput?

    // ── Outputs ───────────────────────────────────────────────
    private let photoOutput = AVCapturePhotoOutput()
    private let movieOutput = AVCaptureMovieFileOutput()

    // ── Delegates ─────────────────────────────────────────────
    private var photoDelegate: PhotoCaptureDelegate?
    private var videoDelegate: VideoRecordingDelegate?

    // ── Flutter texture ───────────────────────────────────────
    // The registry is supplied once by the plugin and kept for
    // the lifetime of this manager.
    private let textureRegistry: FlutterTextureRegistry
    private var textureId: Int64 = -1
    private var previewLayer: AVCaptureVideoPreviewLayer?
    // The pixel buffer vended to Flutter on each frame
    private var latestPixelBuffer: CVPixelBuffer?
    // Custom FlutterTexture that serves camera frames to the engine
    private lazy var cameraTexture: NovaCameraTexture = NovaCameraTexture(
        manager: self
    )

    // ── State ─────────────────────────────────────────────────
    private var currentLens: String = "rear"
    private var currentFlashMode: String = "off"
    private var currentAspectRatio: String = "full"
    private var currentVideoQuality: String = "high"
    private(set) var isInitialised: Bool = false

    // ── Dependencies ──────────────────────────────────────────
    private let thumbnailProvider: ThumbnailProvider
    private let thumbnailCache: ThumbnailCache

    init(
        textureRegistry: FlutterTextureRegistry,
        thumbnailProvider: ThumbnailProvider,
        thumbnailCache: ThumbnailCache
    ) {
        self.textureRegistry = textureRegistry
        self.thumbnailProvider = thumbnailProvider
        self.thumbnailCache = thumbnailCache
    }

    // ─────────────────────────────────────────────────────────
    // Permission
    // ─────────────────────────────────────────────────────────

    func checkPermission() async -> String {
        let cameraStatus = AVCaptureDevice.authorizationStatus(for: .video)
        let audioStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        return (cameraStatus == .authorized && audioStatus == .authorized)
            ? "granted" : "denied"
    }

    func requestPermission() async -> String {
        let cameraGranted = await AVCaptureDevice.requestAccess(for: .video)
        let audioGranted = await AVCaptureDevice.requestAccess(for: .audio)
        return (cameraGranted && audioGranted) ? "granted" : "denied"
    }

    // ─────────────────────────────────────────────────────────
    // Lifecycle
    // ─────────────────────────────────────────────────────────

    /// Configures the capture session and registers a Flutter texture.
    ///
    /// Returns the **texture ID** that Dart passes to `Texture(textureId:)`.
    func initialise(lens: String, videoQuality: String) async throws -> Int64 {
        currentLens = lens
        currentVideoQuality = videoQuality

        // Unregister any previous texture
        if textureId != -1 {
            textureRegistry.unregisterTexture(textureId)
            textureId = -1
        }

        // Register the new texture — must happen on the main thread
        let registeredId: Int64 = await MainActor.run {
            textureRegistry.register(cameraTexture)
        }
        textureId = registeredId

        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, Error>) in
            sessionQueue.async { [weak self] in
                guard let self = self else {
                    continuation.resume(throwing: NovaPluginError(
                        code: "CAMERA_ERROR", message: "Session manager deallocated"
                    ))
                    return
                }
                do {
                    try self.configureSession(lens: lens, videoQuality: videoQuality)
                    self.session.startRunning()
                    self.isInitialised = true
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }

        return registeredId
    }

    func dispose() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            sessionQueue.async { [weak self] in
                self?.session.stopRunning()
                self?.isInitialised = false
                continuation.resume()
            }
        }
        if textureId != -1 {
            textureRegistry.unregisterTexture(textureId)
            textureId = -1
        }
    }

    // Called by NovaCameraTexture.copyPixelBuffer() on each frame request
    func currentPixelBuffer() -> CVPixelBuffer? {
        return latestPixelBuffer
    }

    // Called from the video data output delegate on each sample buffer
    func updatePixelBuffer(_ pixelBuffer: CVPixelBuffer) {
        latestPixelBuffer = pixelBuffer
        if textureId != -1 {
            textureRegistry.textureFrameAvailable(textureId)
        }
    }

    // ─────────────────────────────────────────────────────────
    // Session configuration
    // ─────────────────────────────────────────────────────────

    private func configureSession(lens: String, videoQuality: String) throws {
        session.beginConfiguration()
        defer { session.commitConfiguration() }

        let preset = sessionPreset(for: videoQuality)
        if session.canSetSessionPreset(preset) {
            session.sessionPreset = preset
        } else {
            session.sessionPreset = .high
        }

        session.inputs.forEach { session.removeInput($0) }
        session.outputs.forEach { session.removeOutput($0) }

        let position: AVCaptureDevice.Position = lens == "front" ? .front : .back
        guard let videoDevice = AVCaptureDevice.default(
            .builtInWideAngleCamera, for: .video, position: position
        ) else {
            throw NovaPluginError(code: "CAMERA_ERROR", message: "No camera found")
        }

        let vInput = try AVCaptureDeviceInput(device: videoDevice)
        guard session.canAddInput(vInput) else {
            throw NovaPluginError(code: "CAMERA_ERROR", message: "Cannot add video input")
        }
        session.addInput(vInput)
        videoInput = vInput

        if let audioDevice = AVCaptureDevice.default(for: .audio) {
            if let aInput = try? AVCaptureDeviceInput(device: audioDevice),
               session.canAddInput(aInput) {
                session.addInput(aInput)
                audioInput = aInput
            }
        }

        // ── Photo output ─────────────────────────────────────
        if session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
            photoOutput.isHighResolutionCaptureEnabled = true
            if #available(iOS 16.0, *) {
                photoOutput.maxPhotoDimensions =
                    videoDevice.activeFormat.supportedMaxPhotoDimensions.last
                    ?? CMVideoDimensions(width: 4032, height: 3024)
            }
        }

        // ── Movie output ─────────────────────────────────────
        if session.canAddOutput(movieOutput) {
            session.addOutput(movieOutput)
        }

        // ── Video data output — feeds Flutter Texture frames ─
        let videoDataOutput = AVCaptureVideoDataOutput()
        videoDataOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String:
                kCVPixelFormatType_32BGRA
        ]
        videoDataOutput.setSampleBufferDelegate(
            VideoDataOutputDelegate(manager: self),
            queue: sessionQueue
        )
        videoDataOutput.alwaysDiscardsLateVideoFrames = true
        if session.canAddOutput(videoDataOutput) {
            session.addOutput(videoDataOutput)
        }
    }

    private func sessionPreset(for quality: String) -> AVCaptureSession.Preset {
        switch quality {
        case "max":    return .hd4K3840x2160
        case "high":   return .hd1920x1080
        case "medium": return .hd1280x720
        case "low":    return .vga640x480
        default:       return .hd1920x1080
        }
    }

    // ─────────────────────────────────────────────────────────
    // Photo capture
    // ─────────────────────────────────────────────────────────

    func capturePhoto(flashMode: String?) async throws -> [String: Any?] {
        guard isInitialised else {
            throw NovaPluginError(code: "CAMERA_ERROR", message: "Camera not initialised")
        }
        return try await withCheckedThrowingContinuation { continuation in
            let settings = AVCapturePhotoSettings()
            let effectiveFlash = flashMode ?? currentFlashMode
            if photoOutput.supportedFlashModes.contains(.on) {
                settings.flashMode = flashModeValue(effectiveFlash)
            }
            let delegate = PhotoCaptureDelegate { result in
                continuation.resume(with: result)
            }
            photoDelegate = delegate
            photoOutput.capturePhoto(with: settings, delegate: delegate)
        }
    }

    // ─────────────────────────────────────────────────────────
    // Video recording
    // ─────────────────────────────────────────────────────────

    func startVideoRecording(maxDurationMs: Int?) async throws {
        guard isInitialised else {
            throw NovaPluginError(code: "CAMERA_ERROR", message: "Camera not initialised")
        }
        guard !movieOutput.isRecording else {
            throw NovaPluginError(code: "CAMERA_ERROR", message: "Already recording")
        }
        let outputURL = buildOutputURL(prefix: "nova_video_", ext: "mp4")
        if let maxMs = maxDurationMs, maxMs > 0 {
            movieOutput.maxRecordedDuration = CMTime(
                value: CMTimeValue(maxMs), timescale: 1000
            )
        } else {
            movieOutput.maxRecordedDuration = .invalid
        }
        let delegate = VideoRecordingDelegate()
        videoDelegate = delegate
        movieOutput.startRecording(to: outputURL, recordingDelegate: delegate)
    }

    func stopVideoRecording() async throws -> [String: Any?] {
        guard movieOutput.isRecording else {
            throw NovaPluginError(code: "CAMERA_ERROR", message: "Not recording")
        }
        guard let delegate = videoDelegate else {
            throw NovaPluginError(code: "CAMERA_ERROR", message: "No recording delegate")
        }
        return try await withCheckedThrowingContinuation { continuation in
            delegate.completion = { result in continuation.resume(with: result) }
            self.movieOutput.stopRecording()
        }
    }

    // ─────────────────────────────────────────────────────────
    // Controls
    // ─────────────────────────────────────────────────────────

    func flipLens() async throws -> Int64 {
        let newLens = currentLens == "rear" ? "front" : "rear"
        currentLens = newLens
        return try await initialise(lens: newLens, videoQuality: currentVideoQuality)
    }

    func setFlashMode(_ mode: String) {
        currentFlashMode = mode
        guard let device = videoInput?.device, device.hasTorch else { return }
        try? device.lockForConfiguration()
        if mode == "torch" {
            try? device.setTorchModeOn(level: 1.0)
        } else {
            device.torchMode = .off
        }
        device.unlockForConfiguration()
    }

    func setZoomLevel(_ level: Float) {
        guard let device = videoInput?.device else { return }
        let maxZoom = Float(device.activeFormat.videoMaxZoomFactor)
        let clamped = min(max(level, 1.0), maxZoom)
        try? device.lockForConfiguration()
        device.videoZoomFactor = CGFloat(clamped)
        device.unlockForConfiguration()
    }

    func setFocusPoint(x: Float, y: Float) throws {
        guard let device = videoInput?.device,
              device.isFocusPointOfInterestSupported else { return }
        let point = CGPoint(x: CGFloat(x), y: CGFloat(y))
        try device.lockForConfiguration()
        device.focusPointOfInterest = point
        device.focusMode = .autoFocus
        if device.isExposurePointOfInterestSupported {
            device.exposurePointOfInterest = point
            device.exposureMode = .autoExpose
        }
        device.unlockForConfiguration()
    }

    func adjustExposure(_ delta: Float) {
        guard let device = videoInput?.device else { return }
        let newBias = min(
            max(device.exposureTargetBias + delta,
                device.minExposureTargetBias),
            device.maxExposureTargetBias
        )
        try? device.lockForConfiguration()
        device.setExposureTargetBias(newBias)
        device.unlockForConfiguration()
    }

    func setAspectRatio(_ ratio: String) { currentAspectRatio = ratio }

    func resetToAutoFocus() {
        guard let device = videoInput?.device else { return }
        try? device.lockForConfiguration()
        if device.isFocusModeSupported(.continuousAutoFocus) {
            device.focusMode = .continuousAutoFocus
        }
        if device.isExposureModeSupported(.continuousAutoExposure) {
            device.exposureMode = .continuousAutoExposure
        }
        device.videoZoomFactor = 1.0
        device.setExposureTargetBias(0.0)
        device.unlockForConfiguration()
    }

    // ─────────────────────────────────────────────────────────
    // Helpers
    // ─────────────────────────────────────────────────────────

    private func flashModeValue(_ mode: String) -> AVCaptureDevice.FlashMode {
        switch mode {
        case "on":   return .on
        case "auto": return .auto
        default:     return .off
        }
    }

    private func buildOutputURL(prefix: String, ext: String) -> URL {
        let timestamp = Int(Date().timeIntervalSince1970 * 1000)
        return FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)\(timestamp).\(ext)")
    }
}

// ─────────────────────────────────────────────────────────────
// FlutterTexture — vends pixel buffers to the Flutter engine
// ─────────────────────────────────────────────────────────────

private class NovaCameraTexture: NSObject, FlutterTexture {
    private weak var manager: CameraSessionManager?
    init(manager: CameraSessionManager) { self.manager = manager }

    func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
        guard let buffer = manager?.currentPixelBuffer() else { return nil }
        return Unmanaged.passRetained(buffer)
    }
}

// ─────────────────────────────────────────────────────────────
// AVCaptureVideoDataOutputSampleBufferDelegate
// ─────────────────────────────────────────────────────────────

private class VideoDataOutputDelegate: NSObject,
    AVCaptureVideoDataOutputSampleBufferDelegate {

    private weak var manager: CameraSessionManager?
    init(manager: CameraSessionManager) { self.manager = manager }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            return
        }
        manager?.updatePixelBuffer(pixelBuffer)
    }
}