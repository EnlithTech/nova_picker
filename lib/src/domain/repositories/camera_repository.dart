import 'package:flutter/widgets.dart';
import '../../core/constants/nova_constants.dart';
import '../entities/media_asset.dart';

/// Abstract contract for camera hardware operations.
abstract interface class CameraRepository {
  // ─── Lifecycle ───────────────────────────────────────────────

  Future<NovaPermissionStatus> requestPermission({
    bool includeAudio = true,
  });

  Future<NovaPermissionStatus> checkPermission();

  /// Initialises the camera session for the given [lens].
  ///
  /// Returns the Flutter **texture ID** registered by the native
  /// side via [TextureRegistry] (Android) or
  /// [FlutterTextureRegistry] (iOS).
  /// Pass this ID directly to [Texture(textureId:)] to render
  /// the live camera preview.
  Future<int> initialise({
    required NovaCameraLens lens,
    required NovaVideoQuality videoQuality,
  });

  Future<void> dispose();

  bool get isInitialised;

  // ─── Preview ─────────────────────────────────────────────────

  /// Builds the live preview widget using the registered texture ID.
  Widget buildPreviewWidget();

  int get previewWidth;
  int get previewHeight;

  // ─── Capture ─────────────────────────────────────────────────

  Future<MediaAsset> capturePhoto({NovaFlashMode? flashMode});

  Future<void> startVideoRecording({Duration? maxDuration});

  Future<MediaAsset> stopVideoRecording();

  bool get isRecording;

  Stream<Duration> get recordingDurationStream;

  // ─── Controls ────────────────────────────────────────────────

  Future<void> flipLens();

  NovaCameraLens get currentLens;

  Future<void> setFlashMode(NovaFlashMode mode);

  NovaFlashMode get currentFlashMode;

  Future<void> setZoomLevel(double level);

  double get currentZoomLevel;

  double get maxZoomLevel;

  Future<void> setFocusPoint({required double x, required double y});

  Future<void> adjustExposure(double delta);

  Future<void> setAspectRatio(NovaAspectRatio ratio);

  NovaAspectRatio get currentAspectRatio;

  Future<void> resetToAutoFocus();
}
