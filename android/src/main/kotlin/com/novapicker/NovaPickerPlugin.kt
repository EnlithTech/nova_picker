package com.novapicker

import android.app.Activity
import android.content.Context
import androidx.annotation.NonNull
import com.novapicker.camera.CameraController
import com.novapicker.cache.ThumbnailCache
import com.novapicker.media.MediaStoreRepository
import com.novapicker.media.ThumbnailProvider
import com.novapicker.media.MediaTrimmer
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import io.flutter.view.TextureRegistry
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

class NovaPickerPlugin : FlutterPlugin, ActivityAware, MethodCallHandler {

    // ── Channels ──────────────────────────────────────────────
    private lateinit var mediaChannel: MethodChannel
    private lateinit var cameraChannel: MethodChannel

    // ── Context & Activity ────────────────────────────────────
    private lateinit var applicationContext: Context
    private var activity: Activity? = null

    // ── Flutter texture registry ──────────────────────────────
    private var textureRegistry: TextureRegistry? = null

    // ── Coroutine scope ───────────────────────────────────────
    private val pluginScope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    // ── Components ────────────────────────────────────────────
    private lateinit var thumbnailCache: ThumbnailCache
    private lateinit var thumbnailProvider: ThumbnailProvider
    private lateinit var mediaStoreRepository: MediaStoreRepository
    private lateinit var mediaTrimmer: MediaTrimmer
    private var cameraController: CameraController? = null

    // ─────────────────────────────────────────────────────────
    // FlutterPlugin
    // ─────────────────────────────────────────────────────────

    override fun onAttachedToEngine(
        @NonNull flutterPluginBinding: FlutterPlugin.FlutterPluginBinding
    ) {
        applicationContext = flutterPluginBinding.applicationContext
        textureRegistry = flutterPluginBinding.textureRegistry

        thumbnailCache = ThumbnailCache(applicationContext)
        thumbnailProvider = ThumbnailProvider(applicationContext, thumbnailCache)
        mediaStoreRepository = MediaStoreRepository(applicationContext, thumbnailProvider)
        mediaTrimmer = MediaTrimmer(applicationContext)

        mediaChannel = MethodChannel(
            flutterPluginBinding.binaryMessenger, MEDIA_CHANNEL
        )
        mediaChannel.setMethodCallHandler(this)

        cameraChannel = MethodChannel(
            flutterPluginBinding.binaryMessenger, CAMERA_CHANNEL
        )
        cameraChannel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(
        @NonNull binding: FlutterPlugin.FlutterPluginBinding
    ) {
        mediaChannel.setMethodCallHandler(null)
        cameraChannel.setMethodCallHandler(null)
        cameraController?.release()
        pluginScope.cancel()
    }

    // ─────────────────────────────────────────────────────────
    // ActivityAware
    // ─────────────────────────────────────────────────────────

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        rebuildCameraController(binding.activity)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        cameraController?.release()
        cameraController = null
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
        rebuildCameraController(binding.activity)
    }

    override fun onDetachedFromActivity() {
        cameraController?.release()
        cameraController = null
        activity = null
    }

    private fun rebuildCameraController(act: Activity) {
        cameraController?.release()
        val registry = textureRegistry ?: return
        cameraController = CameraController(
            context = applicationContext,
            activity = act,
            thumbnailProvider = thumbnailProvider,
            thumbnailCache = thumbnailCache,
            textureRegistry = registry,
        )
    }

    // ─────────────────────────────────────────────────────────
    // MethodCallHandler
    // ─────────────────────────────────────────────────────────

