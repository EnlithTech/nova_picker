import 'package:flutter/services.dart';
import '../../core/constants/nova_constants.dart';
import '../../core/errors/nova_exceptions.dart';
import '../../domain/entities/media_asset.dart';

/// Dart-side client for the `com.novapicker/camera` platform channel.
class CameraChannel {
  static const MethodChannel _channel = MethodChannel('com.novapicker/camera');

  // ─────────────────────────────────────────────────────────
  // Permission
  // ─────────────────────────────────────────────────────────

  Future<NovaPermissionStatus> checkPermission() async {
    try {
      final String result = await _channel.invokeMethod<String>(
            'camera.checkPermission',
          ) ??
          'denied';
      return _parsePermissionStatus(result);
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<NovaPermissionStatus> requestPermission() async {
    try {
      final String result = await _channel.invokeMethod<String>(
            'camera.requestPermission',
          ) ??
          'denied';
      return _parsePermissionStatus(result);
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Lifecycle
  // ─────────────────────────────────────────────────────────

  /// Initialises the camera session on the native side.
  ///
  /// Returns the Flutter **texture ID** that the native side
  /// registered with [TextureRegistry] (Android) or
  /// [FlutterTextureRegistry] (iOS).
  ///
  /// The Dart layer renders the live preview with:
  /// ```dart
  /// Texture(textureId: textureId)
  /// ```
  Future<int> initialise({
    required NovaCameraLens lens,
    required NovaVideoQuality videoQuality,
  }) async {
    try {
      final int? textureId = await _channel.invokeMethod<int>(
        'camera.initialise',
        {
          'lens': _lensString(lens),
          'videoQuality': _qualityString(videoQuality),
        },
      );
      if (textureId == null) {
        throw const NovaCameraException(
          'camera.initialise returned null — native side did not register a texture',
        );
      }
      return textureId;
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<void> dispose() async {
    try {
      await _channel.invokeMethod<void>('camera.dispose');
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Capture
  // ─────────────────────────────────────────────────────────

  Future<MediaAsset> capturePhoto({NovaFlashMode? flashMode}) async {
    try {
      final Map<dynamic, dynamic>? raw =
          await _channel.invokeMapMethod<dynamic, dynamic>(
        'camera.capturePhoto',
        {
          if (flashMode != null) 'flashMode': _flashModeString(flashMode),
        },
      );
      if (raw == null) {
        throw const NovaCameraException('capturePhoto returned null result');
      }
      return MediaAsset.fromMap(Map<String, dynamic>.from(raw));
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<void> startVideoRecording({Duration? maxDuration}) async {
    try {
      await _channel.invokeMethod<void>(
        'camera.startRecording',
        {
          if (maxDuration != null) 'maxDurationMs': maxDuration.inMilliseconds,
        },
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<MediaAsset> stopVideoRecording() async {
    try {
      final Map<dynamic, dynamic>? raw =
          await _channel.invokeMapMethod<dynamic, dynamic>(
        'camera.stopRecording',
      );
      if (raw == null) {
        throw const NovaCameraException('stopRecording returned null result');
      }
      return MediaAsset.fromMap(Map<String, dynamic>.from(raw));
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Controls
  // ─────────────────────────────────────────────────────────

  Future<void> flipLens() async {
    try {
      await _channel.invokeMethod<void>('camera.flipLens');
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<void> setFlashMode(NovaFlashMode mode) async {
    try {
      await _channel.invokeMethod<void>(
        'camera.setFlash',
        {'mode': _flashModeString(mode)},
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<void> setZoomLevel(double level) async {
    try {
      await _channel.invokeMethod<void>(
        'camera.setZoom',
        {'level': level},
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<void> setFocusPoint({required double x, required double y}) async {
    try {
      await _channel.invokeMethod<void>(
        'camera.setFocus',
        {'x': x, 'y': y},
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<void> adjustExposure(double delta) async {
    try {
      await _channel.invokeMethod<void>(
        'camera.adjustExposure',
        {'delta': delta},
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<void> setAspectRatio(NovaAspectRatio ratio) async {
    try {
      await _channel.invokeMethod<void>(
        'camera.setAspectRatio',
        {'ratio': _aspectRatioString(ratio)},
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<void> resetToAutoFocus() async {
    try {
      await _channel.invokeMethod<void>('camera.resetFocus');
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────────────────

  String _lensString(NovaCameraLens lens) =>
      lens == NovaCameraLens.front ? 'front' : 'rear';

  String _flashModeString(NovaFlashMode mode) => switch (mode) {
        NovaFlashMode.off => 'off',
        NovaFlashMode.on => 'on',
        NovaFlashMode.auto => 'auto',
        NovaFlashMode.torch => 'torch',
      };

  String _qualityString(NovaVideoQuality quality) => switch (quality) {
        NovaVideoQuality.low => 'low',
        NovaVideoQuality.medium => 'medium',
        NovaVideoQuality.high => 'high',
        NovaVideoQuality.max => 'max',
      };

  String _aspectRatioString(NovaAspectRatio ratio) => switch (ratio) {
        NovaAspectRatio.free => 'free',
        NovaAspectRatio.square => 'square',
        NovaAspectRatio.ratio4x3 => '4:3',
        NovaAspectRatio.ratio16x9 => '16:9',
        NovaAspectRatio.ratio9x16 => '9:16',
        NovaAspectRatio.ratio3x4 => '3:4',
        NovaAspectRatio.full => 'full',
      };

  NovaPermissionStatus _parsePermissionStatus(String raw) => switch (raw) {
        'granted' => NovaPermissionStatus.granted,
        'limited' => NovaPermissionStatus.limited,
        'denied' => NovaPermissionStatus.denied,
        'permanentlyDenied' => NovaPermissionStatus.permanentlyDenied,
        'undetermined' => NovaPermissionStatus.undetermined,
        _ => NovaPermissionStatus.denied,
      };

  NovaException _mapPlatformException(PlatformException e) {
    return switch (e.code) {
      'PERMISSION_DENIED' => NovaPermissionException(
          e.message ?? 'Camera permission denied',
          status: NovaPermissionStatus.denied,
          cause: e,
        ),
      'CAMERA_ERROR' => NovaCameraException(
          e.message ?? 'Camera error',
          errorCode: e.code,
          cause: e,
        ),
      'NO_ACTIVITY' => NovaCameraException(
          e.message ?? 'No activity available',
          errorCode: e.code,
          cause: e,
        ),
      _ => NovaPlatformException(
          code: e.code,
          message: e.message,
          details: e.details,
          cause: e,
        ),
    };
  }
}
