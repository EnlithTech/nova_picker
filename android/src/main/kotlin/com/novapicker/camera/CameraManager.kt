package com.novapicker.camera

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.ImageFormat
import android.graphics.Rect
import android.graphics.SurfaceTexture
import android.hardware.camera2.CameraAccessException
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager as AndroidCameraManager
import android.hardware.camera2.CaptureRequest
import android.hardware.camera2.CaptureResult
import android.hardware.camera2.TotalCaptureResult
import android.hardware.camera2.params.MeteringRectangle
import android.media.ImageReader
import android.os.Handler
import android.os.HandlerThread
import android.util.Range
import android.util.Size
import android.view.Surface
import android.view.TextureView
import androidx.core.content.ContextCompat
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

class CameraManager(private val context: Context) {

    // ── Camera2 internals ─────────────────────────────────────
    private val cameraManager: AndroidCameraManager =
        context.getSystemService(Context.CAMERA_SERVICE) as AndroidCameraManager

    private var cameraDevice: CameraDevice? = null
    private var captureSession: CameraCaptureSession? = null
    private var previewRequestBuilder: CaptureRequest.Builder? = null
    private var imageReader: ImageReader? = null

    // ── Background thread ─────────────────────────────────────
    private var backgroundThread: HandlerThread? = null
    private var backgroundHandler: Handler? = null

    // ── State ─────────────────────────────────────────────────
    private var currentCameraId: String? = null
    private var currentLensDirection: Int = CameraCharacteristics.LENS_FACING_BACK
    private var currentFlashMode: Int = CaptureRequest.FLASH_MODE_OFF
    private var currentZoomLevel: Float = 1.0f
    private var maxZoom: Float = 1.0f
    private var sensorArraySize: Rect? = null
    var previewSurface: Surface? = null
    var isOpen: Boolean = false
        private set

    // ─────────────────────────────────────────────────────────
    // Lifecycle
    // ─────────────────────────────────────────────────────────

    fun startBackgroundThread() {
        backgroundThread = HandlerThread("NovaCameraBackground").also { it.start() }
        backgroundHandler = Handler(backgroundThread!!.looper)
    }

    fun stopBackgroundThread() {
        backgroundThread?.quitSafely()
        try {
            backgroundThread?.join()
        } catch (e: InterruptedException) {
            Thread.currentThread().interrupt()
        }
        backgroundThread = null
        backgroundHandler = null
    }

    suspend fun openCamera(
        lensDirection: Int,
        videoQuality: String,
    ): Size = suspendCancellableCoroutine { cont ->
        if (ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.CAMERA
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            cont.resumeWithException(
                SecurityException("Camera permission not granted")
            )
            return@suspendCancellableCoroutine
        }

        val cameraId = getCameraId(lensDirection) ?: run {
            cont.resumeWithException(
                CameraAccessException(CameraAccessException.CAMERA_ERROR)
            )
            return@suspendCancellableCoroutine
        }

        currentCameraId = cameraId
        currentLensDirection = lensDirection

        val characteristics = cameraManager.getCameraCharacteristics(cameraId)
        sensorArraySize = characteristics.get(
            CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE
        )
        maxZoom = characteristics.get(
            CameraCharacteristics.SCALER_AVAILABLE_MAX_DIGITAL_ZOOM
        ) ?: 1.0f

        val previewSize = choosePreviewSize(characteristics, videoQuality)

        imageReader = ImageReader.newInstance(
            previewSize.width,
            previewSize.height,
            ImageFormat.JPEG,
            2,
        )

        val callback = object : CameraDevice.StateCallback() {
            override fun onOpened(camera: CameraDevice) {
                cameraDevice = camera
                isOpen = true
                cont.resume(previewSize)
            }

            override fun onDisconnected(camera: CameraDevice) {
                camera.close()
                cameraDevice = null
                isOpen = false
            }

            override fun onError(camera: CameraDevice, error: Int) {
                camera.close()
                cameraDevice = null
                isOpen = false
                if (cont.isActive) {
                    cont.resumeWithException(
                        CameraAccessException(error, "Camera onError: $error")
                    )
                }
            }
        }

        try {
            cameraManager.openCamera(cameraId, callback, backgroundHandler)
        } catch (e: CameraAccessException) {
            cont.resumeWithException(e)
        }
    }

