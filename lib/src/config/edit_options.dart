import 'package:flutter/foundation.dart';
import '../core/constants/nova_constants.dart';

/// Configuration for the Nova image and video editors.
///
/// Pass this inside [PickerOptions.editOptions] to control which
/// editing tools are available after the user selects media.
///
/// Example:
/// ```dart
/// const EditOptions(
///   defaultCropRatio: NovaAspectRatio.square,
///   enableFilters: true,
///   enableAdjustments: true,
///   enableDrawing: false,
///   enableTextOverlay: false,
///   maxUndoSteps: 20,
/// )
/// ```
@immutable
class EditOptions {
  // ─── Image cropper ───────────────────────────────────────────

  /// The crop ratio pre-selected when the cropper opens.
  /// Defaults to [NovaAspectRatio.free].
  final NovaAspectRatio defaultCropRatio;

  /// Whether the rotate 90° button is shown in the cropper.
  /// Defaults to `true`.
  final bool enableRotate;

  /// Whether the horizontal/vertical flip buttons are shown.
  /// Defaults to `true`.
  final bool enableFlip;

  /// Whether the rule-of-thirds grid is shown inside the crop box.
  /// Defaults to `true`.
  final bool showCropGrid;

  // ─── Image editor ────────────────────────────────────────────

  /// Whether the 15-preset filter strip is shown.
  /// Defaults to `true`.
  final bool enableFilters;

  /// Whether the brightness/contrast/saturation/sharpness
  /// adjustment sliders are shown.
  /// Defaults to `true`.
  final bool enableAdjustments;

  /// Whether the sketch/draw tool is shown.
  /// Defaults to `true`.
  final bool enableDrawing;

  /// Whether the text overlay tool is shown.
  /// Defaults to `true`.
  final bool enableTextOverlay;

  /// Maximum number of undo/redo steps stored in memory.
  /// Defaults to `20`.
  final int maxUndoSteps;

  // ─── Video trimmer ───────────────────────────────────────────

  /// Whether frame thumbnails are shown on the trim scrubber.
  /// Disabling this improves performance on low-end devices.
  /// Defaults to `true`.
  final bool showTrimmerFrames;

  /// Whether the real-time preview plays while the user drags
  /// the trim handles.
  /// Defaults to `true`.
  final bool enableTrimPreview;

  // ─── Video editor ────────────────────────────────────────────

  /// Whether the mute toggle and volume slider are shown.
  /// Defaults to `true`.
  final bool enableVolumeControl;

  /// Whether the playback speed selector is shown.
  /// Defaults to `true`.
  final bool enableSpeedControl;

  /// Whether text overlays can be added to videos.
  /// Defaults to `true`.
  final bool enableVideoTextOverlay;

  /// Whether the draw/sketch tool is available for videos.
  /// Defaults to `true`.
  final bool enableVideoDrawing;

  /// The initial playback speed shown in the video editor.
  /// Defaults to [NovaPlaybackSpeed.normal].
  final NovaPlaybackSpeed initialPlaybackSpeed;

  const EditOptions({
    this.defaultCropRatio = NovaAspectRatio.free,
    this.enableRotate = true,
    this.enableFlip = true,
    this.showCropGrid = true,
    this.enableFilters = true,
    this.enableAdjustments = true,
    this.enableDrawing = true,
    this.enableTextOverlay = true,
    this.maxUndoSteps = 20,
    this.showTrimmerFrames = true,
    this.enableTrimPreview = true,
    this.enableVolumeControl = true,
    this.enableSpeedControl = true,
    this.enableVideoTextOverlay = true,
    this.enableVideoDrawing = true,
    this.initialPlaybackSpeed = NovaPlaybackSpeed.normal,
  });

  /// Returns a copy of this [EditOptions] with the given fields replaced.
  EditOptions copyWith({
    NovaAspectRatio? defaultCropRatio,
    bool? enableRotate,
    bool? enableFlip,
    bool? showCropGrid,
    bool? enableFilters,
    bool? enableAdjustments,
    bool? enableDrawing,
    bool? enableTextOverlay,
    int? maxUndoSteps,
    bool? showTrimmerFrames,
    bool? enableTrimPreview,
    bool? enableVolumeControl,
    bool? enableSpeedControl,
    bool? enableVideoTextOverlay,
    bool? enableVideoDrawing,
    NovaPlaybackSpeed? initialPlaybackSpeed,
  }) {
    return EditOptions(
      defaultCropRatio: defaultCropRatio ?? this.defaultCropRatio,
      enableRotate: enableRotate ?? this.enableRotate,
      enableFlip: enableFlip ?? this.enableFlip,
      showCropGrid: showCropGrid ?? this.showCropGrid,
      enableFilters: enableFilters ?? this.enableFilters,
      enableAdjustments: enableAdjustments ?? this.enableAdjustments,
      enableDrawing: enableDrawing ?? this.enableDrawing,
      enableTextOverlay: enableTextOverlay ?? this.enableTextOverlay,
      maxUndoSteps: maxUndoSteps ?? this.maxUndoSteps,
      showTrimmerFrames: showTrimmerFrames ?? this.showTrimmerFrames,
      enableTrimPreview: enableTrimPreview ?? this.enableTrimPreview,
      enableVolumeControl: enableVolumeControl ?? this.enableVolumeControl,
      enableSpeedControl: enableSpeedControl ?? this.enableSpeedControl,
      enableVideoTextOverlay:
          enableVideoTextOverlay ?? this.enableVideoTextOverlay,
      enableVideoDrawing: enableVideoDrawing ?? this.enableVideoDrawing,
      initialPlaybackSpeed: initialPlaybackSpeed ?? this.initialPlaybackSpeed,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EditOptions &&
        other.defaultCropRatio == defaultCropRatio &&
        other.enableRotate == enableRotate &&
        other.enableFlip == enableFlip &&
        other.showCropGrid == showCropGrid &&
        other.enableFilters == enableFilters &&
        other.enableAdjustments == enableAdjustments &&
        other.enableDrawing == enableDrawing &&
        other.enableTextOverlay == enableTextOverlay &&
        other.maxUndoSteps == maxUndoSteps &&
        other.showTrimmerFrames == showTrimmerFrames &&
        other.enableTrimPreview == enableTrimPreview &&
        other.enableVolumeControl == enableVolumeControl &&
        other.enableSpeedControl == enableSpeedControl &&
        other.enableVideoTextOverlay == enableVideoTextOverlay &&
        other.enableVideoDrawing == enableVideoDrawing &&
        other.initialPlaybackSpeed == initialPlaybackSpeed;
  }

  @override
  int get hashCode => Object.hashAll([
        defaultCropRatio,
        enableRotate,
        enableFlip,
        showCropGrid,
        enableFilters,
        enableAdjustments,
        enableDrawing,
        enableTextOverlay,
        maxUndoSteps,
        showTrimmerFrames,
        enableTrimPreview,
        enableVolumeControl,
        enableSpeedControl,
        enableVideoTextOverlay,
        enableVideoDrawing,
        initialPlaybackSpeed,
      ]);

  @override
  String toString() => 'EditOptions('
      'defaultCropRatio: $defaultCropRatio, '
      'enableFilters: $enableFilters, '
      'enableAdjustments: $enableAdjustments, '
      'enableDrawing: $enableDrawing, '
      'enableTextOverlay: $enableTextOverlay, '
      'maxUndoSteps: $maxUndoSteps'
      ')';
}
