import 'package:flutter/material.dart';
import '../../core/extensions/context_extensions.dart';
import '../theme/nova_picker_theme.dart';

/// A standalone animated HD-only toggle pill.
///
/// Extracted from [GallerySheet] so it can be embedded in any
/// toolbar without duplicating the animation logic.
class HdFilterToggle extends StatelessWidget {
  /// Whether the HD filter is currently active.
  final bool isActive;

  /// Called when the user taps the toggle.
  final VoidCallback onToggle;

  /// Whether haptic feedback is enabled.
  final bool hapticsEnabled;

  const HdFilterToggle({
    super.key,
    required this.isActive,
    required this.onToggle,
    this.hapticsEnabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final NovaPickerTheme theme = context.novaTheme;

    return GestureDetector(
      onTap: () {
        if (hapticsEnabled) context.hapticSelection();
        onToggle();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isActive ? theme.primaryColor : theme.surfaceColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive ? theme.primaryColor : theme.dividerColor,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Icon(
                isActive ? Icons.hd_rounded : Icons.hd_outlined,
                key: ValueKey(isActive),
                color: isActive ? theme.onPrimaryColor : theme.subTextColor,
                size: 16,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              'HD',
              style: TextStyle(
                color: isActive ? theme.onPrimaryColor : theme.subTextColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
