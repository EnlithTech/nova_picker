import '../../core/constants/nova_constants.dart';
import '../../core/errors/nova_exceptions.dart';
import '../entities/media_folder.dart';
import '../repositories/media_repository.dart';

/// Parameters for [FetchFoldersUseCase.execute].
class FetchFoldersParams {
  /// Filter folders by media type.
  /// Only folders containing at least one asset of this type
  /// are returned.
  final NovaMediaType mediaType;

  /// Whether the Smart Recents virtual folder should be included
  /// at the top of the result list.
  /// Defaults to `true`.
  final bool includeSmartRecents;

  /// Whether the All Media virtual folder should be included
  /// after Smart Recents in the result list.
  /// Defaults to `true`.
  final bool includeAllMedia;

  const FetchFoldersParams({
    required this.mediaType,
    this.includeSmartRecents = true,
    this.includeAllMedia = true,
  });
}

/// Fetches all media folders/albums visible to the picker.
///
/// Business rules enforced:
/// — Permission must be granted or limited before folders load.
///   If denied, a [NovaPermissionException] is thrown.
/// — The Smart Recents virtual folder is always first (when enabled).
/// — The All Media virtual folder is always second (when enabled).
/// — Real folders are sorted by [MediaFolder.assetCount] descending
///   so the most populated albums appear at the top.
/// — Empty folders (assetCount == 0) are filtered out.
class FetchFoldersUseCase {
  final MediaRepository _repository;

  const FetchFoldersUseCase(this._repository);

  /// Executes the use case with the given [params].
  ///
  /// Returns the ordered list of [MediaFolder] objects.
  ///
  /// Throws:
  /// — [NovaPermissionException] if library access is denied.
  /// — [NovaMediaException] if the platform channel call fails.
  Future<List<MediaFolder>> execute(FetchFoldersParams params) async {
    // ── Check permission ─────────────────────────────────────
    final NovaPermissionStatus status = await _repository.checkPermission(
      mediaType: params.mediaType,
    );

    if (status == NovaPermissionStatus.denied ||
        status == NovaPermissionStatus.permanentlyDenied) {
      throw NovaPermissionException(
        'Media library permission is $status. '
        'Cannot load folders without permission.',
        status: status,
      );
    }

    // ── Fetch raw folder list from repository ────────────────
    final List<MediaFolder> rawFolders = await _repository.fetchFolders(
      mediaType: params.mediaType,
    );

    // ── Filter out virtual folders returned by platform ──────
    // The platform implementation may or may not include virtual
    // folders — we control their presence here in the domain layer.
    final List<MediaFolder> realFolders =
        rawFolders.where((f) => !f.isSmartRecents && !f.isAllMedia).toList();

    // ── Filter empty folders ─────────────────────────────────
    final List<MediaFolder> nonEmptyFolders =
        realFolders.where((f) => f.assetCount > 0).toList();

    // ── Sort by asset count descending ───────────────────────
    nonEmptyFolders.sort((a, b) => b.assetCount.compareTo(a.assetCount));

    // ── Compute totals for virtual folders ───────────────────
    final int totalAssets = nonEmptyFolders.fold(
      0,
      (sum, f) => sum + f.assetCount,
    );

    final MediaFolder? mostRecentFolder =
        nonEmptyFolders.isNotEmpty ? nonEmptyFolders.first : null;

    // ── Build final ordered list ─────────────────────────────
    final List<MediaFolder> result = [];

    if (params.includeSmartRecents) {
      result.add(MediaFolder.smartRecents(assetCount: totalAssets));
    }

    if (params.includeAllMedia) {
      result.add(
        MediaFolder.allMedia(
          assetCount: totalAssets,
          coverAssetId: mostRecentFolder?.coverAssetId,
          coverAssetPath: mostRecentFolder?.coverAssetPath,
          coverAssetType: mostRecentFolder?.coverAssetType,
        ),
      );
    }

    result.addAll(nonEmptyFolders);

    return result;
  }
}
