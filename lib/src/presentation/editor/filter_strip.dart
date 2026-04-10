import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../core/extensions/context_extensions.dart';
import '../theme/nova_picker_theme.dart';

// ─────────────────────────────────────────────────────────────
// Filter definitions
// ─────────────────────────────────────────────────────────────

/// A named image filter defined by a 4×5 [ColorMatrix].
class NovaFilter {
  final String name;

  /// A flat list of 20 doubles representing a 4×5 colour matrix.
  /// Row-major: [R, G, B, A, offset] × 4 rows.
  final List<double> matrix;

  const NovaFilter({required this.name, required this.matrix});
}

/// The 15 built-in Nova Picker filters.
const List<NovaFilter> novaFilters = [
  NovaFilter(
    name: 'Original',
    matrix: [
      1, 0, 0, 0, 0, // R
      0, 1, 0, 0, 0, // G
      0, 0, 1, 0, 0, // B
      0, 0, 0, 1, 0, // A
    ],
  ),
  NovaFilter(
    name: 'Vivid',
    matrix: [
      1.3,
      0,
      0,
      0,
      -15,
      0,
      1.3,
      0,
      0,
      -15,
      0,
      0,
      1.3,
      0,
      -15,
      0,
      0,
      0,
      1,
      0,
    ],
  ),
  NovaFilter(
    name: 'Cool',
    matrix: [
      0.9,
      0,
      0,
      0,
      0,
      0,
      0.9,
      0,
      0,
      5,
      0,
      0,
      1.2,
      0,
      10,
      0,
      0,
      0,
      1,
      0,
    ],
  ),
  NovaFilter(
    name: 'Warm',
    matrix: [
      1.2,
      0,
      0,
      0,
      10,
      0,
      1.0,
      0,
      0,
      5,
      0,
      0,
      0.8,
      0,
      -5,
      0,
      0,
      0,
      1,
      0,
    ],
  ),
  NovaFilter(
    name: 'Mono',
    matrix: [
      0.33,
      0.59,
      0.11,
      0,
      0,
      0.33,
      0.59,
      0.11,
      0,
      0,
      0.33,
      0.59,
      0.11,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ],
  ),
  NovaFilter(
    name: 'Noir',
    matrix: [
      0.33,
      0.59,
      0.11,
      0,
      -20,
      0.33,
      0.59,
      0.11,
      0,
      -20,
      0.33,
      0.59,
      0.11,
      0,
      -20,
      0,
      0,
      0,
      1,
      0,
    ],
  ),
  NovaFilter(
    name: 'Fade',
    matrix: [
      0.8,
      0,
      0,
      0,
      40,
      0,
      0.8,
      0,
      0,
      40,
      0,
      0,
      0.8,
      0,
      40,
      0,
      0,
      0,
      1,
      0,
    ],
  ),
  NovaFilter(
    name: 'Chrome',
    matrix: [
      1.0,
      0,
      0,
      0,
      10,
      0,
      0.95,
      0,
      0,
      5,
      0,
      0,
      0.85,
      0,
      -10,
      0,
      0,
      0,
      1,
      0,
    ],
  ),
  NovaFilter(
    name: 'Sepia',
    matrix: [
      0.39,
      0.77,
      0.19,
      0,
      0,
      0.35,
      0.69,
      0.17,
      0,
      0,
      0.27,
      0.53,
      0.13,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ],
  ),
  NovaFilter(
    name: 'Lush',
    matrix: [
      0.9,
      0,
      0,
      0,
      0,
      0,
      1.2,
      0,
      0,
      5,
      0,
      0,
      0.9,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ],
  ),
  NovaFilter(
    name: 'Dusk',
    matrix: [
      1.1,
      0,
      0,
      0,
      5,
      0,
      0.9,
      0,
      0,
      -5,
      0,
      0,
      1.1,
      0,
      10,
      0,
      0,
      0,
      1,
      0,
    ],
  ),
  NovaFilter(
    name: 'Arctic',
    matrix: [
      0.8,
      0,
      0,
      0,
      20,
      0,
      0.9,
      0,
      0,
      20,
      0,
      0,
      1.1,
      0,
      30,
      0,
      0,
      0,
      1,
      0,
    ],
  ),
  NovaFilter(
    name: 'Ember',
    matrix: [
      1.3,
      0,
      0,
      0,
      20,
      0,
      0.9,
      0,
      0,
      -5,
      0,
      0,
      0.7,
      0,
      -10,
      0,
      0,
      0,
      1,
      0,
    ],
  ),
  NovaFilter(
    name: 'Matte',
    matrix: [
      0.85,
      0,
      0,
      0,
      30,
      0,
      0.85,
      0,
      0,
      25,
      0,
      0,
      0.85,
      0,
      20,
      0,
      0,
      0,
      1,
      0,
    ],
  ),
  NovaFilter(
    name: 'Punch',
    matrix: [
      1.4,
      0,
      0,
      0,
      -20,
      0,
      1.2,
      0,
      0,
      -10,
      0,
      0,
      1.0,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ],
  ),
];

// ─────────────────────────────────────────────────────────────
// Filter strip widget
// ─────────────────────────────────────────────────────────────

/// Horizontal scrollable row of filter preview thumbnails.
class FilterStrip extends StatelessWidget {
  /// Raw thumbnail bytes used for filter preview images.
  final List<int> previewImageBytes;

  /// The index of the currently active filter.
  final int selectedIndex;

  /// Called when the user taps a filter.
  final void Function(int index) onFilterSelected;

  const FilterStrip({
    super.key,
    required this.previewImageBytes,
    required this.selectedIndex,
    required this.onFilterSelected,
  });

  @override
  Widget build(BuildContext context) {
    final NovaPickerTheme theme = context.novaTheme;

    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: novaFilters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final NovaFilter filter = novaFilters[index];
          final bool isSelected = index == selectedIndex;

          return GestureDetector(
            onTap: () => onFilterSelected(index),
            child: _FilterTile(
              filter: filter,
              imageBytes: previewImageBytes,
              isSelected: isSelected,
              theme: theme,
            ),
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Filter tile
// ─────────────────────────────────────────────────────────────

class _FilterTile extends StatelessWidget {
  final NovaFilter filter;
  final List<int> imageBytes;
  final bool isSelected;
  final NovaPickerTheme theme;

  const _FilterTile({
    required this.filter,
    required this.imageBytes,
    required this.isSelected,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Preview thumbnail ──────────────────────────
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? theme.primaryColor : Colors.transparent,
              width: 2.5,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: ColorFiltered(
              colorFilter: ColorFilter.matrix(filter.matrix),
              child: Image.memory(
                Uint8List.fromList(imageBytes),
                fit: BoxFit.cover,
                gaplessPlayback: true,
              ),
            ),
          ),
        ),

        const SizedBox(height: 4),

        // ── Filter name ────────────────────────────────
        Text(
          filter.name,
          style: TextStyle(
            color: isSelected ? theme.primaryColor : theme.subTextColor,
            fontSize: 10,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Filter utility
// ─────────────────────────────────────────────────────────────

/// Returns the [ColorFilter] for the filter at [index].
ColorFilter novaColorFilterAt(int index) {
  final List<double> matrix =
      novaFilters[index.clamp(0, novaFilters.length - 1)].matrix;
  return ColorFilter.matrix(matrix);
}

/// Wraps [child] in the filter at [index].
Widget applyNovaFilter({required int index, required Widget child}) {
  if (index == 0) return child; // Original — no filter
  return ColorFiltered(
    colorFilter: novaColorFilterAt(index),
    child: child,
  );
}
