import 'package:flutter/material.dart';
import '../../core/constants/nova_constants.dart';

/// Defines the complete visual theme for the Nova Picker UI.
///
/// Pass a [NovaPickerTheme] to [PickerOptions.theme] to fully
/// customise every colour used in the picker, camera, and editor.
///
/// All colours are required — use [NovaPickerTheme.defaults] to
/// start from the built-in deep-purple dark theme and customise
/// individual values with [copyWith].
///
/// Example:
/// ```dart
/// final theme = NovaPickerTheme.defaults().copyWith(
///   primaryColor: Colors.teal,
/// );
/// ```
@immutable
class NovaPickerTheme {
  /// The primary accent colour used for:
  /// — Selection badges and checkmarks
  /// — Active folder highlight
  /// — Capture button ring
  /// — Slider thumb and active track
  /// — Send / confirm buttons
  final Color primaryColor;

  /// The main background colour of all picker screens and sheets.
  final Color backgroundColor;

  /// The colour of elevated surfaces — cards, bottom bars,
  /// folder dropdown, sheet drag handle area.
  final Color surfaceColor;

  /// The primary text colour — folder names, asset counts,
  /// bottom bar labels, timer digits.
  final Color textColor;

  /// Secondary / subdued text colour — subtitles, durations,
  /// file sizes, placeholder hints.
  final Color subTextColor;

  /// The colour of all icons — toolbar icons, control buttons,
  /// chevrons, close buttons.
  final Color iconColor;

  /// Semi-transparent overlay colour used for:
  /// — Backdrop behind full-screen previews
  /// — The dark scrim outside the crop region
  /// — Video duration badge backgrounds
  final Color overlayColor;

  /// The colour of dividers, grid tile borders, and unfocused
  /// sheet drag handles.
  final Color dividerColor;

  /// The colour of error states and destructive actions.
  final Color errorColor;

  /// Corner radius applied to sheet surfaces, cards, and badges.
  final double borderRadius;

  /// The brightness mode — used by [MediaQuery] and system UI
  /// overlays to choose light or dark status bar icons.
  final NovaBrightness brightness;

  const NovaPickerTheme({
    required this.primaryColor,
    required this.backgroundColor,
    required this.surfaceColor,
    required this.textColor,
    required this.subTextColor,
    required this.iconColor,
    required this.overlayColor,
    required this.dividerColor,
    required this.errorColor,
    required this.borderRadius,
    required this.brightness,
  });

  // ─────────────────────────────────────────────────────────
  // Built-in themes
  // ─────────────────────────────────────────────────────────

  /// The default Nova Picker theme:
  /// deep-purple accent on a dark background.
  factory NovaPickerTheme.defaults() {
    return const NovaPickerTheme(
      primaryColor: Color(0xFF6C63FF),
      backgroundColor: Color(0xFF0F0F0F),
      surfaceColor: Color(0xFF1C1C1E),
      textColor: Color(0xFFFFFFFF),
      subTextColor: Color(0xFF8E8E93),
      iconColor: Color(0xFFFFFFFF),
      overlayColor: Color(0xCC000000),
      dividerColor: Color(0xFF2C2C2E),
      errorColor: Color(0xFFFF453A),
      borderRadius: 16.0,
      brightness: NovaBrightness.dark,
    );
  }

  /// A light variant of the Nova Picker theme.
  factory NovaPickerTheme.light() {
    return const NovaPickerTheme(
      primaryColor: Color(0xFF6C63FF),
      backgroundColor: Color(0xFFF2F2F7),
      surfaceColor: Color(0xFFFFFFFF),
      textColor: Color(0xFF000000),
      subTextColor: Color(0xFF6C6C70),
      iconColor: Color(0xFF000000),
      overlayColor: Color(0x99000000),
      dividerColor: Color(0xFFE5E5EA),
      errorColor: Color(0xFFFF3B30),
      borderRadius: 16.0,
      brightness: NovaBrightness.light,
    );
  }

  // ─────────────────────────────────────────────────────────
  // Derived colours (computed, never stored)
  // ─────────────────────────────────────────────────────────

  /// A lighter tint of [primaryColor] for selected tile overlays.
  Color get primaryColorLight =>
      Color.lerp(primaryColor, Colors.white, 0.3) ?? primaryColor;

  /// A semi-transparent version of [primaryColor] for badge backgrounds.
  Color get primaryColorSubtle => primaryColor.withValues(alpha: 0.15);

  /// Text colour on top of [primaryColor] backgrounds.
  Color get onPrimaryColor =>
      brightness == NovaBrightness.dark ? Colors.white : Colors.white;

  /// Whether this is a dark theme.
  bool get isDark => brightness == NovaBrightness.dark;

  /// The [ThemeData] brightness equivalent.
  Brightness get flutterBrightness =>
      brightness == NovaBrightness.dark ? Brightness.dark : Brightness.light;

  // ─────────────────────────────────────────────────────────
  // copyWith
  // ─────────────────────────────────────────────────────────

  NovaPickerTheme copyWith({
    Color? primaryColor,
    Color? backgroundColor,
    Color? surfaceColor,
    Color? textColor,
    Color? subTextColor,
    Color? iconColor,
    Color? overlayColor,
    Color? dividerColor,
    Color? errorColor,
    double? borderRadius,
    NovaBrightness? brightness,
  }) {
    return NovaPickerTheme(
      primaryColor: primaryColor ?? this.primaryColor,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      surfaceColor: surfaceColor ?? this.surfaceColor,
      textColor: textColor ?? this.textColor,
      subTextColor: subTextColor ?? this.subTextColor,
      iconColor: iconColor ?? this.iconColor,
      overlayColor: overlayColor ?? this.overlayColor,
      dividerColor: dividerColor ?? this.dividerColor,
      errorColor: errorColor ?? this.errorColor,
      borderRadius: borderRadius ?? this.borderRadius,
      brightness: brightness ?? this.brightness,
    );
  }

