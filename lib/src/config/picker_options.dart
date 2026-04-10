import 'package:flutter/foundation.dart';
import '../core/constants/nova_constants.dart';
import '../presentation/theme/nova_picker_theme.dart';
import 'camera_options.dart';
import 'edit_options.dart';

/// Configuration for the Nova gallery picker.
///
/// Pass this to [NovaPicker.openSheet], [NovaPicker.widget],
/// or [NovaPicker.attachTo].
///
/// Example:
/// ```dart
/// final options = PickerOptions(
///   mediaType: NovaMediaType.mixed,
///   selectionMode: NovaSelectionMode.multiple,
///   maxCount: 10,
/// );
/// ```
@immutable
class PickerOptions {
  /// The type of media the user may select.
  /// Defaults to [NovaMediaType.mixed].
  final NovaMediaType mediaType;

  /// Whether the user may select one or many assets.
  /// Defaults to [NovaSelectionMode.multiple].
  final NovaSelectionMode selectionMode;

  /// Maximum number of assets the user may select.
  /// Only relevant when [selectionMode] is [NovaSelectionMode.multiple].
  /// `null` means unlimited.
  final int? maxCount;

  /// Initial number of grid columns.
  /// The user can pinch to resize between 2, 3, and 4 columns.
  /// Defaults to [NovaGridColumns.three].
  final NovaGridColumns initialGridColumns;

  /// Whether the HD filter toggle is visible.
  /// When enabled the user can restrict results to HD assets only.
  /// Defaults to `true`.
  final bool showHdFilter;

  /// Whether the camera button is shown inside the gallery sheet,
  /// allowing the user to jump directly to the camera.
  /// Defaults to `true`.
  final bool showCameraButton;

  /// Whether the Smart Recents folder (Today / This Week / This Month)
  /// is shown as the default folder on open.
  /// Defaults to `true`.
  final bool showSmartRecents;

  /// Whether the folder selector (dropdown + all-folders grid) is shown.
  /// Defaults to `true`.
  final bool showFolderSelector;

  /// Whether haptic feedback is enabled throughout the picker.
  /// Defaults to `true`.
  final bool hapticsEnabled;

  /// Number of media assets loaded per page during infinite scroll.
  /// Defaults to `60`.
  final int pageSize;

  /// Whether the image editor is offered after selection.
  /// Only applies when exactly one image is selected.
  /// Defaults to `false`.
  final bool enableImageEditing;

  /// Whether the image cropper is offered after selection.
  /// Only applies when exactly one image is selected.
  /// Defaults to `false`.
  final bool enableImageCropping;

  /// Whether the video trimmer is offered after selection.
  /// Only applies when exactly one video is selected.
  /// Defaults to `false`.
  final bool enableVideoTrimming;

  /// Whether the video editor is offered after selection.
  /// Only applies when exactly one video is selected.
  /// Defaults to `false`.
  final bool enableVideoEditing;

  /// Controls trimmer visibility and behaviour.
  ///
  /// - `trimmerEnabled: false` + `maxVideoDuration` set
  ///     → videos longer than [maxVideoDuration] are hidden.
  /// - `trimmerEnabled: true` + `maxVideoDuration` set
  ///     → all videos visible; trimmer pre-clamped to [maxVideoDuration].
  /// - `trimmerEnabled: true` + no `maxVideoDuration`
  ///     → free trim, no length restriction.
  final bool trimmerEnabled;

  /// Maximum duration for video selection or trimming.
  /// See [trimmerEnabled] for how this interacts with the trimmer.
  final Duration? maxVideoDuration;

  /// Camera configuration shown when the user taps the camera button
  /// inside the gallery. If `null`, camera access is disabled.
  final CameraOptions? cameraOptions;

  /// Image and video editing configuration.
  /// If `null`, default [EditOptions] values are used.
  final EditOptions? editOptions;

  /// Visual theme for the picker UI.
  /// If `null`, [NovaPickerTheme.defaults] (deep purple dark) is used.
  final NovaPickerTheme? theme;

