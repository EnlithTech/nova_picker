package com.novapicker.media

import android.content.Context
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.nio.ByteBuffer

class MediaTrimmer(private val context: Context) {

    /**
     * Trims the video at [filePath] from [startMs] to [endMs]
     * milliseconds and writes the result to [outputPath].
     *
     * Uses [MediaExtractor] + [MediaMuxer] for lossless remuxing —
     * no re-encoding is performed.
     *
     * Returns a serialised MediaAsset map for the trimmed file.
     *
     * Throws [IllegalArgumentException] for invalid parameters.
     * Throws [RuntimeException] if muxing fails.
     */
    suspend fun trimVideo(
        assetId: String,
        filePath: String,
        startMs: Long,
        endMs: Long,
        outputPath: String,
    ): Map<String, Any?> = withContext(Dispatchers.IO) {
        require(startMs >= 0) { "startMs must be >= 0" }
        require(endMs > startMs) { "endMs must be > startMs" }

        val startUs = startMs * 1_000L
        val endUs = endMs * 1_000L

        val extractor = MediaExtractor()
        var muxer: MediaMuxer? = null

        try {
            // Set data source — support both content URIs and file paths
            if (filePath.startsWith("content://")) {
                val uri = android.net.Uri.parse(filePath)
                extractor.setDataSource(context, uri, null)
            } else {
                extractor.setDataSource(filePath)
            }

            val trackCount = extractor.trackCount
            val trackIndexMap = mutableMapOf<Int, Int>() // extractor index → muxer index

            muxer = MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)

            // ── Add tracks ──────────────────────────────────
            for (i in 0 until trackCount) {
                val format = extractor.getTrackFormat(i)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("video/") || mime.startsWith("audio/")) {
                    val muxerTrackIndex = muxer.addTrack(format)
                    trackIndexMap[i] = muxerTrackIndex
                }
            }

            muxer.start()

            // ── Mux each track ──────────────────────────────
            val bufferSize = 1 * 1024 * 1024 // 1 MB buffer
            val buffer = ByteBuffer.allocate(bufferSize)
            val bufferInfo = android.media.MediaCodec.BufferInfo()

            for ((extractorTrackIndex, muxerTrackIndex) in trackIndexMap) {
                extractor.selectTrack(extractorTrackIndex)
                extractor.seekTo(startUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)

                while (true) {
                    val sampleTime = extractor.sampleTime
                    if (sampleTime < 0 || sampleTime > endUs) break

                    bufferInfo.offset = 0
                    bufferInfo.size = extractor.readSampleData(buffer, 0)

                    if (bufferInfo.size < 0) break

                    bufferInfo.presentationTimeUs = sampleTime - startUs
                    bufferInfo.flags = extractor.sampleFlags

                    muxer.writeSampleData(muxerTrackIndex, buffer, bufferInfo)

                    extractor.advance()
                }

                extractor.unselectTrack(extractorTrackIndex)
            }

            muxer.stop()

        } finally {
            extractor.release()
            try {
                muxer?.release()
            } catch (e: Exception) {
                // Ignore release errors
            }
        }

        // ── Build result asset map ──────────────────────────
        val outputFile = File(outputPath)
        val durationMs = endMs - startMs
        val dimensions = getVideoDimensions(outputPath)

        buildMap {
            put("id", outputFile.nameWithoutExtension)
            put("type", "video")
            put("fileName", outputFile.name)
            put("filePath", outputPath)
            put("fileSize", outputFile.length())
            put("width", dimensions.first)
            put("height", dimensions.second)
            put("durationMs", durationMs)
            put("createdAt", System.currentTimeMillis())
            put("modifiedAt", System.currentTimeMillis())
            put("albumName", "")
            put("mimeType", "video/mp4")
            put("isFromCamera", false)
        }
    }

    // ─────────────────────────────────────────────────────────
    // Helpers
    // ─────────────────────────────────────────────────────────

    /**
     * Retrieves the width and height of the video at [filePath].
     * Returns (0, 0) if metadata cannot be read.
     */
    private fun getVideoDimensions(filePath: String): Pair<Int, Int> {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(filePath)
            val width = retriever
                .extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
                ?.toIntOrNull() ?: 0
            val height = retriever
                .extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
                ?.toIntOrNull() ?: 0
            Pair(width, height)
        } catch (e: Exception) {
            Pair(0, 0)
        } finally {
            retriever.release()
        }
    }
}