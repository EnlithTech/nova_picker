import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/nova_constants.dart';
import '../../presentation/theme/nova_picker_theme.dart';

/// Ergonomic [BuildContext] extensions for the Nova Picker package.
///
/// Available on any [BuildContext] inside a [NovaPickerScope]:
/// ```dart
/// final theme = context.novaTheme;
/// final width = context.screenWidth;
/// context.hapticLight();
/// ```
extension NovaContextExtensions on BuildContext {
  // ─────────────────────────────────────────────────────────
  // Theme
  // ─────────────────────────────────────────────────────────

  /// The [NovaPickerTheme] from the nearest [NovaPickerThemeProvider].
  ///
  /// Throws if no [NovaPickerThemeProvider] exists in the tree.
  NovaPickerTheme get novaTheme => NovaPickerThemeProvider.of(this);

  /// The [NovaPickerTheme] or `null` if no provider is found.
  NovaPickerTheme? get novaThemeOrNull => NovaPickerThemeProvider.maybeOf(this);

  /// Whether the current Nova theme is dark.
  bool get isNovaDark => novaThemeOrNull?.brightness == NovaBrightness.dark;

  // ─────────────────────────────────────────────────────────
  // Screen dimensions
  // ─────────────────────────────────────────────────────────

  /// The full screen width in logical pixels.
  double get screenWidth => MediaQuery.sizeOf(this).width;

  /// The full screen height in logical pixels.
  double get screenHeight => MediaQuery.sizeOf(this).height;

  /// The device pixel ratio.
  double get devicePixelRatio => MediaQuery.devicePixelRatioOf(this);

  /// The safe area padding (notch, home indicator, etc.).
  EdgeInsets get safeAreaPadding => MediaQuery.paddingOf(this);

  /// The bottom safe area inset (home indicator height).
  double get bottomSafeArea => MediaQuery.paddingOf(this).bottom;

  /// The top safe area inset (status bar / notch height).
  double get topSafeArea => MediaQuery.paddingOf(this).top;

  /// The keyboard height when the software keyboard is visible,
  /// or `0` when it is hidden.
  double get keyboardHeight => MediaQuery.viewInsetsOf(this).bottom;

  /// Whether the software keyboard is currently visible.
  bool get isKeyboardVisible => keyboardHeight > 0;

  // ─────────────────────────────────────────────────────────
  // Orientation
  // ─────────────────────────────────────────────────────────

  /// Whether the device is in portrait orientation.
  bool get isPortrait => MediaQuery.orientationOf(this) == Orientation.portrait;

  /// Whether the device is in landscape orientation.
  bool get isLandscape =>
      MediaQuery.orientationOf(this) == Orientation.landscape;

  // ─────────────────────────────────────────────────────────
  // Haptic feedback
  // ─────────────────────────────────────────────────────────

  /// Triggers a light impact haptic feedback.
  ///
  /// Used for selection badge appearance/disappearance.
  void hapticLight() {
    HapticFeedback.lightImpact();
  }

  /// Triggers a medium impact haptic feedback.
  ///
  /// Used for folder switches, sheet snap points.
  void hapticMedium() {
    HapticFeedback.mediumImpact();
  }

  /// Triggers a heavy impact haptic feedback.
  ///
  /// Used for long-press preview entry.
  void hapticHeavy() {
    HapticFeedback.heavyImpact();
  }

  /// Triggers a selection-click haptic feedback.
  ///
  /// Used for grid column changes, toggle switches.
  void hapticSelection() {
    HapticFeedback.selectionClick();
  }

  /// Triggers the appropriate haptic for a [NovaPickerTheme]-aware
  /// selection event, respecting [PickerOptions.hapticsEnabled].
  ///
  /// Since we cannot access [PickerOptions] here without breaking
  /// the no-business-logic-in-widgets rule, the caller is responsible
  /// for checking [PickerOptions.hapticsEnabled] before calling this.
  void hapticForSelection() {
    HapticFeedback.lightImpact();
  }

  // ─────────────────────────────────────────────────────────
  // Navigation helpers
  // ─────────────────────────────────────────────────────────

  /// Pops the current route off the navigator.
  void pop<T>([T? result]) => Navigator.of(this).pop(result);

  /// Pushes [route] onto the navigator and returns the result.
  Future<T?> push<T>(Route<T> route) => Navigator.of(this).push(route);