    suspend fun createPreviewSession(
        surfaces: List<Surface>,
    ): Unit = suspendCancellableCoroutine { cont ->
        val device = cameraDevice ?: run {
            cont.resumeWithException(IllegalStateException("Camera not open"))
            return@suspendCancellableCoroutine
        }

        try {
            previewRequestBuilder = device.createCaptureRequest(
                CameraDevice.TEMPLATE_PREVIEW
            )
            surfaces.forEach { previewRequestBuilder?.addTarget(it) }

            @Suppress("DEPRECATION")
            device.createCaptureSession(
                surfaces,
                object : CameraCaptureSession.StateCallback() {
                    override fun onConfigured(session: CameraCaptureSession) {
                        captureSession = session
                        applyPreviewSettings()
                        cont.resume(Unit)
                    }

                    override fun onConfigureFailed(session: CameraCaptureSession) {
                        cont.resumeWithException(
                            CameraAccessException(
                                CameraAccessException.CAMERA_ERROR,
                                "Session configuration failed"
                            )
                        )
                    }
                },
                backgroundHandler,
            )
        } catch (e: CameraAccessException) {
            cont.resumeWithException(e)
        }
    }

    fun closeCamera() {
        captureSession?.close()
        captureSession = null
        cameraDevice?.close()
        cameraDevice = null
        imageReader?.close()
        imageReader = null
        isOpen = false
        currentZoomLevel = 1.0f
    }

    // ─────────────────────────────────────────────────────────
    // Preview settings
    // ─────────────────────────────────────────────────────────

    private fun applyPreviewSettings() {
        val builder = previewRequestBuilder ?: return
        val session = captureSession ?: return

        builder.set(CaptureRequest.CONTROL_MODE, CaptureRequest.CONTROL_MODE_AUTO)
        builder.set(CaptureRequest.CONTROL_AF_MODE,
            CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE)
        builder.set(CaptureRequest.CONTROL_AE_MODE,
            CaptureRequest.CONTROL_AE_MODE_ON)

        applyFlash(builder)
        applyZoom(builder)

        try {
            session.setRepeatingRequest(
                builder.build(),
                null,
                backgroundHandler,
            )
        } catch (e: CameraAccessException) {
            // Session may be closing
        }
    }

    // ─────────────────────────────────────────────────────────
    // Flash
    // ─────────────────────────────────────────────────────────

    fun setFlashMode(mode: String) {
        currentFlashMode = when (mode) {
            "on" -> CaptureRequest.FLASH_MODE_SINGLE
            "torch" -> CaptureRequest.FLASH_MODE_TORCH
            else -> CaptureRequest.FLASH_MODE_OFF
        }
        val builder = previewRequestBuilder ?: return
        applyFlash(builder)
        updateRepeatingRequest()
    }

    private fun applyFlash(builder: CaptureRequest.Builder) {
        when (currentFlashMode) {
            CaptureRequest.FLASH_MODE_TORCH -> {
                builder.set(CaptureRequest.CONTROL_AE_MODE,
                    CaptureRequest.CONTROL_AE_MODE_ON)
                builder.set(CaptureRequest.FLASH_MODE,
                    CaptureRequest.FLASH_MODE_TORCH)
            }
            CaptureRequest.FLASH_MODE_SINGLE -> {
                builder.set(CaptureRequest.CONTROL_AE_MODE,
                    CaptureRequest.CONTROL_AE_MODE_ON_ALWAYS_FLASH)
                builder.set(CaptureRequest.FLASH_MODE,
                    CaptureRequest.FLASH_MODE_SINGLE)
            }
            else -> {
                builder.set(CaptureRequest.CONTROL_AE_MODE,
                    CaptureRequest.CONTROL_AE_MODE_ON)
                builder.set(CaptureRequest.FLASH_MODE,
                    CaptureRequest.FLASH_MODE_OFF)
            }
        }
    }

    // ─────────────────────────────────────────────────────────
    // Zoom
    // ─────────────────────────────────────────────────────────

    fun setZoomLevel(level: Float) {
        currentZoomLevel = level.coerceIn(1.0f, maxZoom)
        val builder = previewRequestBuilder ?: return
        applyZoom(builder)
        updateRepeatingRequest()
    }

