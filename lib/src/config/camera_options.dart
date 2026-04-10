import 'package:flutter/foundation.dart';
import '../core/constants/nova_constants.dart';

/// Configuration for the Nova camera screen.
@immutable
class CameraOptions {
  final NovaCameraLens initialLens;
  final NovaFlashMode initialFlashMode;
  final NovaAspectRatio initialAspectRatio;
  final NovaVideoQuality videoQuality;
  final NovaSelfTimer initialSelfTimer;
  final bool showGridOverlay;
  final bool enableSelfTimer;
  final bool hapticsEnabled;
  final bool enableAspectRatioSelector;
  final bool enableVideoQualitySelector;
  final bool enableFlashControl;
  final bool enableLensFlip;
  final bool enablePinchToZoom;
  final bool enableTapToFocus;
  final bool enableVideoCapture;
  final bool showGalleryStrip;
  final Duration? maxVideoDuration;
  final double maxZoomLevel;

  /// Title shown on the permission denied screen.
  ///
  /// Defaults to a generic `'Camera Access Required'`.
  /// Override to match your app's branding or localisation.
  final String permissionRationaleTitle;

  /// Body message shown on the permission denied screen.
  ///
  /// Defaults to a generic, app-neutral message.
  /// Override to match your app's branding or localisation.
  final String permissionRationaleMessage;

  const CameraOptions({
    this.initialLens = NovaCameraLens.rear,
    this.initialFlashMode = NovaFlashMode.off,
    this.initialAspectRatio = NovaAspectRatio.full,
    this.videoQuality = NovaVideoQuality.high,
    this.initialSelfTimer = NovaSelfTimer.off,
    this.showGridOverlay = false,
    this.enableSelfTimer = true,
    this.hapticsEnabled = true,
    this.enableAspectRatioSelector = true,
    this.enableVideoQualitySelector = true,
    this.enableFlashControl = true,
    this.enableLensFlip = true,
    this.enablePinchToZoom = true,
    this.enableTapToFocus = true,
    this.enableVideoCapture = true,
    this.showGalleryStrip = true,
    this.maxVideoDuration,
    this.maxZoomLevel = 8.0,
    this.permissionRationaleTitle = 'Camera Access Required',
    this.permissionRationaleMessage =
        'Camera access is required to capture photos and videos.',
  });

  CameraOptions copyWith({
    NovaCameraLens? initialLens,
    NovaFlashMode? initialFlashMode,
    NovaAspectRatio? initialAspectRatio,
    NovaVideoQuality? videoQuality,
    NovaSelfTimer? initialSelfTimer,
    bool? showGridOverlay,
    bool? enableSelfTimer,
    bool? hapticsEnabled,
    bool? enableAspectRatioSelector,
    bool? enableVideoQualitySelector,
    bool? enableFlashControl,
    bool? enableLensFlip,
    bool? enablePinchToZoom,
    bool? enableTapToFocus,
    bool? enableVideoCapture,
    bool? showGalleryStrip,
    Duration? maxVideoDuration,
    double? maxZoomLevel,
    String? permissionRationaleTitle,
    String? permissionRationaleMessage,
  }) {
    return CameraOptions(
      initialLens: initialLens ?? this.initialLens,
      initialFlashMode: initialFlashMode ?? this.initialFlashMode,
      initialAspectRatio: initialAspectRatio ?? this.initialAspectRatio,
      videoQuality: videoQuality ?? this.videoQuality,
      initialSelfTimer: initialSelfTimer ?? this.initialSelfTimer,
      showGridOverlay: showGridOverlay ?? this.showGridOverlay,
      enableSelfTimer: enableSelfTimer ?? this.enableSelfTimer,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      enableAspectRatioSelector:
          enableAspectRatioSelector ?? this.enableAspectRatioSelector,
      enableVideoQualitySelector:
          enableVideoQualitySelector ?? this.enableVideoQualitySelector,
      enableFlashControl: enableFlashControl ?? this.enableFlashControl,
      enableLensFlip: enableLensFlip ?? this.enableLensFlip,
      enablePinchToZoom: enablePinchToZoom ?? this.enablePinchToZoom,
      enableTapToFocus: enableTapToFocus ?? this.enableTapToFocus,
      enableVideoCapture: enableVideoCapture ?? this.enableVideoCapture,
      showGalleryStrip: showGalleryStrip ?? this.showGalleryStrip,
      maxVideoDuration: maxVideoDuration ?? this.maxVideoDuration,
      maxZoomLevel: maxZoomLevel ?? this.maxZoomLevel,
      permissionRationaleTitle:
          permissionRationaleTitle ?? this.permissionRationaleTitle,
      permissionRationaleMessage:
          permissionRationaleMessage ?? this.permissionRationaleMessage,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CameraOptions &&
        other.initialLens == initialLens &&
        other.initialFlashMode == initialFlashMode &&
        other.initialAspectRatio == initialAspectRatio &&
        other.videoQuality == videoQuality &&
        other.initialSelfTimer == initialSelfTimer &&
        other.showGridOverlay == showGridOverlay &&
        other.enableSelfTimer == enableSelfTimer &&
        other.hapticsEnabled == hapticsEnabled &&
        other.enableAspectRatioSelector == enableAspectRatioSelector &&
        other.enableVideoQualitySelector == enableVideoQualitySelector &&
        other.enableFlashControl == enableFlashControl &&
        other.enableLensFlip == enableLensFlip &&
        other.enablePinchToZoom == enablePinchToZoom &&
        other.enableTapToFocus == enableTapToFocus &&
        other.enableVideoCapture == enableVideoCapture &&
        other.showGalleryStrip == showGalleryStrip &&
        other.maxVideoDuration == maxVideoDuration &&
        other.maxZoomLevel == maxZoomLevel &&
        other.permissionRationaleTitle == permissionRationaleTitle &&
        other.permissionRationaleMessage == permissionRationaleMessage;
  }

  @override
  int get hashCode => Object.hashAll([
        initialLens,
        initialFlashMode,
        initialAspectRatio,
        videoQuality,
        initialSelfTimer,
        showGridOverlay,
        enableSelfTimer,
        hapticsEnabled,
        enableAspectRatioSelector,
        enableVideoQualitySelector,
        enableFlashControl,
        enableLensFlip,
        enablePinchToZoom,
        enableTapToFocus,
        enableVideoCapture,
        showGalleryStrip,
        maxVideoDuration,
        maxZoomLevel,
        permissionRationaleTitle,
        permissionRationaleMessage,
      ]);

  @override
  String toString() => 'CameraOptions('
      'initialLens: $initialLens, '
      'initialFlashMode: $initialFlashMode, '
      'videoQuality: $videoQuality, '
      'enableVideoCapture: $enableVideoCapture, '
      'maxVideoDuration: $maxVideoDuration, '
      'permissionRationaleTitle: $permissionRationaleTitle'
      ')';
}
