import '../constants/nova_constants.dart';

/// Base class for all exceptions thrown by the nova_picker package.
///
/// All Nova exceptions carry a human-readable [message] and an
/// optional [cause] for the underlying error that triggered this one.
sealed class NovaException implements Exception {
  /// A human-readable description of what went wrong.
  final String message;

  /// The underlying error or exception that caused this one, if any.
  final Object? cause;

  const NovaException(this.message, {this.cause});

  @override
  String toString() => '$runtimeType: $message'
      '${cause != null ? '\nCaused by: $cause' : ''}';
}

// ─── Permission ────────────────────────────────────────────────

/// Thrown when a required OS permission has not been granted.
final class NovaPermissionException extends NovaException {
  /// The permission status that caused this exception.
  final NovaPermissionStatus status;

  const NovaPermissionException(
    super.message, {
    required this.status,
    super.cause,
  });
}

// ─── Media library ─────────────────────────────────────────────

/// Thrown when a media library operation fails.
final class NovaMediaException extends NovaException {
  const NovaMediaException(super.message, {super.cause});
}

/// Thrown when a requested [MediaAsset] cannot be found.
final class NovaAssetNotFoundException extends NovaMediaException {
  /// The asset id that could not be located.
  final String assetId;

  const NovaAssetNotFoundException({
    required this.assetId,
    String? message,
    Object? cause,
  }) : super(
          message ?? 'Asset not found: $assetId',
          cause: cause,
        );
}

// ─── Thumbnail ─────────────────────────────────────────────────

/// Thrown when thumbnail generation or loading fails.
final class NovaThumbnailException extends NovaException {
  /// The asset id for which thumbnail generation failed.
  final String assetId;

  const NovaThumbnailException({
    required this.assetId,
    String? message,
    Object? cause,
  }) : super(
          message ?? 'Thumbnail generation failed for asset: $assetId',
          cause: cause,
        );
}

// ─── Video trim ────────────────────────────────────────────────

/// Thrown when a video trim operation fails.
final class NovaTrimException extends NovaException {
  /// The asset id of the video that failed to trim.
  final String assetId;

  const NovaTrimException({
    required this.assetId,
    String? message,
    Object? cause,
  }) : super(
          message ?? 'Video trim failed for asset: $assetId',
          cause: cause,
        );
}

// ─── Camera ────────────────────────────────────────────────────

/// Thrown when a camera hardware operation fails.
final class NovaCameraException extends NovaException {
  /// The specific camera error code returned by the platform, if any.
  final String? errorCode;

  const NovaCameraException(
    super.message, {
    this.errorCode,
    super.cause,
  });
}

/// Thrown when the camera is used before [CameraRepository.initialise]
/// has completed successfully.
final class NovaCameraNotInitialisedException extends NovaCameraException {
  const NovaCameraNotInitialisedException()
      : super(
          'Camera has not been initialised. '
          'Call CameraRepository.initialise() first.',
        );
}

/// Thrown when [CameraRepository.startVideoRecording] is called
/// while a recording is already in progress.
final class NovaAlreadyRecordingException extends NovaCameraException {
  const NovaAlreadyRecordingException()
      : super('A video recording is already in progress.');
}

/// Thrown when [CameraRepository.stopVideoRecording] is called
/// when no recording is in progress.
final class NovaNotRecordingException extends NovaCameraException {
  const NovaNotRecordingException()
      : super('No video recording is currently in progress.');
}

// ─── Cache ─────────────────────────────────────────────────────

/// Thrown when a cache read or write operation fails.
final class NovaCacheException extends NovaException {
  const NovaCacheException(super.message, {super.cause});
}

// ─── Platform channel ──────────────────────────────────────────

/// Thrown when the native platform channel returns an unexpected
/// response or throws a [PlatformException].
final class NovaPlatformException extends NovaException {
  /// The platform error code (mirrors [PlatformException.code]).
  final String code;

  /// The platform error details (mirrors [PlatformException.details]).
  final Object? details;

  const NovaPlatformException({
    required this.code,
    String? message,
    this.details,
    Object? cause,
  }) : super(
          message ?? 'Platform error: $code',
          cause: cause,
        );
}

// ─── Helpers ───────────────────────────────────────────────────

/// Extension helpers on [NovaException] for common checks.
extension NovaExceptionX on NovaException {
  /// Whether this exception is a permission-related failure.
  bool get isPermissionError => this is NovaPermissionException;

  /// Whether this exception is a camera hardware failure.
  bool get isCameraError => this is NovaCameraException;

  /// Whether this exception originated from the platform channel.
  bool get isPlatformError => this is NovaPlatformException;

  /// Whether the user needs to open Settings to resolve this error.
  bool get requiresSettingsNavigation {
    if (this is NovaPermissionException) {
      return (this as NovaPermissionException).status ==
          NovaPermissionStatus.permanentlyDenied;
    }
    return false;
  }
}
