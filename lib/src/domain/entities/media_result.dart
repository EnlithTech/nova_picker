import 'package:flutter/foundation.dart';
import '../../core/constants/nova_constants.dart';
import 'media_asset.dart';

/// The result returned by [NovaPicker] after the user completes
/// or dismisses a pick, capture, or edit session.
///
/// Use a switch expression to handle all cases exhaustively:
/// ```dart
/// switch (result) {
///   case MediaResultSuccess(:final assets) =>
///     print('User picked ${assets.length} asset(s)');
///   case MediaResultCancelled() =>
///     print('User dismissed the picker');
///   case MediaResultError(:final exception) =>
///     print('Something went wrong: $exception');
/// }
/// ```
sealed class MediaResult {
  const MediaResult();
}

/// The user successfully selected or captured one or more assets.
@immutable
final class MediaResultSuccess extends MediaResult {
  /// The ordered list of assets the user selected or captured.
  /// Maintains the order in which the user selected them.
  final List<MediaAsset> assets;

  /// How the picker was presented when the assets were obtained.
  final NovaPickerMode pickerMode;

  /// Whether the assets were edited before being returned.
  final bool wasEdited;

  /// The timestamp when the user confirmed their selection.
  final DateTime completedAt;

  const MediaResultSuccess({
    required this.assets,
    required this.pickerMode,
    this.wasEdited = false,
    required this.completedAt,
  });

  /// Convenience factory with [completedAt] defaulting to now.
  factory MediaResultSuccess.now({
    required List<MediaAsset> assets,
    required NovaPickerMode pickerMode,
    bool wasEdited = false,
  }) {
    return MediaResultSuccess(
      assets: assets,
      pickerMode: pickerMode,
      wasEdited: wasEdited,
      completedAt: DateTime.now(),
    );
  }

  /// The first (or only) selected asset.
  /// Throws [StateError] if [assets] is empty.
  MediaAsset get first => assets.first;

  /// The first asset, or `null` if [assets] is empty.
  MediaAsset? get firstOrNull => assets.isEmpty ? null : assets.first;

  /// Whether exactly one asset was selected.
  bool get isSingleSelection => assets.length == 1;

  /// All image assets from the selection.
  List<MediaAsset> get images =>
      assets.where((a) => a.type == NovaMediaType.image).toList();

  /// All video assets from the selection.
  List<MediaAsset> get videos =>
      assets.where((a) => a.type == NovaMediaType.video).toList();

  @override
  String toString() => 'MediaResultSuccess('
      'assets: ${assets.length}, '
      'pickerMode: $pickerMode, '
      'wasEdited: $wasEdited'
      ')';
}

/// The user dismissed the picker without selecting anything.
@immutable
final class MediaResultCancelled extends MediaResult {
  const MediaResultCancelled();

  @override
  String toString() => 'MediaResultCancelled()';
}

/// An error occurred during the pick, capture, or edit session.
@immutable
final class MediaResultError extends MediaResult {
  /// The exception that caused the failure.
  final Object exception;

  /// An optional human-readable description of what went wrong.
  final String? message;

  const MediaResultError({
    required this.exception,
    this.message,
  });

  @override
  String toString() => 'MediaResultError('
      'exception: $exception, '
      'message: $message'
      ')';
}

/// Extension helpers on [MediaResult] for common patterns.
extension MediaResultX on MediaResult {
  /// Whether this result is a successful selection.
  bool get isSuccess => this is MediaResultSuccess;

  /// Whether the user cancelled.
  bool get isCancelled => this is MediaResultCancelled;

  /// Whether an error occurred.
  bool get isError => this is MediaResultError;

  /// Returns the [MediaResultSuccess] or `null` if not a success.
  MediaResultSuccess? get asSuccess =>
      this is MediaResultSuccess ? this as MediaResultSuccess : null;

  /// Returns the [MediaResultError] or `null` if not an error.
  MediaResultError? get asError =>
      this is MediaResultError ? this as MediaResultError : null;

  /// Calls [onSuccess], [onCancelled], or [onError] depending on
  /// the result type and returns the value produced by the callback.
  T when<T>({
    required T Function(MediaResultSuccess success) onSuccess,
    required T Function() onCancelled,
    required T Function(MediaResultError error) onError,
  }) {
    return switch (this) {
      final MediaResultSuccess s => onSuccess(s),
      MediaResultCancelled() => onCancelled(),
      final MediaResultError e => onError(e),
    };
  }

  /// Like [when] but only [onSuccess] is required.
  /// Unhandled cases return `null`.
  T? maybeWhen<T>({
    T Function(MediaResultSuccess success)? onSuccess,
    T Function()? onCancelled,
    T Function(MediaResultError error)? onError,
  }) {
    return switch (this) {
      final MediaResultSuccess s => onSuccess?.call(s),
      MediaResultCancelled() => onCancelled?.call(),
      final MediaResultError e => onError?.call(e),
    };
  }
}
