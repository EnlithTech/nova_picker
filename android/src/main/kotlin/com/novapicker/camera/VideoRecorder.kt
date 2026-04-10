package com.novapicker.camera

import android.content.Context
import android.hardware.camera2.CameraCharacteristics
import android.media.CamcorderProfile
import android.media.MediaRecorder
import android.os.Build
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

class VideoRecorder(private val context: Context) {

    private var mediaRecorder: MediaRecorder? = null
    private var currentOutputPath: String? = null
    private var isRecording: Boolean = false

    // ─────────────────────────────────────────────────────────
    // Prepare
    // ─────────────────────────────────────────────────────────

    /**
     * Prepares the [MediaRecorder] for recording.
     *
     * Must be called before [start].
     * If a previous recording exists, it is released first.
     *
     * [outputPath]    — absolute file path for the output video.
     * [lensDirection] — used to set correct output rotation.
     * [videoQuality]  — "low" / "medium" / "high" / "max".
     * [maxDurationMs] — optional recording duration limit in ms.
     */
    suspend fun prepare(
        outputPath: String,
        lensDirection: Int,
        videoQuality: String,
        maxDurationMs: Long?,
    ) = withContext(Dispatchers.IO) {
        release()

        currentOutputPath = outputPath

        val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            MediaRecorder(context)
        } else {
            @Suppress("DEPRECATION")
            MediaRecorder()
        }

        val profile = getCamcorderProfile(lensDirection, videoQuality)

        recorder.apply {
            setAudioSource(MediaRecorder.AudioSource.CAMCORDER)
            setVideoSource(MediaRecorder.VideoSource.SURFACE)
            setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)

            setVideoEncoder(MediaRecorder.VideoEncoder.H264)
            setAudioEncoder(MediaRecorder.AudioEncoder.AAC)

            setVideoSize(profile.videoFrameWidth, profile.videoFrameHeight)
            setVideoFrameRate(profile.videoFrameRate)
            setVideoEncodingBitRate(profile.videoBitRate)
            setAudioEncodingBitRate(profile.audioBitRate)
            setAudioSamplingRate(profile.audioSampleRate)
            setAudioChannels(profile.audioChannels)

            setOutputFile(outputPath)

            // Set rotation so the video is right-side up
            val rotation = getOutputRotation(lensDirection)
            setOrientationHint(rotation)

            if (maxDurationMs != null && maxDurationMs > 0) {
                setMaxDuration(maxDurationMs.toInt())
            }

            prepare()
        }

        mediaRecorder = recorder
    }

    // ─────────────────────────────────────────────────────────
    // Start / Stop
    // ─────────────────────────────────────────────────────────

    /**
     * Starts recording. [prepare] must have been called first.
     */
    fun start() {
        check(!isRecording) { "Recording is already in progress." }
        val recorder = mediaRecorder
            ?: error("MediaRecorder not prepared. Call prepare() first.")
        recorder.start()
        isRecording = true
    }

    /**
     * Stops the current recording and finalises the output file.
     *
     * Returns the absolute path of the recorded video file.
     * Throws [IllegalStateException] if no recording is in progress.
     */
    suspend fun stop(): String = withContext(Dispatchers.IO) {
        check(isRecording) { "No recording is in progress." }

        val recorder = mediaRecorder
            ?: error("MediaRecorder is null — already released?")

        try {
            recorder.stop()
        } catch (e: RuntimeException) {
            // stop() can throw if no data was written (e.g. stopped too fast)
            // The output file may be incomplete but we still return its path
        }

        isRecording = false
        release()

        currentOutputPath ?: error("Output path was never set.")
    }

    // ─────────────────────────────────────────────────────────
    // State
    // ─────────────────────────────────────────────────────────

    fun isRecording(): Boolean = isRecording

    fun getOutputPath(): String? = currentOutputPath

    // ─────────────────────────────────────────────────────────
    // Release
    // ─────────────────────────────────────────────────────────

    /**
     * Releases all [MediaRecorder] resources.
     * Safe to call multiple times.
     */
    fun release() {
        try {
            mediaRecorder?.reset()
            mediaRecorder?.release()
        } catch (e: Exception) {
            // Ignore errors during release
        } finally {
            mediaRecorder = null
            isRecording = false
        }
    }

    // ─────────────────────────────────────────────────────────
    // Helpers
    // ─────────────────────────────────────────────────────────

    /**
     * Returns the best [CamcorderProfile] for the given lens and quality.
     */
    private fun getCamcorderProfile(
        lensDirection: Int,
        videoQuality: String,
    ): CamcorderProfile {
        // Attempt to find a camera id matching the lens direction
        // For simplicity we use camera 0 (rear) or 1 (front)
        val cameraId = if (lensDirection == CameraCharacteristics.LENS_FACING_FRONT) 1 else 0

        val qualityLevel = when (videoQuality) {
            "max" -> CamcorderProfile.QUALITY_HIGH
            "high" -> when {
                CamcorderProfile.hasProfile(cameraId, CamcorderProfile.QUALITY_1080P) ->
                    CamcorderProfile.QUALITY_1080P
                else -> CamcorderProfile.QUALITY_HIGH
            }
            "medium" -> when {
                CamcorderProfile.hasProfile(cameraId, CamcorderProfile.QUALITY_720P) ->
                    CamcorderProfile.QUALITY_720P
                else -> CamcorderProfile.QUALITY_LOW
            }
            "low" -> when {
                CamcorderProfile.hasProfile(cameraId, CamcorderProfile.QUALITY_480P) ->
                    CamcorderProfile.QUALITY_480P
                else -> CamcorderProfile.QUALITY_LOW
            }
            else -> CamcorderProfile.QUALITY_HIGH
        }

        return if (CamcorderProfile.hasProfile(cameraId, qualityLevel)) {
            CamcorderProfile.get(cameraId, qualityLevel)
        } else {
            CamcorderProfile.get(cameraId, CamcorderProfile.QUALITY_LOW)
        }
    }

    /**
     * Returns the output rotation hint in degrees so the recorded
     * video is oriented correctly when played back.
     */
    private fun getOutputRotation(lensDirection: Int): Int {
        // Natural device orientation is portrait for phones
        // Rear camera: 90° clockwise rotation needed
        // Front camera: 270° (or equivalently, mirrored 90°)
        return if (lensDirection == CameraCharacteristics.LENS_FACING_FRONT) 270 else 90
    }
}