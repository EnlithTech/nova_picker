import Flutter
import UIKit
import Photos

public class NovaPickerPlugin: NSObject, FlutterPlugin {

    // ── Channels ──────────────────────────────────────────────
    private var mediaChannel: FlutterMethodChannel?
    private var cameraChannel: FlutterMethodChannel?

    // ── Components ────────────────────────────────────────────
    private let thumbnailCache = ThumbnailCache()
    private lazy var thumbnailProvider = ThumbnailProvider(cache: thumbnailCache)
    private lazy var photoLibraryRepository = PhotoLibraryRepository(
        thumbnailProvider: thumbnailProvider
    )
    private lazy var videoTrimmer = VideoTrimmer()
    private var cameraSessionManager: CameraSessionManager?
    // ── Flutter texture registry ──────────────────────────────
    private var textureRegistry: FlutterTextureRegistry?

    // ─────────────────────────────────────────────────────────
    // Registration
    // ─────────────────────────────────────────────────────────

    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = NovaPickerPlugin()

        let mediaChannel = FlutterMethodChannel(
            name: ChannelNames.media,
            binaryMessenger: registrar.messenger()
        )
        let cameraChannel = FlutterMethodChannel(
            name: ChannelNames.camera,
            binaryMessenger: registrar.messenger()
        )

        instance.mediaChannel = mediaChannel
        instance.cameraChannel = cameraChannel
        instance.textureRegistry = registrar.textures()