  /// Pushes a [MaterialPageRoute] with [builder] and returns result.
  Future<T?> pushPage<T>(WidgetBuilder builder) {
    return Navigator.of(this).push<T>(
      MaterialPageRoute<T>(builder: builder),
    );
  }

  // ─────────────────────────────────────────────────────────
  // Pixel-to-logical conversion helpers
  // ─────────────────────────────────────────────────────────

  /// Converts [logicalPixels] to physical pixels using the
  /// current device pixel ratio.
  double toPhysicalPixels(double logicalPixels) =>
      logicalPixels * devicePixelRatio;

  /// Converts [physicalPixels] to logical pixels.
  double toLogicalPixels(double physicalPixels) =>
      physicalPixels / devicePixelRatio;

  /// Returns the thumbnail tile size in physical pixels for
  /// the given [columnCount]. Used to request exact-size
  /// thumbnails from the platform channel.
  int thumbnailPhysicalSize(int columnCount) {
    final double tileLogical = screenWidth / columnCount;
    return toPhysicalPixels(tileLogical).ceil();
  }
}

/// Convenience extension for [NovaGridColumns] → column count int.
extension NovaGridColumnsX on NovaGridColumns {
  /// The integer column count for this enum value.
  int get count => switch (this) {
        NovaGridColumns.two => 2,
        NovaGridColumns.three => 3,
        NovaGridColumns.four => 4,
      };

  /// Returns the [NovaGridColumns] for a given pinch scale delta.
  ///
  /// [currentColumns] — the current column count.
  /// [scaleDelta] — positive means zooming in (fewer columns),
  ///                negative means zooming out (more columns).
  static NovaGridColumns fromPinch({
    required NovaGridColumns currentColumns,
    required double scaleDelta,
  }) {
    if (scaleDelta > 0.15) {
      // Zooming in → fewer columns
      return switch (currentColumns) {
        NovaGridColumns.four => NovaGridColumns.three,
        NovaGridColumns.three => NovaGridColumns.two,
        NovaGridColumns.two => NovaGridColumns.two,
      };
    } else if (scaleDelta < -0.15) {
      // Zooming out → more columns
      return switch (currentColumns) {
        NovaGridColumns.two => NovaGridColumns.three,
        NovaGridColumns.three => NovaGridColumns.four,
        NovaGridColumns.four => NovaGridColumns.four,
      };
    }
    return currentColumns;
  }
}

/// Convenience extension for [NovaPlaybackSpeed] → double multiplier.
extension NovaPlaybackSpeedX on NovaPlaybackSpeed {
  /// The playback speed as a double multiplier.
  double get multiplier => switch (this) {
        NovaPlaybackSpeed.half => 0.5,
        NovaPlaybackSpeed.normal => 1.0,
        NovaPlaybackSpeed.onePointFive => 1.5,
        NovaPlaybackSpeed.double => 2.0,
      };

  /// The display label for this speed (e.g. `"0.5×"`).
  String get label => switch (this) {
        NovaPlaybackSpeed.half => '0.5×',
        NovaPlaybackSpeed.normal => '1×',
        NovaPlaybackSpeed.onePointFive => '1.5×',
        NovaPlaybackSpeed.double => '2×',
      };
}

/// Convenience extension for [NovaAspectRatio] → double ratio.
extension NovaAspectRatioX on NovaAspectRatio {
  /// The aspect ratio as width/height, or `null` for free/full.
  double? get ratio => switch (this) {
        NovaAspectRatio.free => null,
        NovaAspectRatio.full => null,
        NovaAspectRatio.square => 1.0,
        NovaAspectRatio.ratio4x3 => 4.0 / 3.0,
        NovaAspectRatio.ratio16x9 => 16.0 / 9.0,
        NovaAspectRatio.ratio9x16 => 9.0 / 16.0,
        NovaAspectRatio.ratio3x4 => 3.0 / 4.0,
      };

  /// The display label for this ratio (e.g. `"4:3"`).
  String get label => switch (this) {
        NovaAspectRatio.free => 'Free',
        NovaAspectRatio.full => 'Full',
        NovaAspectRatio.square => '1:1',
        NovaAspectRatio.ratio4x3 => '4:3',
        NovaAspectRatio.ratio16x9 => '16:9',
        NovaAspectRatio.ratio9x16 => '9:16',
        NovaAspectRatio.ratio3x4 => '3:4',
      };
}
