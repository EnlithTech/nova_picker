import '../../core/constants/nova_constants.dart';
import '../../domain/entities/media_asset.dart';
import '../../domain/entities/media_folder.dart';
import '../../domain/repositories/media_repository.dart';
import '../cache/disk_cache.dart';
import '../cache/lru_memory_cache.dart';
import '../datasources/media_channel.dart';

/// Concrete implementation of [MediaRepository].
///
/// Cache strategy for thumbnails:
///   1. Check [_memoryCache] (L1 — sub-ms, in-process LRU)
///   2. Check [_diskCache]   (L2 — fast, survives restarts)
///   3. Call [_channel]      (platform channel → native generation)
///   4. Write result to both L1 and L2
class MediaRepositoryImpl implements MediaRepository {
  final MediaChannel _channel;
  final ThumbnailMemoryCache _memoryCache;
  final ThumbnailDiskCache _diskCache;

  MediaRepositoryImpl({
    required MediaChannel channel,
    required ThumbnailMemoryCache memoryCache,
    required ThumbnailDiskCache diskCache,
  })  : _channel = channel,
        _memoryCache = memoryCache,
        _diskCache = diskCache;

  // ─────────────────────────────────────────────────────────
  // Permission
  // ─────────────────────────────────────────────────────────

  @override
  Future<NovaPermissionStatus> requestPermission({
    required NovaMediaType mediaType,
  }) {
    return _channel.requestPermission(mediaType: mediaType);
  }

  @override
  Future<NovaPermissionStatus> checkPermission({
    required NovaMediaType mediaType,
  }) {
    return _channel.checkPermission(mediaType: mediaType);
  }

  // ─────────────────────────────────────────────────────────
  // Assets
  // ─────────────────────────────────────────────────────────

  @override
  Future<List<MediaAsset>> fetchAssets({
    String? folderId,
    required NovaMediaType mediaType,
    required bool hdOnly,
    required int page,
    required int pageSize,
  }) {
    return _channel.fetchAssets(
      folderId: folderId,
      mediaType: mediaType,
      hdOnly: hdOnly,
      page: page,
      pageSize: pageSize,
    );
  }

  // ─────────────────────────────────────────────────────────
  // Folders
  // ─────────────────────────────────────────────────────────

  @override
  Future<List<MediaFolder>> fetchFolders({
    required NovaMediaType mediaType,
  }) {
    return _channel.fetchFolders(mediaType: mediaType);
  }

  // ─────────────────────────────────────────────────────────
  // Thumbnails
  // ─────────────────────────────────────────────────────────

  @override
  Future<List<int>?> fetchThumbnail({
    required String assetId,
    required NovaMediaType assetType,
    required int width,
    required int height,
  }) async {
    final String cacheKey = _thumbnailCacheKey(assetId, width, height);

    // ── L1 memory cache ──────────────────────────────────
    final List<int>? memoryCached = _memoryCache.get(cacheKey);
    if (memoryCached != null) return memoryCached;

    // ── L2 disk cache ────────────────────────────────────
    final List<int>? diskCached = await _diskCache.get(cacheKey);
    if (diskCached != null) {
      _memoryCache.put(cacheKey, diskCached);
      return diskCached;
    }

    // ── Platform channel ─────────────────────────────────
    final List<int>? bytes = await _channel.fetchThumbnail(
      assetId: assetId,
      assetType: assetType,
      width: width,
      height: height,
    );

    if (bytes != null) {
      _memoryCache.put(cacheKey, bytes);
      await _diskCache.put(cacheKey, bytes);
    }

    return bytes;
  }

  @override
  Future<List<List<int>>> fetchVideoFrames({
    required String assetId,
    required int frameCount,
    required int width,
    required int height,
  }) {
    return _channel.fetchVideoFrames(
      assetId: assetId,
      frameCount: frameCount,
      width: width,
      height: height,
    );
  }

  // ─────────────────────────────────────────────────────────
  // Video trim
  // ─────────────────────────────────────────────────────────

  @override
  Future<MediaAsset> trimVideo({
    required String assetId,
    required String filePath,
    required Duration start,
    required Duration end,
    required String outputPath,
  }) {
    return _channel.trimVideo(
      assetId: assetId,
      filePath: filePath,
      start: start,
      end: end,
      outputPath: outputPath,
    );
  }

  // ─────────────────────────────────────────────────────────
  // Save to library
  // ─────────────────────────────────────────────────────────

  @override
  Future<MediaAsset> saveToLibrary({
    required String filePath,
    required NovaMediaType mediaType,
  }) {
    return _channel.saveToLibrary(
      filePath: filePath,
      mediaType: mediaType,
    );
  }

  // ─────────────────────────────────────────────────────────
  // Cache management
  // ─────────────────────────────────────────────────────────

  @override
  Future<void> evictThumbnailCache({required String assetId}) async {
    // Evict from L1 memory cache — remove all sizes for this asset
    // by iterating keys that start with the asset id prefix.
    final List<String> keysToEvict =
        _memoryCache.keys.where((k) => k.startsWith(assetId)).toList();
    for (final key in keysToEvict) {
      _memoryCache.remove(key);
    }

    // Evict from L2 disk cache
    await _diskCache.evictByAssetId(assetId);

    // Evict from platform-side cache
    await _channel.evictThumbnailCache(assetId: assetId);
  }

  @override
  Future<void> clearThumbnailCache() async {
    _memoryCache.clear();
    await _diskCache.clearAll();
    await _channel.clearThumbnailCache();
  }

  // ─────────────────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────────────────

  /// Cache key for a thumbnail at a specific size.
  String _thumbnailCacheKey(String assetId, int width, int height) =>
      '${assetId}_${width}x$height';
}
