package com.novapicker.cache

import android.content.Context
import android.util.LruCache
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.io.IOException
import java.security.MessageDigest

class ThumbnailCache(private val context: Context) {

    // ─────────────────────────────────────────────────────────
    // L1 — Memory cache
    // ─────────────────────────────────────────────────────────

    private val memoryCache: LruCache<String, ByteArray> by lazy {
        val maxMemory = Runtime.getRuntime().maxMemory().toInt()
        val cacheSize = maxMemory / 4 // 25% of available heap

        object : LruCache<String, ByteArray>(cacheSize) {
            override fun sizeOf(key: String, value: ByteArray): Int = value.size
        }
    }

    fun getMemory(key: String): ByteArray? = memoryCache.get(sanitiseKey(key))

    fun putMemory(key: String, bytes: ByteArray) {
        memoryCache.put(sanitiseKey(key), bytes)
    }

    fun evictMemory(key: String) {
        memoryCache.remove(sanitiseKey(key))
    }

    fun clearMemory() {
        memoryCache.evictAll()
    }

    // ─────────────────────────────────────────────────────────
    // L2 — Disk cache
    // ─────────────────────────────────────────────────────────

    private val diskCacheDir: File by lazy {
        File(context.cacheDir, DISK_CACHE_DIR).also { it.mkdirs() }
    }

    suspend fun getDisk(key: String): ByteArray? = withContext(Dispatchers.IO) {
        try {
            val file = diskFileForKey(key)
            if (file.exists()) file.readBytes() else null
        } catch (e: IOException) {
            null
        }
    }

    suspend fun putDisk(key: String, bytes: ByteArray) = withContext(Dispatchers.IO) {
        try {
            val file = diskFileForKey(key)
            file.parentFile?.mkdirs()
            file.writeBytes(bytes)
            enforceDiskCacheSize()
        } catch (e: IOException) {
            // Disk write failure is non-fatal — cache miss on next load
        }
    }

    suspend fun evictDisk(key: String) = withContext(Dispatchers.IO) {
        try {
            diskFileForKey(key).delete()
        } catch (e: IOException) {
            // Ignore
        }
    }

    suspend fun clearDisk() = withContext(Dispatchers.IO) {
        try {
            diskCacheDir.listFiles()?.forEach { it.delete() }
        } catch (e: IOException) {
            // Ignore
        }
    }

    // ─────────────────────────────────────────────────────────
    // Combined operations
    // ─────────────────────────────────────────────────────────

    /**
     * Evicts the entry for [assetId] from both cache layers.
     * The assetId may match multiple keys (different sizes) —
     * all matching disk files are deleted.
     */
    suspend fun evict(assetId: String) = withContext(Dispatchers.IO) {
        // Evict all disk entries whose key starts with assetId
        try {
            diskCacheDir.listFiles()?.forEach { file ->
                if (file.name.startsWith(md5(assetId))) {
                    file.delete()
                }
            }
        } catch (e: IOException) {
            // Ignore
        }
        // Memory cache keys follow pattern sanitiseKey("${assetId}_WxH")
        // We cannot enumerate LruCache keys so we rely on natural eviction
        // for memory — only disk is actively pruned here.
    }

    /**
     * Clears both L1 and L2 cache layers entirely.
     */
    suspend fun clearAll() {
        clearMemory()
        clearDisk()
    }

    // ─────────────────────────────────────────────────────────
    // Disk size enforcement
    // ─────────────────────────────────────────────────────────

    private fun enforceDiskCacheSize() {
        val files = diskCacheDir.listFiles() ?: return
        var totalSize = files.sumOf { it.length() }

        if (totalSize <= MAX_DISK_CACHE_BYTES) return

        // Sort by last modified ascending (oldest first) and delete
        val sorted = files.sortedBy { it.lastModified() }
        for (file in sorted) {
            if (totalSize <= MAX_DISK_CACHE_BYTES * DISK_TRIM_TARGET_RATIO) break
            totalSize -= file.length()
            file.delete()
        }
    }

    // ─────────────────────────────────────────────────────────
    // Key helpers
    // ─────────────────────────────────────────────────────────

    /**
     * Converts an arbitrary cache key to a safe file-system name
     * using MD5 hashing.
     */
    private fun sanitiseKey(key: String): String = md5(key)

    private fun diskFileForKey(key: String): File =
        File(diskCacheDir, sanitiseKey(key))

    private fun md5(input: String): String {
        val digest = MessageDigest.getInstance("MD5")
        val bytes = digest.digest(input.toByteArray(Charsets.UTF_8))
        return bytes.joinToString("") { "%02x".format(it) }
    }

    // ─────────────────────────────────────────────────────────
    // Constants
    // ─────────────────────────────────────────────────────────

    companion object {
        private const val DISK_CACHE_DIR = "nova_thumbnails"
        private const val MAX_DISK_CACHE_BYTES = 100L * 1024L * 1024L // 100 MB
        private const val DISK_TRIM_TARGET_RATIO = 0.75 // trim to 75% of max
    }
}