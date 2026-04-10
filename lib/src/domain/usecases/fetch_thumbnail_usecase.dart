import '../../core/constants/nova_constants.dart';
import '../../core/errors/nova_exceptions.dart';
import '../repositories/media_repository.dart';

/// Parameters for [FetchThumbnailUseCase.execute].
class FetchThumbnailParams {
  /// The platform-native asset identifier.
  final String assetId;

  /// The media type of the asset.
  final NovaMediaType assetType;

  /// The exact pixel width of the tile being rendered.
  /// The platform generates a thumbnail at exactly this size.
  final int width;

  /// The exact pixel height of the tile being rendered.
  final int height;

  const FetchThumbnailParams({
    required this.assetId,
    required this.assetType,
    required this.width,
    required this.height,
  });

  /// Cache key derived from asset id and requested dimensions.
  /// Thumbnails at different sizes are cached independently.
  String get cacheKey => '${assetId}_${width}x$height';
}

/// Fetches the thumbnail bytes for a single media asset.
///
/// Cache strategy (read):
///   1. L1 LRU memory cache  — sub-millisecond, in-process
///   2. L2 disk cache        — fast, survives app restart
///   3. Platform channel     — generates thumbnail at native layer
///
/// Cache strategy (write on miss):
///   — Result is written to both L1 and L2 before returning.
///
/// Business rules enforced:
/// — [FetchThumbnailParams.width] and [height] must be > 0.
/// — Returns `null` (never throws) when the asset cannot be found,
///   allowing the UI to show a placeholder without crashing.
/// — Throws [NovaThumbnailException] only on unexpected platform
///   errors (not on missing assets).
class FetchThumbnailUseCase {
  final MediaRepository _repository;

  const FetchThumbnailUseCase(this._repository);

  /// Executes the use case with the given [params].
  ///
  /// Returns the raw image bytes (PNG or JPEG) for the thumbnail,
  /// or `null` if the asset does not exist or has no thumbnail.
  ///
  /// Throws [NovaThumbnailException] on unexpected platform errors.
  /// Throws [ArgumentError] if width or height are ≤ 0.
  Future<List<int>?> execute(FetchThumbnailParams params) async {
    // ── Validate inputs ──────────────────────────────────────
    if (params.width <= 0) {
      throw ArgumentError.value(
        params.width,
        'width',
        'Thumbnail width must be > 0.',
      );
    }
    if (params.height <= 0) {
      throw ArgumentError.value(
        params.height,
        'height',
        'Thumbnail height must be > 0.',
      );
    }

    // ── Delegate to repository ───────────────────────────────
    // The repository implementation handles L1/L2 cache lookup
    // and platform channel fallback internally.
    final List<int>? bytes = await _repository.fetchThumbnail(
      assetId: params.assetId,
      assetType: params.assetType,
      width: params.width,
      height: params.height,
    );

    return bytes;
  }
}

/// Parameters for [FetchVideoFramesUseCase.execute].
class FetchVideoFramesParams {
  /// The platform-native asset identifier of the video.
  final String assetId;

  /// How many evenly-spaced frames to extract.
  /// Must be between 1 and 60.
  final int frameCount;

  /// The pixel width of each frame thumbnail.
  final int width;

  /// The pixel height of each frame thumbnail.
  final int height;

  const FetchVideoFramesParams({
    required this.assetId,
    required this.frameCount,
    required this.width,
    required this.height,
  });
}

/// Fetches a list of evenly-spaced frame thumbnails for the video
/// trimmer scrubber.
///
/// Business rules enforced:
/// — [FetchVideoFramesParams.frameCount] must be between 1 and 60.
/// — [FetchVideoFramesParams.width] and [height] must be > 0.
/// — Returns an empty list (never throws) when the asset cannot
///   be found, allowing the scrubber to render without frames.
class FetchVideoFramesUseCase {
  final MediaRepository _repository;

  const FetchVideoFramesUseCase(this._repository);

  /// Executes the use case with the given [params].
  ///
  /// Returns a list of raw image byte arrays, one per frame.
  /// The list length equals [FetchVideoFramesParams.frameCount]
  /// unless fewer frames are available.
  ///
  /// Throws [ArgumentError] if params are out of valid range.
  Future<List<List<int>>> execute(FetchVideoFramesParams params) async {
    // ── Validate inputs ──────────────────────────────────────
    if (params.frameCount < 1 || params.frameCount > 60) {
      throw ArgumentError.value(
        params.frameCount,
        'frameCount',
        'Frame count must be between 1 and 60.',
      );
    }
    if (params.width <= 0) {
      throw ArgumentError.value(
        params.width,
        'width',
        'Frame width must be > 0.',
      );
    }
    if (params.height <= 0) {
      throw ArgumentError.value(
        params.height,
        'height',
        'Frame height must be > 0.',
      );
    }

    // ── Delegate to repository ───────────────────────────────
    final List<List<int>> frames = await _repository.fetchVideoFrames(
      assetId: params.assetId,
      frameCount: params.frameCount,
      width: params.width,
      height: params.height,
    );

    return frames;
  }
}
