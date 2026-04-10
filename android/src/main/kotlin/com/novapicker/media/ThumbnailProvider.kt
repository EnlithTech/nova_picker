package com.novapicker.media

import android.content.ContentUris
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.media.ThumbnailUtils
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.util.Size
import com.novapicker.cache.ThumbnailCache
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream

class ThumbnailProvider(
    private val context: Context,
    private val cache: ThumbnailCache,
) {

    // ─────────────────────────────────────────────────────────
    // Public API
    // ─────────────────────────────────────────────────────────

    /**
     * Returns JPEG bytes for the thumbnail of the asset identified
     * by [assetId] at the requested [width] × [height] pixels.
     *
     * Cache order:
     *   1. L1 memory cache (ThumbnailCache.getMemory)
     *   2. L2 disk cache   (ThumbnailCache.getDisk)
     *   3. Platform generation via ThumbnailUtils / MediaMetadataRetriever
     */
    suspend fun getThumbnail(
        assetId: String,
        isVideo: Boolean,
        width: Int,
        height: Int,
    ): ByteArray? = withContext(Dispatchers.IO) {
        val cacheKey = "${assetId}_${width}x${height}"

        // L1 — memory cache
        cache.getMemory(cacheKey)?.let { return@withContext it }

        // L2 — disk cache
        cache.getDisk(cacheKey)?.let { bytes ->
            cache.putMemory(cacheKey, bytes)
            return@withContext bytes
        }

        // Generate thumbnail
        val bitmap = if (isVideo) {
            generateVideoThumbnail(assetId, width, height)
        } else {
            generateImageThumbnail(assetId, width, height)
        } ?: return@withContext null

        val bytes = bitmapToJpegBytes(bitmap, quality = 85)
        bitmap.recycle()

        // Write to both cache layers
        cache.putMemory(cacheKey, bytes)
        cache.putDisk(cacheKey, bytes)

        bytes
    }

    /**
     * Returns a list of evenly-spaced video frame thumbnails
     * for the video trimmer scrubber.
     */
    suspend fun getVideoFrames(
        assetId: String,
        frameCount: Int,
        width: Int,
        height: Int,
    ): List<ByteArray> = withContext(Dispatchers.IO) {
        val retriever = MediaMetadataRetriever()
        val results = mutableListOf<ByteArray>()

        try {
            val uri = videoUriForId(assetId)
            retriever.setDataSource(context, uri)

            val durationUs = retriever
                .extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                ?.toLongOrNull()
                ?.times(1000L) // ms → µs
                ?: return@withContext emptyList()

            val intervalUs = durationUs / (frameCount + 1)

            for (i in 1..frameCount) {
                val timeUs = intervalUs * i
                val bitmap = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                    retriever.getScaledFrameAtTime(
                        timeUs,
                        MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                        width,
                        height,
                    )
                } else {
                    val raw = retriever.getFrameAtTime(
                        timeUs,
                        MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                    )
                    raw?.let {
                        ThumbnailUtils.extractThumbnail(it, width, height)
                    }
                }

                if (bitmap != null) {
                    results.add(bitmapToJpegBytes(bitmap, quality = 75))
                    bitmap.recycle()
                }
            }
        } catch (e: Exception) {
            // Return whatever frames we managed to extract
        } finally {
            retriever.release()
        }

        results
    }

    // ─────────────────────────────────────────────────────────
    // Image thumbnail generation
    // ─────────────────────────────────────────────────────────

    private fun generateImageThumbnail(
        assetId: String,
        width: Int,
        height: Int,
    ): Bitmap? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val uri = imageUriForId(assetId)
                context.contentResolver.loadThumbnail(
                    uri,
                    Size(width, height),
                    null,
                )
            } else {
                val id = assetId.toLongOrNull() ?: return null
                @Suppress("DEPRECATION")
                val bitmap = MediaStore.Images.Thumbnails.getThumbnail(
                    context.contentResolver,
                    id,
                    MediaStore.Images.Thumbnails.MINI_KIND,
                    null,
                ) ?: return null
                ThumbnailUtils.extractThumbnail(bitmap, width, height)
            }
        } catch (e: Exception) {
            // Fallback: decode from content URI with inSampleSize
            decodeScaledFromUri(imageUriForId(assetId), width, height)
        }
    }

    private fun decodeScaledFromUri(uri: Uri, width: Int, height: Int): Bitmap? {
        return try {
            val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            context.contentResolver.openInputStream(uri)?.use {
                BitmapFactory.decodeStream(it, null, opts)
            }

            val sampleSize = calculateInSampleSize(
                opts.outWidth, opts.outHeight, width, height
            )

            val decodeOpts = BitmapFactory.Options().apply {
                inSampleSize = sampleSize
                inPreferredConfig = Bitmap.Config.RGB_565
            }

            context.contentResolver.openInputStream(uri)?.use {
                val raw = BitmapFactory.decodeStream(it, null, decodeOpts)
                    ?: return null
                ThumbnailUtils.extractThumbnail(raw, width, height)
            }
        } catch (e: Exception) {
            null
        }
    }

    // ─────────────────────────────────────────────────────────
    // Video thumbnail generation
    // ─────────────────────────────────────────────────────────

    private fun generateVideoThumbnail(
        assetId: String,
        width: Int,
        height: Int,
    ): Bitmap? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val uri = videoUriForId(assetId)
                context.contentResolver.loadThumbnail(
                    uri,
                    Size(width, height),
                    null,
                )
            } else {
                val id = assetId.toLongOrNull() ?: return null
                @Suppress("DEPRECATION")
                val bitmap = MediaStore.Video.Thumbnails.getThumbnail(
                    context.contentResolver,
                    id,
                    MediaStore.Video.Thumbnails.MINI_KIND,
                    null,
                ) ?: return null
                ThumbnailUtils.extractThumbnail(bitmap, width, height)
            }
        } catch (e: Exception) {
            generateVideoThumbnailViaRetriever(assetId, width, height)
        }
    }

    private fun generateVideoThumbnailViaRetriever(
        assetId: String,
        width: Int,
        height: Int,
    ): Bitmap? {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(context, videoUriForId(assetId))
            val frame = retriever.getFrameAtTime(0L) ?: return null
            ThumbnailUtils.extractThumbnail(frame, width, height)
        } catch (e: Exception) {
            null
        } finally {
            retriever.release()
        }
    }

    // ─────────────────────────────────────────────────────────
    // Helpers
    // ─────────────────────────────────────────────────────────

    private fun imageUriForId(assetId: String): Uri {
        val id = assetId.toLongOrNull()
        return if (id != null) {
            ContentUris.withAppendedId(
                MediaStore.Images.Media.EXTERNAL_CONTENT_URI, id
            )
        } else {
            Uri.parse(assetId)
        }
    }

    private fun videoUriForId(assetId: String): Uri {
        val id = assetId.toLongOrNull()
        return if (id != null) {
            ContentUris.withAppendedId(
                MediaStore.Video.Media.EXTERNAL_CONTENT_URI, id
            )
        } else {
            Uri.parse(assetId)
        }
    }

    private fun bitmapToJpegBytes(bitmap: Bitmap, quality: Int): ByteArray {
        val stream = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.JPEG, quality, stream)
        return stream.toByteArray()
    }

    private fun calculateInSampleSize(
        rawWidth: Int,
        rawHeight: Int,
        reqWidth: Int,
        reqHeight: Int,
    ): Int {
        var inSampleSize = 1
        if (rawHeight > reqHeight || rawWidth > reqWidth) {
            val halfHeight = rawHeight / 2
            val halfWidth = rawWidth / 2
            while (
                halfHeight / inSampleSize >= reqHeight &&
                halfWidth / inSampleSize >= reqWidth
            ) {
                inSampleSize *= 2
            }
        }
        return inSampleSize
    }
}