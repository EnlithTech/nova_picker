package com.novapicker.camera

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.SurfaceTexture
import android.hardware.camera2.CameraCharacteristics
import android.view.Surface
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.novapicker.cache.ThumbnailCache
import com.novapicker.media.ThumbnailProvider
import io.flutter.view.TextureRegistry
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileOutputStream

class CameraController(
    private val context: Context,
    private val activity: Activity,
    private val thumbnailProvider: ThumbnailProvider,
    private val thumbnailCache: ThumbnailCache,
    // Flutter texture registry — supplied by the plugin on attachment
    private val textureRegistry: TextureRegistry,
) {

    // ── Internals ─────────────────────────────────────────────
    private val cameraManager = CameraManager(context)
    private var videoRecorder: VideoRecorder? = null

    // ── State ─────────────────────────────────────────────────
    private var currentLens: String = "rear"
    private var currentFlashMode: String = "off"
    private var currentAspectRatio: String = "full"
    private var currentVideoQuality: String = "high"
    private var isInitialised: Boolean = false

    // ── Flutter texture ───────────────────────────────────────
    // One entry per camera session. Released on dispose/flip.
    private var textureEntry: TextureRegistry.SurfaceTextureEntry? = null

    // ─────────────────────────────────────────────────────────
    // Permission
    // ─────────────────────────────────────────────────────────

    suspend fun checkPermission(): String = withContext(Dispatchers.Main) {
        val cameraGranted = ContextCompat.checkSelfPermission(
            context, Manifest.permission.CAMERA
        ) == PackageManager.PERMISSION_GRANTED

        val audioGranted = ContextCompat.checkSelfPermission(
            context, Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED

        if (cameraGranted && audioGranted) "granted" else "denied"
    }

    suspend fun requestPermission(activity: Activity): String =
        withContext(Dispatchers.Main) {
            val permissions = mutableListOf<String>()

            if (ContextCompat.checkSelfPermission(
                    activity, Manifest.permission.CAMERA
                ) != PackageManager.PERMISSION_GRANTED
            ) permissions.add(Manifest.permission.CAMERA)

            if (ContextCompat.checkSelfPermission(
                    activity, Manifest.permission.RECORD_AUDIO
                ) != PackageManager.PERMISSION_GRANTED
            ) permissions.add(Manifest.permission.RECORD_AUDIO)

            if (permissions.isEmpty()) return@withContext "granted"

            ActivityCompat.requestPermissions(
                activity,
                permissions.toTypedArray(),
                REQUEST_CODE_CAMERA_PERMISSION,
            )

            checkPermission()
        }

    // ─────────────────────────────────────────────────────────
    // Lifecycle
    // ─────────────────────────────────────────────────────────

    /**
     * Opens the camera and wires it to a Flutter-registered
     * [SurfaceTexture].
     *
     * Returns the **texture ID** that Dart must pass to
     * `Texture(textureId:)` to display the live preview.
     */
    suspend fun initialise(lens: String, videoQuality: String): Long =
        withContext(Dispatchers.Main) {
            currentLens = lens
            currentVideoQuality = videoQuality

            // Release any previous texture entry before creating a new one
            releaseTextureEntry()

            cameraManager.startBackgroundThread()

            val lensDirection = if (lens == "front")
                CameraCharacteristics.LENS_FACING_FRONT
            else
                CameraCharacteristics.LENS_FACING_BACK

            // ── Register a Flutter-managed SurfaceTexture ────
            val entry = textureRegistry.createSurfaceTexture()
            textureEntry = entry

            val surfaceTexture: SurfaceTexture = entry.surfaceTexture()

            val previewSize = cameraManager.openCamera(
                lensDirection = lensDirection,
                videoQuality = videoQuality,
            )

            surfaceTexture.setDefaultBufferSize(
                previewSize.width,
                previewSize.height,
            )

            val previewSurface = Surface(surfaceTexture)
            cameraManager.previewSurface = previewSurface

            cameraManager.createPreviewSession(listOf(previewSurface))

            videoRecorder = VideoRecorder(context)
            isInitialised = true

            // Return the texture ID to Dart
            entry.id()
        }

    fun release() {
        videoRecorder?.release()
        videoRecorder = null
        cameraManager.closeCamera()
        cameraManager.stopBackgroundThread()
        releaseTextureEntry()
        isInitialised = false
    }

    private fun releaseTextureEntry() {
        textureEntry?.release()
        textureEntry = null
        cameraManager.previewSurface?.release()
        cameraManager.previewSurface = null
    }

    // ─────────────────────────────────────────────────────────
    // Photo capture
    // ─────────────────────────────────────────────────────────

    suspend fun capturePhoto(flashMode: String?): Map<String, Any?> =
        withContext(Dispatchers.IO) {
            check(isInitialised) { "Camera not initialised" }

            val outputFile = buildOutputFile("nova_photo_", ".jpg")
            var capturedBytes: ByteArray? = null

            cameraManager.captureStillImage(flashMode) { bytes ->
                capturedBytes = bytes
            }

            val bytes = capturedBytes ?: error("Photo capture produced no bytes")
            FileOutputStream(outputFile).use { it.write(bytes) }

            buildAssetMap(file = outputFile, isVideo = false, mimeType = "image/jpeg")
        }

    // ─────────────────────────────────────────────────────────
    // Video recording
    // ─────────────────────────────────────────────────────────

    suspend fun startVideoRecording(maxDurationMs: Long?) =
        withContext(Dispatchers.IO) {
            check(isInitialised) { "Camera not initialised" }

            val recorder = videoRecorder ?: error("VideoRecorder not ready")
            val outputFile = buildOutputFile("nova_video_", ".mp4")
            val lensDirection = if (currentLens == "front")
                CameraCharacteristics.LENS_FACING_FRONT
            else
                CameraCharacteristics.LENS_FACING_BACK

            recorder.prepare(
                outputPath = outputFile.absolutePath,
                lensDirection = lensDirection,
                videoQuality = currentVideoQuality,
                maxDurationMs = maxDurationMs,
            )
            recorder.start()
        }

    suspend fun stopVideoRecording(): Map<String, Any?> =
        withContext(Dispatchers.IO) {
            val recorder = videoRecorder ?: error("VideoRecorder not ready")
            val outputPath = recorder.stop()
            val file = File(outputPath)
            buildAssetMap(file = file, isVideo = true, mimeType = "video/mp4")
        }

    // ─────────────────────────────────────────────────────────
    // Controls
    // ─────────────────────────────────────────────────────────

    suspend fun flipLens(): Long {
        currentLens = if (currentLens == "rear") "front" else "rear"
        release()
        return initialise(lens = currentLens, videoQuality = currentVideoQuality)
    }

    fun setFlashMode(mode: String) {
        currentFlashMode = mode
        cameraManager.setFlashMode(mode)
    }

    fun setZoomLevel(level: Float) = cameraManager.setZoomLevel(level)

    fun setFocusPoint(x: Float, y: Float) = cameraManager.setFocusPoint(x, y)

    fun adjustExposure(delta: Float) = cameraManager.adjustExposure(delta)

    fun setAspectRatio(ratio: String) { currentAspectRatio = ratio }

    fun resetToAutoFocus() = cameraManager.resetToAutoFocus()

    // ─────────────────────────────────────────────────────────
    // Helpers
    // ─────────────────────────────────────────────────────────

    private fun buildOutputFile(prefix: String, ext: String): File {
        val timestamp = System.currentTimeMillis()
        return File(context.cacheDir, "$prefix$timestamp$ext")
    }

    private fun buildAssetMap(
        file: File,
        isVideo: Boolean,
        mimeType: String,
    ): Map<String, Any?> = buildMap {
        put("id", file.nameWithoutExtension)
        put("type", if (isVideo) "video" else "image")
        put("fileName", file.name)
        put("filePath", file.absolutePath)
        put("fileSize", file.length())
        put("width", 0)
        put("height", 0)
        put("durationMs", null)
        put("createdAt", System.currentTimeMillis())
        put("modifiedAt", System.currentTimeMillis())
        put("albumName", "Camera")
        put("mimeType", mimeType)
        put("isFromCamera", true)
    }

    companion object {
        private const val REQUEST_CODE_CAMERA_PERMISSION = 1002
    }
}