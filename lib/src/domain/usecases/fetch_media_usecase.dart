import '../../core/constants/nova_constants.dart';
import '../../core/errors/nova_exceptions.dart';
import '../entities/media_asset.dart';
import '../repositories/media_repository.dart';

/// Parameters for [FetchMediaUseCase.execute].
class FetchMediaParams {
  /// The folder to load assets from.
  /// `null` loads from all folders.
  final String? folderId;

  /// Filter by image, video, or mixed.
  final NovaMediaType mediaType;

  /// When `true`, only HD assets are returned.
  final bool hdOnly;

  /// Zero-based page index for pagination.
  final int page;

  /// Number of assets per page. Must be between 1 and 200.
  final int pageSize;

  const FetchMediaParams({
    this.folderId,
    required this.mediaType,
    this.hdOnly = false,
    required this.page,
    this.pageSize = 60,
  });
}

/// Fetches a paginated list of [MediaAsset] objects from the
/// device media library.
///
/// Business rules enforced:
/// — [FetchMediaParams.pageSize] must be between 1 and 200.
/// — [FetchMediaParams.page] must be ≥ 0.
/// — Permission must be [NovaPermissionStatus.granted] or
///   [NovaPermissionStatus.limited] before assets can be loaded.
///   If permission is denied, a [NovaPermissionException] is thrown.
class FetchMediaUseCase {
  final MediaRepository _repository;

  const FetchMediaUseCase(this._repository);

  /// Executes the use case with the given [params].
  ///
  /// Returns an ordered list of [MediaAsset] objects (newest first).
  /// Returns an empty list when no more assets are available.
  ///
  /// Throws:
  /// — [NovaPermissionException] if library access is denied.
  /// — [NovaMediaException] if the platform channel call fails.
  /// — [ArgumentError] if params are out of valid range.
  Future<List<MediaAsset>> execute(FetchMediaParams params) async {
    // ── Validate inputs ──────────────────────────────────────
    if (params.page < 0) {
      throw ArgumentError.value(
        params.page,
        'page',
        'Page index must be ≥ 0.',
      );
    }
    if (params.pageSize < 1 || params.pageSize > 200) {
      throw ArgumentError.value(
        params.pageSize,
        'pageSize',
        'Page size must be between 1 and 200.',
      );
    }

    // ── Check permission ─────────────────────────────────────
    final NovaPermissionStatus status = await _repository.checkPermission(
      mediaType: params.mediaType,
    );

    if (status == NovaPermissionStatus.denied ||
        status == NovaPermissionStatus.permanentlyDenied) {
      throw NovaPermissionException(
        'Media library permission is $status. '
        'Cannot load assets without permission.',
        status: status,
      );
    }

    // ── Fetch assets ─────────────────────────────────────────
    final List<MediaAsset> assets = await _repository.fetchAssets(
      folderId: params.folderId,
      mediaType: params.mediaType,
      hdOnly: params.hdOnly,
      page: params.page,
      pageSize: params.pageSize,
    );

    return assets;
  }
}
