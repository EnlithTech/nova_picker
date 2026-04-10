import 'package:flutter/material.dart';
import 'nova_picker_theme.dart';
import '../../config/picker_options.dart';

/// Resolves and converts [NovaPickerTheme] for use inside
/// the Nova Picker widget tree.
abstract final class DefaultTheme {
  DefaultTheme._();

  // ─────────────────────────────────────────────────────────
  // Resolution
  // ─────────────────────────────────────────────────────────

  /// Returns the [NovaPickerTheme] from [options] if set,
  /// otherwise returns [NovaPickerTheme.defaults].
  static NovaPickerTheme resolve(PickerOptions options) {
    return options.theme ?? NovaPickerTheme.defaults();
  }

  /// Returns the [NovaPickerTheme] from [optionalTheme] if non-null,
  /// otherwise returns [NovaPickerTheme.defaults].
  static NovaPickerTheme resolveOrDefault(NovaPickerTheme? optionalTheme) {
    return optionalTheme ?? NovaPickerTheme.defaults();
  }

  // ─────────────────────────────────────────────────────────
  // ThemeData conversion
  // ─────────────────────────────────────────────────────────

  /// Converts a [NovaPickerTheme] into a Flutter [ThemeData].
  ///
  /// This allows standard Material widgets (sliders, text fields,
  /// icon buttons, bottom sheets) inside the picker to automatically
  /// inherit Nova theme colours without any hardcoding.
  static ThemeData toThemeData(NovaPickerTheme theme) {
    final ColorScheme colorScheme = ColorScheme(
      brightness: theme.flutterBrightness,
      primary: theme.primaryColor,
      onPrimary: theme.onPrimaryColor,
      secondary: theme.primaryColor,
      onSecondary: theme.onPrimaryColor,
      error: theme.errorColor,
      onError: Colors.white,
      surface: theme.surfaceColor,
      onSurface: theme.textColor,
    );

    return ThemeData(
      colorScheme: colorScheme,
      brightness: theme.flutterBrightness,
      scaffoldBackgroundColor: theme.backgroundColor,
      canvasColor: theme.surfaceColor,
      cardColor: theme.surfaceColor,
      dividerColor: theme.dividerColor,
      iconTheme: IconThemeData(color: theme.iconColor),
      primaryIconTheme: IconThemeData(color: theme.iconColor),

      // ── AppBar ──────────────────────────────────────────
      appBarTheme: AppBarTheme(
        backgroundColor: theme.backgroundColor,
        foregroundColor: theme.textColor,
        iconTheme: IconThemeData(color: theme.iconColor),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),

      // ── Bottom sheet ────────────────────────────────────
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: theme.surfaceColor,
        modalBackgroundColor: theme.surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(theme.borderRadius),
          ),
        ),
      ),

      // ── Slider ──────────────────────────────────────────
      sliderTheme: SliderThemeData(
        activeTrackColor: theme.primaryColor,
        inactiveTrackColor: theme.dividerColor,
        thumbColor: theme.primaryColor,
        overlayColor: theme.primaryColorSubtle,
        valueIndicatorColor: theme.primaryColor,
        valueIndicatorTextStyle: TextStyle(color: theme.onPrimaryColor),
      ),

      // ── Icon button ─────────────────────────────────────
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.all(theme.iconColor),
          overlayColor: WidgetStateProperty.all(
            theme.primaryColor.withValues(alpha: 0.08),
          ),
        ),
      ),

      // ── Text button ─────────────────────────────────────
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.all(theme.primaryColor),
          overlayColor: WidgetStateProperty.all(
            theme.primaryColor.withValues(alpha: 0.08),
          ),
        ),
      ),

      // ── Elevated button ─────────────────────────────────
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.all(theme.primaryColor),
          foregroundColor: WidgetStateProperty.all(theme.onPrimaryColor),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(theme.borderRadius / 2),
            ),
          ),
          elevation: WidgetStateProperty.all(0),
        ),
      ),

      // ── Text ────────────────────────────────────────────
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: theme.textColor),
        bodyMedium: TextStyle(color: theme.textColor),
        bodySmall: TextStyle(color: theme.subTextColor),
        labelLarge: TextStyle(color: theme.textColor),
        labelMedium: TextStyle(color: theme.subTextColor),
        labelSmall: TextStyle(color: theme.subTextColor),
        titleLarge: TextStyle(
          color: theme.textColor,
          fontWeight: FontWeight.w600,
        ),
        titleMedium: TextStyle(
          color: theme.textColor,
          fontWeight: FontWeight.w500,
        ),
        titleSmall: TextStyle(
          color: theme.textColor,
          fontWeight: FontWeight.w500,
        ),
      ),

      // ── Divider ─────────────────────────────────────────
      dividerTheme: DividerThemeData(
        color: theme.dividerColor,
        thickness: 0.5,
        space: 0,
      ),

      // ── Popup menu ──────────────────────────────────────
      popupMenuTheme: PopupMenuThemeData(
        color: theme.surfaceColor,
        textStyle: TextStyle(color: theme.textColor),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(theme.borderRadius / 2),
        ),
      ),

      // ── Page transitions ────────────────────────────────
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),

      useMaterial3: true,
    );
  }
}