    override fun onMethodCall(call: MethodCall, result: Result) {
        pluginScope.launch {
            try {
                when (call.method) {
                    METHOD_CHECK_PERMISSION -> handleCheckPermission(call, result)
                    METHOD_REQUEST_PERMISSION -> handleRequestPermission(call, result)
                    METHOD_FETCH_ASSETS -> handleFetchAssets(call, result)
                    METHOD_FETCH_FOLDERS -> handleFetchFolders(call, result)
                    METHOD_FETCH_THUMBNAIL -> handleFetchThumbnail(call, result)
                    METHOD_FETCH_VIDEO_FRAMES -> handleFetchVideoFrames(call, result)
                    METHOD_TRIM_VIDEO -> handleTrimVideo(call, result)
                    METHOD_SAVE_TO_LIBRARY -> handleSaveToLibrary(call, result)
                    METHOD_EVICT_THUMBNAIL_CACHE -> handleEvictThumbnailCache(call, result)
                    METHOD_CLEAR_THUMBNAIL_CACHE -> handleClearThumbnailCache(call, result)
                    METHOD_CAMERA_CHECK_PERMISSION -> handleCameraCheckPermission(call, result)
                    METHOD_CAMERA_REQUEST_PERMISSION -> handleCameraRequestPermission(call, result)
                    METHOD_CAMERA_INITIALISE -> handleCameraInitialise(call, result)
                    METHOD_CAMERA_DISPOSE -> handleCameraDispose(call, result)
                    METHOD_CAMERA_CAPTURE_PHOTO -> handleCameraCapturePhoto(call, result)
                    METHOD_CAMERA_START_RECORDING -> handleCameraStartRecording(call, result)
                    METHOD_CAMERA_STOP_RECORDING -> handleCameraStopRecording(call, result)
                    METHOD_CAMERA_FLIP_LENS -> handleCameraFlipLens(call, result)
                    METHOD_CAMERA_SET_FLASH -> handleCameraSetFlash(call, result)
                    METHOD_CAMERA_SET_ZOOM -> handleCameraSetZoom(call, result)
                    METHOD_CAMERA_SET_FOCUS -> handleCameraSetFocus(call, result)
                    METHOD_CAMERA_ADJUST_EXPOSURE -> handleCameraAdjustExposure(call, result)
                    METHOD_CAMERA_SET_ASPECT_RATIO -> handleCameraSetAspectRatio(call, result)
                    METHOD_CAMERA_RESET_FOCUS -> handleCameraResetFocus(call, result)
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error(
                    ERROR_UNEXPECTED,
                    e.message ?: "Unexpected error",
                    e.stackTraceToString()
                )
            }
        }
    }

    // ─────────────────────────────────────────────────────────
    // Media handlers (unchanged)
    // ─────────────────────────────────────────────────────────

    private suspend fun handleCheckPermission(call: MethodCall, result: Result) {
        val mediaType = call.argument<String>("mediaType") ?: "mixed"
        result.success(mediaStoreRepository.checkPermission(mediaType))
    }

    private suspend fun handleRequestPermission(call: MethodCall, result: Result) {
        val act = activity ?: run { result.error(ERROR_NO_ACTIVITY, "No activity", null); return }
        val mediaType = call.argument<String>("mediaType") ?: "mixed"
        result.success(mediaStoreRepository.requestPermission(act, mediaType))
    }

    private suspend fun handleFetchAssets(call: MethodCall, result: Result) {
        val assets = mediaStoreRepository.fetchAssets(
            folderId = call.argument("folderId"),
            mediaType = call.argument<String>("mediaType") ?: "mixed",
            hdOnly = call.argument<Boolean>("hdOnly") ?: false,
            page = call.argument<Int>("page") ?: 0,
            pageSize = call.argument<Int>("pageSize") ?: 60,
        )
        result.success(assets)
    }

    private suspend fun handleFetchFolders(call: MethodCall, result: Result) {
        result.success(mediaStoreRepository.fetchFolders(
            call.argument<String>("mediaType") ?: "mixed"
        ))
    }

    private suspend fun handleFetchThumbnail(call: MethodCall, result: Result) {
        val assetId = call.argument<String>("assetId") ?: run {
            result.error(ERROR_INVALID_ARGS, "assetId required", null); return
        }
        result.success(thumbnailProvider.getThumbnail(
            assetId = assetId,
            isVideo = (call.argument<String>("assetType") ?: "image") == "video",
            width = call.argument<Int>("width") ?: 256,
            height = call.argument<Int>("height") ?: 256,
        ))
    }

    private suspend fun handleFetchVideoFrames(call: MethodCall, result: Result) {
        val assetId = call.argument<String>("assetId") ?: run {
            result.error(ERROR_INVALID_ARGS, "assetId required", null); return
        }
        result.success(thumbnailProvider.getVideoFrames(
            assetId = assetId,
            frameCount = call.argument<Int>("frameCount") ?: 10,
            width = call.argument<Int>("width") ?: 100,
            height = call.argument<Int>("height") ?: 56,
        ))
    }

    private suspend fun handleTrimVideo(call: MethodCall, result: Result) {
        val assetId = call.argument<String>("assetId") ?: run {
            result.error(ERROR_INVALID_ARGS, "assetId required", null); return
        }
        val filePath = call.argument<String>("filePath") ?: run {
            result.error(ERROR_INVALID_ARGS, "filePath required", null); return
        }
        val endMs = call.argument<Int>("endMs") ?: run {
            result.error(ERROR_INVALID_ARGS, "endMs required", null); return
        }
        val outputPath = call.argument<String>("outputPath") ?: run {
            result.error(ERROR_INVALID_ARGS, "outputPath required", null); return
        }
        result.success(mediaTrimmer.trimVideo(
            assetId = assetId,
            filePath = filePath,
            startMs = (call.argument<Int>("startMs") ?: 0).toLong(),
            endMs = endMs.toLong(),
            outputPath = outputPath,
        ))
    }

    private suspend fun handleSaveToLibrary(call: MethodCall, result: Result) {
        val filePath = call.argument<String>("filePath") ?: run {
            result.error(ERROR_INVALID_ARGS, "filePath required", null); return
        }
        result.success(mediaStoreRepository.saveToLibrary(
            filePath, call.argument<String>("mediaType") ?: "image"
        ))
    }

    private suspend fun handleEvictThumbnailCache(call: MethodCall, result: Result) {
        val assetId = call.argument<String>("assetId") ?: run {
            result.error(ERROR_INVALID_ARGS, "assetId required", null); return
        }
        thumbnailCache.evict(assetId)
        result.success(null)
    }

    private suspend fun handleClearThumbnailCache(call: MethodCall, result: Result) {
        thumbnailCache.clearAll()
        result.success(null)
    }

    // ─────────────────────────────────────────────────────────
    // Camera handlers
    // ─────────────────────────────────────────────────────────

    private suspend fun handleCameraCheckPermission(call: MethodCall, result: Result) {
        val status = cameraController?.checkPermission() ?: run {
            result.error(ERROR_NO_ACTIVITY, "Camera not available", null); return
        }
        result.success(status)
    }

    private suspend fun handleCameraRequestPermission(call: MethodCall, result: Result) {
        val act = activity ?: run {
            result.error(ERROR_NO_ACTIVITY, "No activity", null); return
        }
        val status = cameraController?.requestPermission(act) ?: run {
            result.error(ERROR_NO_ACTIVITY, "Camera not available", null); return
        }
        result.success(status)
    }

    private suspend fun handleCameraInitialise(call: MethodCall, result: Result) {
        val controller = cameraController ?: run {
            result.error(ERROR_NO_ACTIVITY, "Camera not available", null); return
        }
        val lens = call.argument<String>("lens") ?: "rear"
        val quality = call.argument<String>("videoQuality") ?: "high"
        // initialise() now returns the Flutter texture ID (Long)
        val textureId: Long = controller.initialise(lens = lens, videoQuality = quality)
        result.success(textureId)
    }

    private suspend fun handleCameraDispose(call: MethodCall, result: Result) {
        cameraController?.release()
        result.success(null)
    }

    private suspend fun handleCameraCapturePhoto(call: MethodCall, result: Result) {
        val assetMap = cameraController?.capturePhoto(
            flashMode = call.argument("flashMode")
        ) ?: run { result.error(ERROR_CAMERA, "Camera not initialised", null); return }
        result.success(assetMap)
    }

    private suspend fun handleCameraStartRecording(call: MethodCall, result: Result) {
        cameraController?.startVideoRecording(
            maxDurationMs = call.argument<Int?>("maxDurationMs")?.toLong()
        )
        result.success(null)
    }

    private suspend fun handleCameraStopRecording(call: MethodCall, result: Result) {
        val assetMap = cameraController?.stopVideoRecording()
            ?: run { result.error(ERROR_CAMERA, "Camera not initialised", null); return }
        result.success(assetMap)
    }

    private suspend fun handleCameraFlipLens(call: MethodCall, result: Result) {
        val controller = cameraController ?: run {
            result.error(ERROR_NO_ACTIVITY, "Camera not available", null); return
        }
        // flipLens re-initialises and returns the new texture ID
        val textureId: Long = controller.flipLens()
        result.success(textureId)
    }

    private suspend fun handleCameraSetFlash(call: MethodCall, result: Result) {
        cameraController?.setFlashMode(call.argument<String>("mode") ?: "off")
        result.success(null)
    }

    private suspend fun handleCameraSetZoom(call: MethodCall, result: Result) {
        cameraController?.setZoomLevel((call.argument<Double>("level") ?: 1.0).toFloat())
        result.success(null)
    }

    private suspend fun handleCameraSetFocus(call: MethodCall, result: Result) {
        cameraController?.setFocusPoint(
            x = (call.argument<Double>("x") ?: 0.5).toFloat(),
            y = (call.argument<Double>("y") ?: 0.5).toFloat(),
        )
        result.success(null)
    }

    private suspend fun handleCameraAdjustExposure(call: MethodCall, result: Result) {
        cameraController?.adjustExposure((call.argument<Double>("delta") ?: 0.0).toFloat())
        result.success(null)
    }

    private suspend fun handleCameraSetAspectRatio(call: MethodCall, result: Result) {
        cameraController?.setAspectRatio(call.argument<String>("ratio") ?: "full")
        result.success(null)
    }

    private suspend fun handleCameraResetFocus(call: MethodCall, result: Result) {
        cameraController?.resetToAutoFocus()
        result.success(null)
    }

    // ─────────────────────────────────────────────────────────
    // Constants
    // ─────────────────────────────────────────────────────────

    companion object {
        const val MEDIA_CHANNEL = "com.novapicker/media"
        const val CAMERA_CHANNEL = "com.novapicker/camera"
        const val METHOD_CHECK_PERMISSION = "checkPermission"
        const val METHOD_REQUEST_PERMISSION = "requestPermission"
        const val METHOD_FETCH_ASSETS = "fetchAssets"
        const val METHOD_FETCH_FOLDERS = "fetchFolders"
        const val METHOD_FETCH_THUMBNAIL = "fetchThumbnail"
        const val METHOD_FETCH_VIDEO_FRAMES = "fetchVideoFrames"
        const val METHOD_TRIM_VIDEO = "trimVideo"
        const val METHOD_SAVE_TO_LIBRARY = "saveToLibrary"
        const val METHOD_EVICT_THUMBNAIL_CACHE = "evictThumbnailCache"
        const val METHOD_CLEAR_THUMBNAIL_CACHE = "clearThumbnailCache"
        const val METHOD_CAMERA_CHECK_PERMISSION = "camera.checkPermission"
        const val METHOD_CAMERA_REQUEST_PERMISSION = "camera.requestPermission"
        const val METHOD_CAMERA_INITIALISE = "camera.initialise"
        const val METHOD_CAMERA_DISPOSE = "camera.dispose"
        const val METHOD_CAMERA_CAPTURE_PHOTO = "camera.capturePhoto"
        const val METHOD_CAMERA_START_RECORDING = "camera.startRecording"
        const val METHOD_CAMERA_STOP_RECORDING = "camera.stopRecording"
        const val METHOD_CAMERA_FLIP_LENS = "camera.flipLens"
        const val METHOD_CAMERA_SET_FLASH = "camera.setFlash"
        const val METHOD_CAMERA_SET_ZOOM = "camera.setZoom"
        const val METHOD_CAMERA_SET_FOCUS = "camera.setFocus"
        const val METHOD_CAMERA_ADJUST_EXPOSURE = "camera.adjustExposure"
        const val METHOD_CAMERA_SET_ASPECT_RATIO = "camera.setAspectRatio"
        const val METHOD_CAMERA_RESET_FOCUS = "camera.resetFocus"
        const val ERROR_UNEXPECTED = "UNEXPECTED_ERROR"
        const val ERROR_NO_ACTIVITY = "NO_ACTIVITY"
        const val ERROR_INVALID_ARGS = "INVALID_ARGUMENTS"
        const val ERROR_CAMERA = "CAMERA_ERROR"
        const val ERROR_PERMISSION = "PERMISSION_DENIED"
        const val ERROR_NOT_FOUND = "ASSET_NOT_FOUND"
        const val ERROR_TRIM = "TRIM_ERROR"
    }
}