        registrar.addMethodCallDelegate(instance, channel: mediaChannel)
        registrar.addMethodCallDelegate(instance, channel: cameraChannel)
    }

    // ─────────────────────────────────────────────────────────
    // Method call handler
    // ─────────────────────────────────────────────────────────

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]

        Task {
            do {
                switch call.method {

                // ── Media ────────────────────────────────────
                case MediaMethods.checkPermission:
                    try await handleCheckPermission(args: args, result: result)
                case MediaMethods.requestPermission:
                    try await handleRequestPermission(args: args, result: result)
                case MediaMethods.fetchAssets:
                    try await handleFetchAssets(args: args, result: result)
                case MediaMethods.fetchFolders:
                    try await handleFetchFolders(args: args, result: result)
                case MediaMethods.fetchThumbnail:
                    try await handleFetchThumbnail(args: args, result: result)
                case MediaMethods.fetchVideoFrames:
                    try await handleFetchVideoFrames(args: args, result: result)
                case MediaMethods.trimVideo:
                    try await handleTrimVideo(args: args, result: result)
                case MediaMethods.saveToLibrary:
                    try await handleSaveToLibrary(args: args, result: result)
                case MediaMethods.evictThumbnailCache:
                    try await handleEvictThumbnailCache(args: args, result: result)
                case MediaMethods.clearThumbnailCache:
                    await handleClearThumbnailCache(result: result)

                // ── Camera ───────────────────────────────────
                case CameraMethods.checkPermission:
                    try await handleCameraCheckPermission(result: result)
                case CameraMethods.requestPermission:
                    try await handleCameraRequestPermission(result: result)
                case CameraMethods.initialise:
                    try await handleCameraInitialise(args: args, result: result)
                case CameraMethods.dispose:
                    await handleCameraDispose(result: result)
                case CameraMethods.capturePhoto:
                    try await handleCameraCapturePhoto(args: args, result: result)
                case CameraMethods.startRecording:
                    try await handleCameraStartRecording(args: args, result: result)
                case CameraMethods.stopRecording:
                    try await handleCameraStopRecording(result: result)
                case CameraMethods.flipLens:
                    try await handleCameraFlipLens(result: result)
                case CameraMethods.setFlash:
                    try await handleCameraSetFlash(args: args, result: result)
                case CameraMethods.setZoom:
                    try await handleCameraSetZoom(args: args, result: result)
                case CameraMethods.setFocus:
                    try await handleCameraSetFocus(args: args, result: result)
                case CameraMethods.adjustExposure:
                    try await handleCameraAdjustExposure(args: args, result: result)
                case CameraMethods.setAspectRatio:
                    try await handleCameraSetAspectRatio(args: args, result: result)
                case CameraMethods.resetFocus:
                    try await handleCameraResetFocus(result: result)

                default:
                    result(FlutterMethodNotImplemented)
                }
            } catch let error as NovaPluginError {
                result(FlutterError(
                    code: error.code,
                    message: error.message,
                    details: nil
                ))
            } catch {
                result(FlutterError(
                    code: ErrorCodes.unexpected,
                    message: error.localizedDescription,
                    details: nil
                ))
            }
        }
    }

    // ─────────────────────────────────────────────────────────
    // Media handlers
    // ─────────────────────────────────────────────────────────

    private func handleCheckPermission(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        let mediaType = args["mediaType"] as? String ?? "mixed"
        let status = await photoLibraryRepository.checkPermission(mediaType: mediaType)
        result(status)
    }

    private func handleRequestPermission(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        let mediaType = args["mediaType"] as? String ?? "mixed"
        let status = await photoLibraryRepository.requestPermission(mediaType: mediaType)
        result(status)
    }

    private func handleFetchAssets(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        let folderId = args["folderId"] as? String
        let mediaType = args["mediaType"] as? String ?? "mixed"
        let hdOnly = args["hdOnly"] as? Bool ?? false
        let page = args["page"] as? Int ?? 0
        let pageSize = args["pageSize"] as? Int ?? 60

        let assets = try await photoLibraryRepository.fetchAssets(
            folderId: folderId,
            mediaType: mediaType,
            hdOnly: hdOnly,
            page: page,
            pageSize: pageSize
        )
        result(assets)
    }

    private func handleFetchFolders(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        let mediaType = args["mediaType"] as? String ?? "mixed"
        let folders = try await photoLibraryRepository.fetchFolders(mediaType: mediaType)
        result(folders)
    }

    private func handleFetchThumbnail(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        guard let assetId = args["assetId"] as? String else {
            throw NovaPluginError(code: ErrorCodes.invalidArgs, message: "assetId is required")
        }
        let assetType = args["assetType"] as? String ?? "image"
        let width = args["width"] as? Int ?? 256
        let height = args["height"] as? Int ?? 256

        let bytes = try await thumbnailProvider.getThumbnail(
            assetId: assetId,
            isVideo: assetType == "video",
            width: width,
            height: height
        )
        result(bytes)
    }

    private func handleFetchVideoFrames(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        guard let assetId = args["assetId"] as? String else {
            throw NovaPluginError(code: ErrorCodes.invalidArgs, message: "assetId is required")
        }
        let frameCount = args["frameCount"] as? Int ?? 10
        let width = args["width"] as? Int ?? 100
        let height = args["height"] as? Int ?? 56

        let frames = try await thumbnailProvider.getVideoFrames(
            assetId: assetId,
            frameCount: frameCount,
            width: width,
            height: height
        )
        result(frames)
    }

    private func handleTrimVideo(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        guard let assetId = args["assetId"] as? String else {
            throw NovaPluginError(code: ErrorCodes.invalidArgs, message: "assetId is required")
        }
        guard let filePath = args["filePath"] as? String else {
            throw NovaPluginError(code: ErrorCodes.invalidArgs, message: "filePath is required")
        }
        guard let endMs = args["endMs"] as? Int else {
            throw NovaPluginError(code: ErrorCodes.invalidArgs, message: "endMs is required")
        }
        let startMs = args["startMs"] as? Int ?? 0
        guard let outputPath = args["outputPath"] as? String else {
            throw NovaPluginError(code: ErrorCodes.invalidArgs, message: "outputPath is required")
        }

        let assetMap = try await videoTrimmer.trimVideo(
            assetId: assetId,
            filePath: filePath,
            startMs: startMs,
            endMs: endMs,
            outputPath: outputPath
        )
        result(assetMap)
    }

    private func handleSaveToLibrary(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        guard let filePath = args["filePath"] as? String else {
            throw NovaPluginError(code: ErrorCodes.invalidArgs, message: "filePath is required")
        }
        let mediaType = args["mediaType"] as? String ?? "image"
        let assetMap = try await photoLibraryRepository.saveToLibrary(
            filePath: filePath,
            mediaType: mediaType
        )
        result(assetMap)
    }

    private func handleEvictThumbnailCache(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        guard let assetId = args["assetId"] as? String else {
            throw NovaPluginError(code: ErrorCodes.invalidArgs, message: "assetId is required")
        }
        await thumbnailCache.evict(assetId: assetId)
        result(nil)
    }

    private func handleClearThumbnailCache(result: @escaping FlutterResult) async {
        await thumbnailCache.clearAll()
        result(nil)
    }

    // ─────────────────────────────────────────────────────────
    // Camera handlers
    // ─────────────────────────────────────────────────────────

    private func handleCameraCheckPermission(
        result: @escaping FlutterResult
    ) async throws {
        let manager = getOrCreateCameraManager()
        let status = await manager.checkPermission()
        result(status)
    }

    private func handleCameraRequestPermission(
        result: @escaping FlutterResult
    ) async throws {
        let manager = getOrCreateCameraManager()
        let status = await manager.requestPermission()
        result(status)
    }

    private func handleCameraInitialise(
    args: [String: Any],
    result: @escaping FlutterResult
) async throws {
    let lens = args["lens"] as? String ?? "rear"
    let quality = args["videoQuality"] as? String ?? "high"
    let manager = getOrCreateCameraManager()
    let textureId = try await manager.initialise(lens: lens, videoQuality: quality)
    result(textureId)
}

    private func handleCameraDispose(result: @escaping FlutterResult) async {
        await cameraSessionManager?.dispose()
        cameraSessionManager = nil
        result(nil)
    }

    private func handleCameraCapturePhoto(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        guard let manager = cameraSessionManager else {
            throw NovaPluginError(
                code: ErrorCodes.camera,
                message: "Camera not initialised"
            )
        }
        let flashMode = args["flashMode"] as? String
        let assetMap = try await manager.capturePhoto(flashMode: flashMode)
        result(assetMap)
    }

    private func handleCameraStartRecording(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        guard let manager = cameraSessionManager else {
            throw NovaPluginError(
                code: ErrorCodes.camera,
                message: "Camera not initialised"
            )
        }
        let maxDurationMs = args["maxDurationMs"] as? Int
        try await manager.startVideoRecording(maxDurationMs: maxDurationMs)
        result(nil)
    }

    private func handleCameraStopRecording(
        result: @escaping FlutterResult
    ) async throws {
        guard let manager = cameraSessionManager else {
            throw NovaPluginError(
                code: ErrorCodes.camera,
                message: "Camera not initialised"
            )
        }
        let assetMap = try await manager.stopVideoRecording()
        result(assetMap)
    }

    private func handleCameraFlipLens(
    result: @escaping FlutterResult
) async throws {
    guard let manager = cameraSessionManager else {
        throw NovaPluginError(code: ErrorCodes.camera, message: "Camera not initialised")
    }
    let textureId = try await manager.flipLens()
    result(textureId)
}

    private func handleCameraSetFlash(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        let mode = args["mode"] as? String ?? "off"
        cameraSessionManager?.setFlashMode(mode)
        result(nil)
    }

    private func handleCameraSetZoom(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        let level = args["level"] as? Double ?? 1.0
        cameraSessionManager?.setZoomLevel(Float(level))
        result(nil)
    }

    private func handleCameraSetFocus(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        let x = args["x"] as? Double ?? 0.5
        let y = args["y"] as? Double ?? 0.5
        try cameraSessionManager?.setFocusPoint(x: Float(x), y: Float(y))
        result(nil)
    }

    private func handleCameraAdjustExposure(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        let delta = args["delta"] as? Double ?? 0.0
        cameraSessionManager?.adjustExposure(Float(delta))
        result(nil)
    }

    private func handleCameraSetAspectRatio(
        args: [String: Any],
        result: @escaping FlutterResult
    ) async throws {
        let ratio = args["ratio"] as? String ?? "full"
        cameraSessionManager?.setAspectRatio(ratio)
        result(nil)
    }

    private func handleCameraResetFocus(
        result: @escaping FlutterResult
    ) async throws {
        cameraSessionManager?.resetToAutoFocus()
        result(nil)
    }

    // ─────────────────────────────────────────────────────────
    // Helpers
    // ─────────────────────────────────────────────────────────

    private func getOrCreateCameraManager() -> CameraSessionManager {
    if let existing = cameraSessionManager { return existing }
    guard let registry = textureRegistry else {
        fatalError("NovaPickerPlugin: textureRegistry not set — was register(with:) called?")
    }
    let manager = CameraSessionManager(
        textureRegistry: registry,
        thumbnailProvider: thumbnailProvider,
        thumbnailCache: thumbnailCache
    )
    cameraSessionManager = manager
    return manager
}

    // ─────────────────────────────────────────────────────────
    // Constants
    // ─────────────────────────────────────────────────────────

    enum ChannelNames {
        static let media = "com.novapicker/media"
        static let camera = "com.novapicker/camera"
    }

    enum MediaMethods {
        static let checkPermission = "checkPermission"
        static let requestPermission = "requestPermission"
        static let fetchAssets = "fetchAssets"
        static let fetchFolders = "fetchFolders"
        static let fetchThumbnail = "fetchThumbnail"
        static let fetchVideoFrames = "fetchVideoFrames"
        static let trimVideo = "trimVideo"
        static let saveToLibrary = "saveToLibrary"
        static let evictThumbnailCache = "evictThumbnailCache"
        static let clearThumbnailCache = "clearThumbnailCache"
    }

    enum CameraMethods {
        static let checkPermission = "camera.checkPermission"
        static let requestPermission = "camera.requestPermission"
        static let initialise = "camera.initialise"
        static let dispose = "camera.dispose"
        static let capturePhoto = "camera.capturePhoto"
        static let startRecording = "camera.startRecording"
        static let stopRecording = "camera.stopRecording"
        static let flipLens = "camera.flipLens"
        static let setFlash = "camera.setFlash"
        static let setZoom = "camera.setZoom"
        static let setFocus = "camera.setFocus"
        static let adjustExposure = "camera.adjustExposure"
        static let setAspectRatio = "camera.setAspectRatio"
        static let resetFocus = "camera.resetFocus"
    }

    enum ErrorCodes {
        static let unexpected = "UNEXPECTED_ERROR"
        static let noActivity = "NO_ACTIVITY"
        static let invalidArgs = "INVALID_ARGUMENTS"
        static let camera = "CAMERA_ERROR"
        static let permission = "PERMISSION_DENIED"
        static let notFound = "ASSET_NOT_FOUND"
        static let trim = "TRIM_ERROR"
    }
}

// ─────────────────────────────────────────────────────────────
// Internal error type
// ─────────────────────────────────────────────────────────────

struct NovaPluginError: Error {
    let code: String
    let message: String
}