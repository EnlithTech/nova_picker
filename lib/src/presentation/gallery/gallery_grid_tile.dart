import 'dart:typed_data';
import 'package:flutter/material.dart';

import '../../../nova_picker.dart';
import '../../core/utils/file_utils.dart';

/// A single tappable tile in the gallery grid.
///
/// Displays a thumbnail image (or a grey placeholder when bytes are null),
/// a numbered selection badge, a video duration overlay, and an optional
/// dim overlay when the max selection count has been reached.
class GalleryGridTile extends StatelessWidget {
  final MediaAsset asset;

  /// Raw PNG/JPEG bytes for the thumbnail. `null` shows a placeholder.
  final List<int>? thumbnailBytes;

  /// Whether this asset is currently selected.
  final bool isSelected;

  /// 1-based selection order badge number, or `null` when not selected.
  final int? selectionIndex;

  /// Whether the picker has reached its maximum selection count.
  final bool isAtMaxCount;

  /// Called when the tile is tapped.
  final VoidCallback onTap;

  const GalleryGridTile({
    super.key,
    required this.asset,
    required this.thumbnailBytes,
    required this.isSelected,
    required this.selectionIndex,
    required this.isAtMaxCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Thumbnail / placeholder ─────────────────────
          _buildThumbnail(),

          // ── Dim overlay for unselected tiles at max count
          if (isAtMaxCount && !isSelected)
            Container(color: Colors.black.withValues(alpha: 0.45)),

          // ── Video duration overlay ───────────────────────
          if (asset.type == NovaMediaType.video && asset.duration != null)
            _buildDurationOverlay(),

          // ── Selection badge ──────────────────────────────
          if (isSelected && selectionIndex != null)
            _buildSelectionBadge(context),
        ],
      ),
    );
  }

  Widget _buildThumbnail() {
    if (thumbnailBytes == null) {
      return Container(color: const Color(0xFF2C2C2E));
    }
    return Image.memory(
      Uint8List.fromList(thumbnailBytes!),
      fit: BoxFit.cover,
      gaplessPlayback: true,
    );
  }

  Widget _buildDurationOverlay() {
    final String label = FileUtils.formatDuration(asset.duration!);
    return Positioned(
      left: 4,
      bottom: 4,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionBadge(BuildContext context) {
    return Positioned(
      top: 6,
      right: 6,
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Text(
          '$selectionIndex',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
