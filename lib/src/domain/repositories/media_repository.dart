import '../../core/constants/nova_constants.dart';
import '../entities/media_asset.dart';
import '../entities/media_folder.dart';

/// Abstract contract for accessing the device media library.
///
/// The concrete implementation lives in
/// [MediaRepositoryImpl] (data layer).
/// Use cases depend only on this interface.
abstract interface class MediaRepository {
  /// Requests the appropriate media library permission from the OS.
  ///
  /// Returns the resulting [NovaPermissionStatus].
  /// Must be called before any other method on this repository.
  Future<NovaPermissionStatus> requestPermission({
    required NovaMediaType mediaType,
  });

  /// Returns the current media library permission status without
  /// prompting the user.
  Future<NovaPermissionStatus> checkPermission({
    required NovaMediaType mediaType,
  });

  /// Fetches a paginated list of [MediaAsset] objects.
  ///
  /// [folderId] — the folder to load assets from.
  ///   Pass the [MediaFolder.id] of the desired folder.
  ///   Pass `null` to load from all folders.
  ///
  /// [mediaType] — filter by image, video, or mixed.
  ///
  /// [hdOnly] — when `true`, only HD assets are returned.
  ///
  /// [page] — zero-based page index.
  ///
  /// [pageSize] — number of assets per page.
  ///
  /// Returns assets sorted by [createdAt] descending (newest first).
  Future<List<MediaAsset>> fetchAssets({
    String? folderId,
    required NovaMediaType mediaType,
    required bool hdOnly,
    required int page,
    required int pageSize,
  });

  /// Fetches all media folders/albums on the device.
  ///
  /// [mediaType] — only folders containing this type are returned.
  ///
  /// The returned list always starts with:
  ///   1. Smart Recents virtual folder
  ///   2. All Media virtual folder
  ///   3. Real folders sorted by asset count descending.
  Future<List<MediaFolder>> fetchFolders({
    required NovaMediaType mediaType,
  });

  /// Fetches a thumbnail for the asset identified by [assetId].
  ///
  /// [width] and [height] are the exact pixel dimensions of the
  /// tile being rendered — the platform will generate a thumbnail
  /// at exactly this size for pixel-perfect display.
  ///
  /// Returns the raw PNG/JPEG bytes of the thumbnail, or `null`
  /// if the asset could not be found or the thumbnail could not
  /// be generated.
  Future<List<int>?> fetchThumbnail({
    required String assetId,
    required NovaMediaType assetType,
    required int width,
    required int height,
  });

  /// Fetches a list of frame thumbnail byte arrays for the video
  /// identified by [assetId].
  ///
  /// [frameCount] — how many evenly-spaced frames to extract.
  /// [width] and [height] — dimensions per frame thumbnail.
  ///
  /// Used by the video trimmer scrubber.
  Future<List<List<int>>> fetchVideoFrames({
    required String assetId,
    required int frameCount,
    required int width,
    required int height,
  });

  /// Trims the video at [assetId] between [start] and [end].
  ///
  /// [outputPath] — the absolute file path where the trimmed
  /// video should be written.
  ///
  /// Returns the [MediaAsset] for the newly trimmed file,
  /// or throws a [NovaTrimException] on failure.
  Future<MediaAsset> trimVideo({
    required String assetId,
    required String filePath,
    required Duration start,
    required Duration end,
    required String outputPath,
  });

  /// Saves a file at [filePath] to the device media library.
  ///
  /// Returns the [MediaAsset] representing the saved item.
  Future<MediaAsset> saveToLibrary({
    required String filePath,
    required NovaMediaType mediaType,
  });

  /// Deletes the disk-cache entry for [assetId], if one exists.
  Future<void> evictThumbnailCache({required String assetId});

  /// Clears the entire thumbnail disk cache.
  Future<void> clearThumbnailCache();
}
