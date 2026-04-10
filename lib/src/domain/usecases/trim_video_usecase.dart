import '../../core/constants/nova_constants.dart';
import '../../core/errors/nova_exceptions.dart';
import '../../core/utils/file_utils.dart';
import '../entities/media_asset.dart';
import '../repositories/media_repository.dart';

/// Parameters for [TrimVideoUseCase.execute].
class TrimVideoParams {
  /// The asset to trim.
  final MediaAsset asset;

  /// The start point of the desired clip.
  /// Must be ≥ [Duration.zero].
  final Duration start;

  /// The end point of the desired clip.
  /// Must be > [start] and ≤ [asset.duration].
  final Duration end;

  /// Optional maximum clip duration.
  ///
  /// When set, ([end] − [start]) must not exceed this value.
  /// The use case enforces this constraint before calling the
  /// platform — it does not silently clamp.
  final Duration? maxDuration;

  /// Directory where the trimmed file will be written.
  /// Defaults to the application's temporary directory.
  /// The use case generates a unique filename within this directory.
  final String? outputDirectory;

  const TrimVideoParams({
    required this.asset,
    required this.start,
    required this.end,
    this.maxDuration,
    this.outputDirectory,
  });

  /// The duration of the requested clip ([end] − [start]).
  Duration get clipDuration => end - start;
}

/// Trims a video asset to the specified [start]→[end] range.
///
/// Business rules enforced:
/// — The asset must be a video ([NovaMediaType.video]).
/// — [start] must be ≥ [Duration.zero].
/// — [end] must be > [start].
/// — [end] must be ≤ [MediaAsset.duration] (asset total duration).
/// — ([end] − [start]) must not exceed [TrimVideoParams.maxDuration]
///   when it is set.
/// — A unique output file path is generated so successive trims
///   of the same asset never overwrite each other.
class TrimVideoUseCase {
  final MediaRepository _repository;

  const TrimVideoUseCase(this._repository);

  /// Executes the trim with the given [params].
  ///
  /// Returns the [MediaAsset] for the newly trimmed video file.
  ///
  /// Throws:
  /// — [ArgumentError] if any parameter violates a business rule.
  /// — [NovaTrimException] if the platform trim operation fails.
  /// — [NovaAssetNotFoundException] if the source asset is missing.
  Future<MediaAsset> execute(TrimVideoParams params) async {
    final MediaAsset asset = params.asset;

    // ── Validate asset type ──────────────────────────────────
    if (asset.type != NovaMediaType.video) {
      throw ArgumentError.value(
        asset.type,
        'asset.type',
        'TrimVideoUseCase can only trim video assets.',
      );
    }

    // ── Validate asset has a known duration ──────────────────
    if (asset.duration == null) {
      throw ArgumentError.value(
        null,
        'asset.duration',
        'Cannot trim a video asset with unknown duration.',
      );
    }

    final Duration totalDuration = asset.duration!;

    // ── Validate start ───────────────────────────────────────
    if (params.start < Duration.zero) {
      throw ArgumentError.value(
        params.start,
        'start',
        'Trim start must be ≥ Duration.zero.',
      );
    }

    if (params.start >= totalDuration) {
      throw ArgumentError.value(
        params.start,
        'start',
        'Trim start (${params.start}) must be less than '
            'asset duration ($totalDuration).',
      );
    }

    // ── Validate end ─────────────────────────────────────────
    if (params.end <= params.start) {
      throw ArgumentError.value(
        params.end,
        'end',
        'Trim end (${params.end}) must be greater than '
            'trim start (${params.start}).',
      );
    }

    if (params.end > totalDuration) {
      throw ArgumentError.value(
        params.end,
        'end',
        'Trim end (${params.end}) exceeds '
            'asset duration ($totalDuration).',
      );
    }

    // ── Enforce maxDuration ──────────────────────────────────
    if (params.maxDuration != null &&
        params.clipDuration > params.maxDuration!) {
      throw ArgumentError.value(
        params.clipDuration,
        'clipDuration',
        'Clip duration (${params.clipDuration}) exceeds '
            'maxDuration (${params.maxDuration}).',
      );
    }

    // ── Build output path ────────────────────────────────────
    final String outputPath = await FileUtils.buildTrimOutputPath(
      sourceAsset: asset,
      outputDirectory: params.outputDirectory,
    );

    // ── Delegate to repository ───────────────────────────────
    final MediaAsset trimmedAsset = await _repository.trimVideo(
      assetId: asset.id,
      filePath: asset.filePath,
      start: params.start,
      end: params.end,
      outputPath: outputPath,
    );

    return trimmedAsset;
  }
}
