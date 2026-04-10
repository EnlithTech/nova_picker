import 'package:flutter/material.dart';
import '../../core/extensions/context_extensions.dart';
import '../theme/nova_picker_theme.dart';

/// A labelled adjustment slider for the image editor.
///
/// Used for brightness, contrast, saturation, and sharpness.
class AdjustmentSlider extends StatelessWidget {
  /// The slider label (e.g. "Brightness").
  final String label;

  /// The icon to show beside the label.
  final IconData icon;

  /// The current value (clamped to [min]–[max]).
  final double value;

  /// The minimum value. Defaults to `-1.0`.
  final double min;

  /// The maximum value. Defaults to `1.0`.
  final double max;

  /// Called when the user drags the slider.
  final void Function(double value) onChanged;

  /// Called when the user lifts their finger (commit to undo stack).
  final void Function(double value)? onChangeEnd;

  /// Number of decimal places to show in the value label.
  final int decimalPlaces;

  const AdjustmentSlider({
    super.key,
    required this.label,
    required this.icon,
    required this.value,
    required this.onChanged,
    this.min = -1.0,
    this.max = 1.0,
    this.onChangeEnd,
    this.decimalPlaces = 1,
  });

  @override
  Widget build(BuildContext context) {
    final NovaPickerTheme theme = context.novaTheme;
    final String valueLabel = value >= 0
        ? '+${value.toStringAsFixed(decimalPlaces)}'
        : value.toStringAsFixed(decimalPlaces);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          // ── Icon ────────────────────────────────────────
          Icon(icon, color: theme.subTextColor, size: 18),
          const SizedBox(width: 8),

          // ── Label ───────────────────────────────────────
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(
                color: theme.textColor,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),

          // ── Slider ──────────────────────────────────────
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 2,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                activeTrackColor: theme.primaryColor,
                inactiveTrackColor: theme.dividerColor,
                thumbColor: theme.primaryColor,
                overlayColor: theme.primaryColorSubtle,
                showValueIndicator: ShowValueIndicator.never,
              ),
              child: Slider(
                value: value.clamp(min, max),
                min: min,
                max: max,
                onChanged: onChanged,
                onChangeEnd: onChangeEnd,
              ),
            ),
          ),

          // ── Value label ──────────────────────────────────
          SizedBox(
            width: 44,
            child: Text(
              valueLabel,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: value == 0.0 ? theme.subTextColor : theme.primaryColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),

          // ── Reset button (shown when non-zero) ───────────
          AnimatedOpacity(
            opacity: value != 0.0 ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 150),
            child: GestureDetector(
              onTap: value != 0.0 ? () => onChanged(0.0) : null,
              child: Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(
                  Icons.refresh_rounded,
                  color: theme.subTextColor,
                  size: 16,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Adjustments panel
// ─────────────────────────────────────────────────────────────

/// The full adjustments panel showing all four sliders.
///
/// Reads from and writes to [EditorController] directly.
class AdjustmentsPanel extends StatelessWidget {
  /// Current brightness value.
  final double brightness;

  /// Current contrast value.
  final double contrast;

  /// Current saturation value.
  final double saturation;

  /// Current sharpness value (0.0–1.0).
  final double sharpness;

  /// Called when brightness changes.
  final void Function(double) onBrightnessChanged;

  /// Called when contrast changes.
  final void Function(double) onContrastChanged;

  /// Called when saturation changes.
  final void Function(double) onSaturationChanged;

  /// Called when sharpness changes.
  final void Function(double) onSharpnessChanged;

  const AdjustmentsPanel({
    super.key,
    required this.brightness,
    required this.contrast,
    required this.saturation,
    required this.sharpness,
    required this.onBrightnessChanged,
    required this.onContrastChanged,
    required this.onSaturationChanged,
    required this.onSharpnessChanged,
  });

  @override
  Widget build(BuildContext context) {
    final NovaPickerTheme theme = context.novaTheme;

    return Container(
      color: theme.surfaceColor,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AdjustmentSlider(
            label: 'Brightness',
            icon: Icons.brightness_6_outlined,
            value: brightness,
            onChanged: onBrightnessChanged,
          ),
          AdjustmentSlider(
            label: 'Contrast',
            icon: Icons.contrast_outlined,
            value: contrast,
            onChanged: onContrastChanged,
          ),
          AdjustmentSlider(
            label: 'Saturation',
            icon: Icons.water_drop_outlined,
            value: saturation,
            onChanged: onSaturationChanged,
          ),
          AdjustmentSlider(
            label: 'Sharpness',
            icon: Icons.lens_blur_rounded,
            value: sharpness,
            min: 0.0,
            max: 1.0,
            onChanged: onSharpnessChanged,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Adjustment colour matrix builder
// ─────────────────────────────────────────────────────────────

/// Builds a combined 4×5 colour matrix for the given adjustments.
///
/// Applied via [ColorFilter.matrix] on top of the filter matrix.
/// Order: brightness → contrast → saturation.
List<double> buildAdjustmentMatrix({
  required double brightness, // −1.0 to +1.0
  required double contrast, // −1.0 to +1.0
  required double saturation, // −1.0 to +1.0
}) {
  // ── Brightness: add offset to RGB channels ────────────────
  final double b = brightness * 255;

  // ── Contrast: scale around midpoint (0.5) ─────────────────
  // contrast in −1..+1 maps to scale factor 0..2
  final double c = contrast + 1.0; // 0.0–2.0
  final double co = 128 * (1 - c); // offset to keep midpoint fixed

  // ── Saturation: lerp between luminance and identity ────────
  // s=0 → greyscale, s=1 → identity, s>1 → boosted
  final double s = saturation + 1.0; // 0.0–2.0
  const double lR = 0.2126;
  const double lG = 0.7152;
  const double lB = 0.0722;
  final double sR = lR * (1 - s);
  final double sG = lG * (1 - s);
  final double sB = lB * (1 - s);

  // Combined: contrast × saturation then add brightness offset
  return [
    c * (sR + s),
    c * sG,
    c * sB,
    0,
    co + b,
    c * sR,
    c * (sG + s),
    c * sB,
    0,
    co + b,
    c * sR,
    c * sG,
    c * (sB + s),
    0,
    co + b,
    0,
    0,
    0,
    1,
    0,
  ];
}