  // ─────────────────────────────────────────────────────────
  // Equality
  // ─────────────────────────────────────────────────────────

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NovaPickerTheme &&
        other.primaryColor == primaryColor &&
        other.backgroundColor == backgroundColor &&
        other.surfaceColor == surfaceColor &&
        other.textColor == textColor &&
        other.subTextColor == subTextColor &&
        other.iconColor == iconColor &&
        other.overlayColor == overlayColor &&
        other.dividerColor == dividerColor &&
        other.errorColor == errorColor &&
        other.borderRadius == borderRadius &&
        other.brightness == brightness;
  }

  @override
  int get hashCode => Object.hashAll([
        primaryColor,
        backgroundColor,
        surfaceColor,
        textColor,
        subTextColor,
        iconColor,
        overlayColor,
        dividerColor,
        errorColor,
        borderRadius,
        brightness,
      ]);

  @override
  String toString() => 'NovaPickerTheme('
      'primary: $primaryColor, '
      'background: $backgroundColor, '
      'brightness: $brightness'
      ')';
}

// ─────────────────────────────────────────────────────────────
// InheritedWidget — theme provider
// ─────────────────────────────────────────────────────────────

/// Provides a [NovaPickerTheme] to all descendant widgets.
///
/// Access via [NovaPickerThemeProvider.of(context)] or the
/// [BuildContext] extension [context.novaTheme].
class NovaPickerThemeProvider extends InheritedWidget {
  final NovaPickerTheme theme;

  const NovaPickerThemeProvider({
    super.key,
    required this.theme,
    required super.child,
  });

  /// Returns the [NovaPickerTheme] from the nearest
  /// [NovaPickerThemeProvider] ancestor.
  ///
  /// Throws a [FlutterError] if no provider is found.
  static NovaPickerTheme of(BuildContext context) {
    final NovaPickerThemeProvider? provider =
        context.dependOnInheritedWidgetOfExactType<NovaPickerThemeProvider>();
    if (provider == null) {
      throw FlutterError(
        'NovaPickerThemeProvider.of() was called but no '
        'NovaPickerThemeProvider was found in the widget tree.\n'
        'Ensure that NovaPicker wraps your widget tree with a '
        'NovaPickerThemeProvider before calling of().',
      );
    }
    return provider.theme;
  }

  /// Returns the [NovaPickerTheme] from the nearest ancestor,
  /// or `null` if no provider is found.
  static NovaPickerTheme? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<NovaPickerThemeProvider>()
        ?.theme;
  }

  @override
  bool updateShouldNotify(NovaPickerThemeProvider oldWidget) =>
      theme != oldWidget.theme;
}

// ─────────────────────────────────────────────────────────────
// NovaPickerScope — full theme + Material wrapper
// ─────────────────────────────────────────────────────────────

/// Wraps [child] with both a [NovaPickerThemeProvider] and a
/// [Theme] widget so that all Material widgets inside the picker
/// automatically inherit Nova colours.
///
/// This is the root widget placed at the top of every Nova
/// picker screen, sheet, and camera view.
class NovaPickerScope extends StatelessWidget {
  final NovaPickerTheme theme;
  final Widget child;

  const NovaPickerScope({
    super.key,
    required this.theme,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return NovaPickerThemeProvider(
      theme: theme,
      child: Theme(
        data: _buildThemeData(theme),
        child: child,
      ),
    );
  }

  ThemeData _buildThemeData(NovaPickerTheme t) {
    final ColorScheme colorScheme = ColorScheme(
      brightness: t.flutterBrightness,
      primary: t.primaryColor,
      onPrimary: t.onPrimaryColor,
      secondary: t.primaryColor,
      onSecondary: t.onPrimaryColor,
      error: t.errorColor,
      onError: Colors.white,
      surface: t.surfaceColor,
      onSurface: t.textColor,
    );

    return ThemeData(
      colorScheme: colorScheme,
      brightness: t.flutterBrightness,
      scaffoldBackgroundColor: t.backgroundColor,
      canvasColor: t.surfaceColor,
      cardColor: t.surfaceColor,
      dividerColor: t.dividerColor,
      iconTheme: IconThemeData(color: t.iconColor),
      useMaterial3: true,
      appBarTheme: AppBarTheme(
        backgroundColor: t.backgroundColor,
        foregroundColor: t.textColor,
        iconTheme: IconThemeData(color: t.iconColor),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.surfaceColor,
        modalBackgroundColor: t.surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(t.borderRadius),
          ),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: t.primaryColor,
        inactiveTrackColor: t.dividerColor,
        thumbColor: t.primaryColor,
        overlayColor: t.primaryColorSubtle,
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.all(t.primaryColor),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.all(t.primaryColor),
          foregroundColor: WidgetStateProperty.all(t.onPrimaryColor),
          elevation: WidgetStateProperty.all(0),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: t.dividerColor,
        thickness: 0.5,
        space: 0,
      ),
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: t.textColor),
        bodyMedium: TextStyle(color: t.textColor),
        bodySmall: TextStyle(color: t.subTextColor),
        titleLarge: TextStyle(
          color: t.textColor,
          fontWeight: FontWeight.w600,
        ),
        titleMedium: TextStyle(
          color: t.textColor,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
