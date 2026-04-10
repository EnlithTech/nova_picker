package com.novapicker.media

import android.Manifest
import android.app.Activity
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.database.Cursor
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File

class MediaStoreRepository(
    private val context: Context,
    private val thumbnailProvider: ThumbnailProvider,
) {

    // ─────────────────────────────────────────────────────────
    // Permission
    // ─────────────────────────────────────────────────────────

    suspend fun checkPermission(mediaType: String): String =
        withContext(Dispatchers.IO) {
            val permissions = permissionsForMediaType(mediaType)
            val allGranted = permissions.all { perm ->
                ContextCompat.checkSelfPermission(context, perm) ==
                        PackageManager.PERMISSION_GRANTED
            }
            if (allGranted) "granted" else "denied"
        }

    suspend fun requestPermission(activity: Activity, mediaType: String): String =
        withContext(Dispatchers.Main) {
            val permissions = permissionsForMediaType(mediaType)
            val deniedPermissions = permissions.filter { perm ->
                ContextCompat.checkSelfPermission(activity, perm) !=
                        PackageManager.PERMISSION_GRANTED
            }
            if (deniedPermissions.isEmpty()) return@withContext "granted"

            ActivityCompat.requestPermissions(
                activity,
                deniedPermissions.toTypedArray(),
                REQUEST_CODE_MEDIA_PERMISSION,
            )

            // Re-check immediately — actual result comes via onRequestPermissionsResult
            // which is handled by the host app. We return current status.
            checkPermission(mediaType)
        }

    private fun permissionsForMediaType(mediaType: String): List<String> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            buildList {
                if (mediaType == "image" || mediaType == "mixed") {
                    add(Manifest.permission.READ_MEDIA_IMAGES)
                }
                if (mediaType == "video" || mediaType == "mixed") {
                    add(Manifest.permission.READ_MEDIA_VIDEO)
                }
            }
        } else {
            listOf(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
    }

    // ─────────────────────────────────────────────────────────
    // Fetch assets
    // ─────────────────────────────────────────────────────────

    suspend fun fetchAssets(
        folderId: String?,
        mediaType: String,
        hdOnly: Boolean,
        page: Int,
        pageSize: Int,
    ): List<Map<String, Any?>> = withContext(Dispatchers.IO) {
        val results = mutableListOf<Map<String, Any?>>()

        if (mediaType == "image" || mediaType == "mixed") {
            results.addAll(
                queryMediaStore(
                    collection = imageCollection(),
                    isVideo = false,
                    folderId = folderId,
                    hdOnly = hdOnly,
                    page = page,
                    pageSize = pageSize,
                )
            )
        }

        if (mediaType == "video" || mediaType == "mixed") {
            results.addAll(
                queryMediaStore(
                    collection = videoCollection(),
                    isVideo = true,
                    folderId = folderId,
                    hdOnly = hdOnly,
                    page = page,
                    pageSize = pageSize,
                )
            )
        }

        // Sort by date added descending (newest first)
        results.sortByDescending { it["createdAt"] as? Long ?: 0L }

        // Apply pagination to combined results
        val fromIndex = page * pageSize
        if (fromIndex >= results.size) return@withContext emptyList()
        val toIndex = minOf(fromIndex + pageSize, results.size)
        results.subList(fromIndex, toIndex)
    }

    private fun queryMediaStore(
        collection: Uri,
        isVideo: Boolean,
        folderId: String?,
        hdOnly: Boolean,
        page: Int,
        pageSize: Int,
    ): List<Map<String, Any?>> {
        val projection = buildProjection(isVideo)
        val selection = buildSelection(folderId, hdOnly, isVideo)
        val selectionArgs = buildSelectionArgs(folderId, hdOnly, isVideo)
        val sortOrder = "${MediaStore.MediaColumns.DATE_ADDED} DESC"

        val cursor: Cursor = context.contentResolver.query(
            collection,
            projection,
            selection,
            selectionArgs,
            sortOrder,
        ) ?: return emptyList()

        val results = mutableListOf<Map<String, Any?>>()

        cursor.use { c ->
            val idCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns._ID)
            val nameCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns.DISPLAY_NAME)
            val sizeCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns.SIZE)
            val widthCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns.WIDTH)
            val heightCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns.HEIGHT)
            val dateAddedCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns.DATE_ADDED)
            val dateModifiedCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns.DATE_MODIFIED)
            val mimeCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns.MIME_TYPE)
            val bucketNameCol = c.getColumnIndex(MediaStore.MediaColumns.BUCKET_DISPLAY_NAME)
            val durationCol = if (isVideo)
                c.getColumnIndex(MediaStore.Video.VideoColumns.DURATION)
            else -1

            while (c.moveToNext()) {
                val id = c.getLong(idCol)
                val contentUri = ContentUris.withAppendedId(collection, id)
                val width = c.getInt(widthCol)
                val height = c.getInt(heightCol)
                val durationMs = if (durationCol >= 0) c.getLong(durationCol) else null

                val map: Map<String, Any?> = buildMap {
                    put("id", id.toString())
                    put("type", if (isVideo) "video" else "image")
                    put("fileName", c.getString(nameCol) ?: "")
                    put("filePath", contentUri.toString())
                    put("fileSize", c.getLong(sizeCol))
                    put("width", width)
                    put("height", height)
                    put("durationMs", durationMs)
                    put("createdAt", c.getLong(dateAddedCol) * 1000L)
                    put("modifiedAt", c.getLong(dateModifiedCol) * 1000L)
                    put("albumName",
                        if (bucketNameCol >= 0) c.getString(bucketNameCol) ?: "" else "")
                    put("mimeType", c.getString(mimeCol) ?: "")
                    put("isFromCamera", false)
                }
                results.add(map)
            }
        }

        return results
    }

    private fun buildProjection(isVideo: Boolean): Array<String> {
        val base = mutableListOf(
            MediaStore.MediaColumns._ID,
            MediaStore.MediaColumns.DISPLAY_NAME,
            MediaStore.MediaColumns.SIZE,
            MediaStore.MediaColumns.WIDTH,
            MediaStore.MediaColumns.HEIGHT,
            MediaStore.MediaColumns.DATE_ADDED,
            MediaStore.MediaColumns.DATE_MODIFIED,
            MediaStore.MediaColumns.MIME_TYPE,
            MediaStore.MediaColumns.BUCKET_DISPLAY_NAME,
            MediaStore.MediaColumns.BUCKET_ID,
        )
        if (isVideo) base.add(MediaStore.Video.VideoColumns.DURATION)
        return base.toTypedArray()
    }

    private fun buildSelection(
        folderId: String?,
        hdOnly: Boolean,
        isVideo: Boolean,
    ): String? {
        val clauses = mutableListOf<String>()

        if (folderId != null &&
            folderId != "__nova_all_media__" &&
            folderId != "__nova_smart_recents__"
        ) {
            clauses.add("${MediaStore.MediaColumns.BUCKET_ID} = ?")
        }

        if (hdOnly) {
            if (isVideo) {
                clauses.add("(${MediaStore.MediaColumns.HEIGHT} >= 720 OR " +
                        "${MediaStore.MediaColumns.WIDTH} >= 1280)")
            } else {
                clauses.add("(${MediaStore.MediaColumns.WIDTH} >= 1080 OR " +
                        "${MediaStore.MediaColumns.HEIGHT} >= 1080)")
            }
        }

        return if (clauses.isEmpty()) null else clauses.joinToString(" AND ")
    }

    private fun buildSelectionArgs(
        folderId: String?,
        hdOnly: Boolean,
        isVideo: Boolean,
    ): Array<String>? {
        if (folderId != null &&
            folderId != "__nova_all_media__" &&
            folderId != "__nova_smart_recents__"
        ) {
            return arrayOf(folderId)
        }
        return null
    }

    // ─────────────────────────────────────────────────────────
    // Fetch folders
    // ─────────────────────────────────────────────────────────

    suspend fun fetchFolders(mediaType: String): List<Map<String, Any?>> =
        withContext(Dispatchers.IO) {
            val folderMap = mutableMapOf<String, FolderAccumulator>()

            if (mediaType == "image" || mediaType == "mixed") {
                accumulateFolders(
                    collection = imageCollection(),
                    isVideo = false,
                    folderMap = folderMap,
                )
            }

            if (mediaType == "video" || mediaType == "mixed") {
                accumulateFolders(
                    collection = videoCollection(),
                    isVideo = true,
                    folderMap = folderMap,
                )
            }

            folderMap.values.map { acc ->
                buildMap<String, Any?> {
                    put("id", acc.id)
                    put("name", acc.name)
                    put("assetCount", acc.count)
                    put("coverAssetId", acc.coverAssetId)
                    put("coverAssetPath", acc.coverAssetPath)
                    put("coverAssetType", acc.coverAssetType)
                    put("isSmartRecents", false)
                    put("isAllMedia", false)
                }
            }
        }

    private fun accumulateFolders(
        collection: Uri,
        isVideo: Boolean,
        folderMap: MutableMap<String, FolderAccumulator>,
    ) {
        val projection = arrayOf(
            MediaStore.MediaColumns._ID,
            MediaStore.MediaColumns.BUCKET_ID,
            MediaStore.MediaColumns.BUCKET_DISPLAY_NAME,
            MediaStore.MediaColumns.DATE_ADDED,
        )
        val sortOrder = "${MediaStore.MediaColumns.DATE_ADDED} DESC"

        val cursor = context.contentResolver.query(
            collection, projection, null, null, sortOrder
        ) ?: return

        cursor.use { c ->
            val idCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns._ID)
            val bucketIdCol = c.getColumnIndexOrThrow(MediaStore.MediaColumns.BUCKET_ID)
            val bucketNameCol =
                c.getColumnIndexOrThrow(MediaStore.MediaColumns.BUCKET_DISPLAY_NAME)

            while (c.moveToNext()) {
                val bucketId = c.getString(bucketIdCol) ?: continue
                val bucketName = c.getString(bucketNameCol) ?: "Unknown"
                val assetId = c.getLong(idCol).toString()
                val contentUri = ContentUris.withAppendedId(collection, c.getLong(idCol))

                val acc = folderMap.getOrPut(bucketId) {
                    FolderAccumulator(
                        id = bucketId,
                        name = bucketName,
                        coverAssetId = assetId,
                        coverAssetPath = contentUri.toString(),
                        coverAssetType = if (isVideo) "video" else "image",
                    )
                }
                acc.count++
            }
        }
    }

    // ─────────────────────────────────────────────────────────
    // Save to library
    // ─────────────────────────────────────────────────────────

    suspend fun saveToLibrary(
        filePath: String,
        mediaType: String,
    ): Map<String, Any?> = withContext(Dispatchers.IO) {
        val file = File(filePath)
        if (!file.exists()) error("File not found: $filePath")

        val isVideo = mediaType == "video"
        val mimeType = if (isVideo) "video/mp4" else "image/jpeg"

        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, file.name)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(
                    MediaStore.MediaColumns.RELATIVE_PATH,
                    if (isVideo) Environment.DIRECTORY_MOVIES
                    else Environment.DIRECTORY_PICTURES
                )
            }
        }

        val collection = if (isVideo) videoCollection() else imageCollection()
        val uri = context.contentResolver.insert(collection, values)
            ?: error("Failed to insert into MediaStore")

        context.contentResolver.openOutputStream(uri)?.use { out ->
            file.inputStream().use { it.copyTo(out) }
        }

        // Return minimal asset map
        buildMap {
            put("id", uri.lastPathSegment ?: "")
            put("type", mediaType)
            put("fileName", file.name)
            put("filePath", uri.toString())
            put("fileSize", file.length())
            put("width", 0)
            put("height", 0)
            put("durationMs", null)
            put("createdAt", System.currentTimeMillis())
            put("modifiedAt", System.currentTimeMillis())
            put("albumName", "")
            put("mimeType", mimeType)
            put("isFromCamera", false)
        }
    }

    // ─────────────────────────────────────────────────────────
    // Helpers
    // ─────────────────────────────────────────────────────────

    private fun imageCollection(): Uri =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q)
            MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        else
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI

    private fun videoCollection(): Uri =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q)
            MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        else
            MediaStore.Video.Media.EXTERNAL_CONTENT_URI

    // ─────────────────────────────────────────────────────────
    // Internal data class
    // ─────────────────────────────────────────────────────────

    private data class FolderAccumulator(
        val id: String,
        val name: String,
        val coverAssetId: String?,
        val coverAssetPath: String?,
        val coverAssetType: String?,
        var count: Int = 0,
    )

    companion object {
        private const val REQUEST_CODE_MEDIA_PERMISSION = 1001
    }
}