  const PickerOptions({
    this.mediaType = NovaMediaType.mixed,
    this.selectionMode = NovaSelectionMode.multiple,
    this.maxCount,
    this.initialGridColumns = NovaGridColumns.three,
    this.showHdFilter = true,
    this.showCameraButton = true,
    this.showSmartRecents = true,
    this.showFolderSelector = true,
    this.hapticsEnabled = true,
    this.pageSize = 60,
    this.enableImageEditing = false,
    this.enableImageCropping = false,
    this.enableVideoTrimming = false,
    this.enableVideoEditing = false,
    this.trimmerEnabled = false,
    this.maxVideoDuration,
    this.cameraOptions,
    this.editOptions,
    this.theme,
  });

  /// Returns a copy of this [PickerOptions] with the given fields replaced.
  PickerOptions copyWith({
    NovaMediaType? mediaType,
    NovaSelectionMode? selectionMode,
    int? maxCount,
    NovaGridColumns? initialGridColumns,
    bool? showHdFilter,
    bool? showCameraButton,
    bool? showSmartRecents,
    bool? showFolderSelector,
    bool? hapticsEnabled,
    int? pageSize,
    bool? enableImageEditing,
    bool? enableImageCropping,
    bool? enableVideoTrimming,
    bool? enableVideoEditing,
    bool? trimmerEnabled,
    Duration? maxVideoDuration,
    CameraOptions? cameraOptions,
    EditOptions? editOptions,
    NovaPickerTheme? theme,
  }) {
    return PickerOptions(
      mediaType: mediaType ?? this.mediaType,
      selectionMode: selectionMode ?? this.selectionMode,
      maxCount: maxCount ?? this.maxCount,
      initialGridColumns: initialGridColumns ?? this.initialGridColumns,
      showHdFilter: showHdFilter ?? this.showHdFilter,
      showCameraButton: showCameraButton ?? this.showCameraButton,
      showSmartRecents: showSmartRecents ?? this.showSmartRecents,
      showFolderSelector: showFolderSelector ?? this.showFolderSelector,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      pageSize: pageSize ?? this.pageSize,
      enableImageEditing: enableImageEditing ?? this.enableImageEditing,
      enableImageCropping: enableImageCropping ?? this.enableImageCropping,
      enableVideoTrimming: enableVideoTrimming ?? this.enableVideoTrimming,
      enableVideoEditing: enableVideoEditing ?? this.enableVideoEditing,
      trimmerEnabled: trimmerEnabled ?? this.trimmerEnabled,
      maxVideoDuration: maxVideoDuration ?? this.maxVideoDuration,
      cameraOptions: cameraOptions ?? this.cameraOptions,
      editOptions: editOptions ?? this.editOptions,
      theme: theme ?? this.theme,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PickerOptions &&
        other.mediaType == mediaType &&
        other.selectionMode == selectionMode &&
        other.maxCount == maxCount &&
        other.initialGridColumns == initialGridColumns &&
        other.showHdFilter == showHdFilter &&
        other.showCameraButton == showCameraButton &&
        other.showSmartRecents == showSmartRecents &&
        other.showFolderSelector == showFolderSelector &&
        other.hapticsEnabled == hapticsEnabled &&
        other.pageSize == pageSize &&
        other.enableImageEditing == enableImageEditing &&
        other.enableImageCropping == enableImageCropping &&
        other.enableVideoTrimming == enableVideoTrimming &&
        other.enableVideoEditing == enableVideoEditing &&
        other.trimmerEnabled == trimmerEnabled &&
        other.maxVideoDuration == maxVideoDuration &&
        other.cameraOptions == cameraOptions &&
        other.editOptions == editOptions &&
        other.theme == theme;
  }

  @override
  int get hashCode => Object.hashAll([
        mediaType,
        selectionMode,
        maxCount,
        initialGridColumns,
        showHdFilter,
        showCameraButton,
        showSmartRecents,
        showFolderSelector,
        hapticsEnabled,
        pageSize,
        enableImageEditing,
        enableImageCropping,
        enableVideoTrimming,
        enableVideoEditing,
        trimmerEnabled,
        maxVideoDuration,
        cameraOptions,
        editOptions,
        theme,
      ]);

  @override
  String toString() => 'PickerOptions('
      'mediaType: $mediaType, '
      'selectionMode: $selectionMode, '
      'maxCount: $maxCount, '
      'pageSize: $pageSize, '
      'trimmerEnabled: $trimmerEnabled, '
      'maxVideoDuration: $maxVideoDuration'
      ')';
}