    fun getMaxZoomLevel(): Float = maxZoom

    fun getCurrentZoomLevel(): Float = currentZoomLevel

    private fun applyZoom(builder: CaptureRequest.Builder) {
        val sensor = sensorArraySize ?: return
        val ratio = 1.0f / currentZoomLevel
        val cropW = (sensor.width() * ratio).toInt()
        val cropH = (sensor.height() * ratio).toInt()
        val offsetX = (sensor.width() - cropW) / 2
        val offsetY = (sensor.height() - cropH) / 2
        val cropRect = Rect(offsetX, offsetY, offsetX + cropW, offsetY + cropH)
        builder.set(CaptureRequest.SCALER_CROP_REGION, cropRect)
    }

    // ─────────────────────────────────────────────────────────
    // Focus & Exposure
    // ─────────────────────────────────────────────────────────

    fun setFocusPoint(x: Float, y: Float) {
        val builder = previewRequestBuilder ?: return
        val session = captureSession ?: return
        val sensor = sensorArraySize ?: return

        val focusAreaSize = 200
        val sensorX = (x * sensor.width()).toInt()
        val sensorY = (y * sensor.height()).toInt()

        val left = (sensorX - focusAreaSize / 2).coerceIn(0, sensor.width())
        val top = (sensorY - focusAreaSize / 2).coerceIn(0, sensor.height())
        val right = (left + focusAreaSize).coerceIn(0, sensor.width())
        val bottom = (top + focusAreaSize).coerceIn(0, sensor.height())

        val meteringRect = MeteringRectangle(
            Rect(left, top, right, bottom),
            MeteringRectangle.METERING_WEIGHT_MAX,
        )

        builder.set(CaptureRequest.CONTROL_AF_MODE,
            CaptureRequest.CONTROL_AF_MODE_AUTO)
        builder.set(CaptureRequest.CONTROL_AF_REGIONS, arrayOf(meteringRect))
        builder.set(CaptureRequest.CONTROL_AE_REGIONS, arrayOf(meteringRect))
        builder.set(CaptureRequest.CONTROL_AF_TRIGGER,
            CaptureRequest.CONTROL_AF_TRIGGER_START)

        try {
            session.capture(builder.build(), object : CameraCaptureSession.CaptureCallback() {
                override fun onCaptureCompleted(
                    session: CameraCaptureSession,
                    request: CaptureRequest,
                    result: TotalCaptureResult,
                ) {
                    builder.set(CaptureRequest.CONTROL_AF_TRIGGER,
                        CaptureRequest.CONTROL_AF_TRIGGER_IDLE)
                    updateRepeatingRequest()
                }
            }, backgroundHandler)
        } catch (e: CameraAccessException) {
            // Ignore
        }
    }

    fun adjustExposure(delta: Float) {
        val builder = previewRequestBuilder ?: return
        val cameraId = currentCameraId ?: return
        val characteristics = cameraManager.getCameraCharacteristics(cameraId)
        val range = characteristics.get(
            CameraCharacteristics.CONTROL_AE_COMPENSATION_RANGE
        ) ?: return
        val step = characteristics.get(
            CameraCharacteristics.CONTROL_AE_COMPENSATION_STEP
        )?.toFloat() ?: 1.0f

        val currentEv = builder.get(CaptureRequest.CONTROL_AE_EXPOSURE_COMPENSATION) ?: 0
        val newEv = (currentEv + (delta / step).toInt())
            .coerceIn(range.lower, range.upper)

        builder.set(CaptureRequest.CONTROL_AE_EXPOSURE_COMPENSATION, newEv)
        updateRepeatingRequest()
    }

    fun resetToAutoFocus() {
        val builder = previewRequestBuilder ?: return
        builder.set(CaptureRequest.CONTROL_AF_MODE,
            CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE)
        builder.set(CaptureRequest.CONTROL_AF_REGIONS, null)
        builder.set(CaptureRequest.CONTROL_AE_REGIONS, null)
        builder.set(CaptureRequest.CONTROL_AE_EXPOSURE_COMPENSATION, 0)
        setZoomLevel(1.0f)
        updateRepeatingRequest()
    }

    // ─────────────────────────────────────────────────────────
    // Still capture
    // ─────────────────────────────────────────────────────────

    suspend fun captureStillImage(
        flashMode: String?,
        onImageAvailable: (ByteArray) -> Unit,
    ): Unit = suspendCancellableCoroutine { cont ->
        val device = cameraDevice ?: run {
            cont.resumeWithException(IllegalStateException("Camera not open"))
            return@suspendCancellableCoroutine
        }
        val session = captureSession ?: run {
            cont.resumeWithException(IllegalStateException("Capture session not ready"))
            return@suspendCancellableCoroutine
        }
        val reader = imageReader ?: run {
            cont.resumeWithException(IllegalStateException("ImageReader not ready"))
            return@suspendCancellableCoroutine
        }

        try {
            val captureBuilder = device.createCaptureRequest(
                CameraDevice.TEMPLATE_STILL_CAPTURE
            )
            captureBuilder.addTarget(reader.surface)

            val effectiveFlash = flashMode ?: when (currentFlashMode) {
                CaptureRequest.FLASH_MODE_SINGLE -> "on"
                CaptureRequest.FLASH_MODE_TORCH -> "torch"
                else -> "off"
            }
            applyFlash(captureBuilder)

            captureBuilder.set(
                CaptureRequest.CONTROL_AF_MODE,
                CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE,
            )

            reader.setOnImageAvailableListener({ imageReader ->
                val image = imageReader.acquireLatestImage() ?: return@setOnImageAvailableListener
                val buffer = image.planes[0].buffer
                val bytes = ByteArray(buffer.remaining())
                buffer.get(bytes)
                image.close()
                onImageAvailable(bytes)
                if (cont.isActive) cont.resume(Unit)
            }, backgroundHandler)

            session.capture(captureBuilder.build(), object :
                CameraCaptureSession.CaptureCallback() {
                override fun onCaptureFailed(
                    session: CameraCaptureSession,
                    request: CaptureRequest,
                    failure: android.hardware.camera2.CaptureFailure,
                ) {
                    if (cont.isActive) {
                        cont.resumeWithException(
                            CameraAccessException(
                                CameraAccessException.CAMERA_ERROR,
                                "Capture failed"
                            )
                        )
                    }
                }
            }, backgroundHandler)
        } catch (e: CameraAccessException) {
            cont.resumeWithException(e)
        }
    }

    // ─────────────────────────────────────────────────────────
    // Internal helpers
    // ─────────────────────────────────────────────────────────

    private fun updateRepeatingRequest() {
        val builder = previewRequestBuilder ?: return
        val session = captureSession ?: return
        try {
            session.setRepeatingRequest(builder.build(), null, backgroundHandler)
        } catch (e: CameraAccessException) {
            // Session may be closing
        }
    }

    private fun getCameraId(lensDirection: Int): String? {
        return cameraManager.cameraIdList.firstOrNull { id ->
            val characteristics = cameraManager.getCameraCharacteristics(id)
            characteristics.get(CameraCharacteristics.LENS_FACING) == lensDirection
        }
    }

    private fun choosePreviewSize(
        characteristics: CameraCharacteristics,
        videoQuality: String,
    ): Size {
        val map = characteristics.get(
            CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP
        ) ?: return Size(1280, 720)

        val sizes = map.getOutputSizes(SurfaceTexture::class.java)
            ?.sortedByDescending { it.width * it.height }
            ?: return Size(1280, 720)

        return when (videoQuality) {
            "max" -> sizes.firstOrNull() ?: Size(1920, 1080)
            "high" -> sizes.firstOrNull { it.height <= 1080 } ?: Size(1280, 720)
            "medium" -> sizes.firstOrNull { it.height <= 720 } ?: Size(640, 480)
            "low" -> sizes.firstOrNull { it.height <= 480 } ?: Size(320, 240)
            else -> sizes.firstOrNull { it.height <= 1080 } ?: Size(1280, 720)
        }
    }

    fun getCameraIdForCurrentLens(): String? = currentCameraId

    fun getCameraCharacteristics(cameraId: String): CameraCharacteristics =
        cameraManager.getCameraCharacteristics(cameraId)

    companion object {
        const val LENS_BACK = CameraCharacteristics.LENS_FACING_BACK
        const val LENS_FRONT = CameraCharacteristics.LENS_FACING_FRONT
    }
}