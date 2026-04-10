import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../core/extensions/context_extensions.dart';
import '../../domain/entities/media_asset.dart';
import '../theme/nova_picker_theme.dart';

/// Animated horizontal strip showing the current ordered selection.
///
/// Slides in from the bottom when assets are selected.
/// Supports drag-to-reorder and tap-to-deselect.
class SelectionPreviewBar extends StatelessWidget {
  /// The ordered list of selected assets.
  final List<MediaAsset> selected;

  /// Called when the user taps a thumbnail to deselect it.
  final void Function(MediaAsset asset) onDeselect;

  /// Called when the user drag-reorders the selection.
  final void Function({required int oldIndex, required int newIndex}) onReorder;

  /// Called when the user taps the confirm / send button.
  final VoidCallback onConfirm;

  /// Provides thumbnail bytes for selected assets.
  final Future<List<int>?> Function({
    required MediaAsset asset,
    required int width,
    required int height,
  }) thumbnailProvider;

  /// Whether haptic feedback is enabled.
  final bool hapticsEnabled;

  /// The maximum selection count, or `null` if unlimited.
  final int? maxCount;

  const SelectionPreviewBar({
    super.key,
    required this.selected,
    required this.onDeselect,
    required this.onReorder,
    required this.onConfirm,
    required this.thumbnailProvider,
    this.hapticsEnabled = true,
    this.maxCount,
  });

  @override
  Widget build(BuildContext context) {
    final NovaPickerTheme theme = context.novaTheme;
    final bool isVisible = selected.isNotEmpty;

    return AnimatedSlide(
      offset: isVisible ? Offset.zero : const Offset(0, 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: isVisible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 200),
        child: Container(
          color: theme.surfaceColor.withValues(alpha: 0.04),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Divider ────────────────────────────────
              Divider(
                height: 1,
                thickness: 0.5,
                color: theme.dividerColor,
              ),

              // ── Thumbnail strip ────────────────────────
              SizedBox(
                height: 80,
                child: Row(
                  children: [
                    // ── Reorderable thumbnail list ───────
                    Expanded(
                      child: _ReorderableStrip(
                        selected: selected,
                        theme: theme,
                        thumbnailProvider: thumbnailProvider,
                        onDeselect: onDeselect,
                        onReorder: onReorder,
                        hapticsEnabled: hapticsEnabled,
                      ),
                    ),

                    // ── Confirm button ───────────────────
                    _ConfirmButton(
                      count: selected.length,
                      maxCount: maxCount,
                      theme: theme,
                      onTap: onConfirm,
                    ),
                  ],
                ),
              ),

              // ── Bottom safe area ───────────────────────
              SizedBox(height: context.bottomSafeArea),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Reorderable strip
// ─────────────────────────────────────────────────────────────

class _ReorderableStrip extends StatelessWidget {
  final List<MediaAsset> selected;
  final NovaPickerTheme theme;
  final Future<List<int>?> Function({
    required MediaAsset asset,
    required int width,
    required int height,
  }) thumbnailProvider;
  final void Function(MediaAsset asset) onDeselect;
  final void Function({required int oldIndex, required int newIndex}) onReorder;
  final bool hapticsEnabled;

  const _ReorderableStrip({
    required this.selected,
    required this.theme,
    required this.thumbnailProvider,
    required this.onDeselect,
    required this.onReorder,
    required this.hapticsEnabled,
  });

  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      proxyDecorator: (child, index, animation) {
        return AnimatedBuilder(
          animation: animation,
          builder: (context, child) {
            return Transform.scale(
              scale: 1.0 + animation.value * 0.08,
              child: child,
            );
          },
          child: child,
        );
      },
      onReorder: (oldIndex, newIndex) {
        if (hapticsEnabled) context.hapticMedium();
        int adjustedNew = newIndex;
        if (newIndex > oldIndex) adjustedNew = newIndex - 1;
        onReorder(oldIndex: oldIndex, newIndex: adjustedNew);
      },
      itemCount: selected.length,
      itemBuilder: (context, index) {
        final MediaAsset asset = selected[index];
        return _PreviewThumbnail(
          key: ValueKey(asset.id),
          asset: asset,
          index: index + 1,
          theme: theme,
          thumbnailProvider: thumbnailProvider,
          onDeselect: () {
            if (hapticsEnabled) context.hapticLight();
            onDeselect(asset);
          },
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Preview thumbnail
// ─────────────────────────────────────────────────────────────

class _PreviewThumbnail extends StatelessWidget {
  final MediaAsset asset;
  final int index;
  final NovaPickerTheme theme;
  final Future<List<int>?> Function({
    required MediaAsset asset,
    required int width,
    required int height,
  }) thumbnailProvider;
  final VoidCallback onDeselect;

  const _PreviewThumbnail({
    super.key,
    required this.asset,
    required this.index,
    required this.theme,
    required this.thumbnailProvider,
    required this.onDeselect,
  });

  @override
  Widget build(BuildContext context) {
    const double size = 56;
    const int physicalSize = 168; // 56 × 3× scale

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // ── Thumbnail ─────────────────────────────
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: FutureBuilder<List<int>?>(
                future: thumbnailProvider(
                  asset: asset,
                  width: physicalSize,
                  height: physicalSize,
                ),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.done &&
                      snapshot.data != null) {
                    return Image.memory(
                      Uint8List.fromList(snapshot.data!),
                      width: size,
                      height: size,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    );
                  }
                  return Container(
                    width: size,
                    height: size,
                    color: theme.dividerColor,
                  );
                },
              ),
            ),

            // ── Order badge ───────────────────────────
            Positioned(
              bottom: -2,
              left: -2,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: theme.primaryColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: theme.surfaceColor,
                    width: 1.5,
                  ),
                ),
                child: Center(
                  child: Text(
                    '$index',
                    style: TextStyle(
                      color: theme.onPrimaryColor,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),

            // ── Deselect button ───────────────────────
            Positioned(
              top: -4,
              right: -4,
              child: GestureDetector(
                onTap: onDeselect,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: theme.overlayColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: theme.surfaceColor,
                      width: 1.5,
                    ),
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: 10,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Confirm button
// ─────────────────────────────────────────────────────────────

class _ConfirmButton extends StatelessWidget {
  final int count;
  final int? maxCount;
  final NovaPickerTheme theme;
  final VoidCallback onTap;

  const _ConfirmButton({
    required this.count,
    required this.maxCount,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final String countLabel = maxCount != null ? '$count/$maxCount' : '$count';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: theme.primaryColor,
          borderRadius: BorderRadius.circular(theme.borderRadius / 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              countLabel,
              style: TextStyle(
                color: theme.onPrimaryColor,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.arrow_forward_rounded,
              color: theme.onPrimaryColor,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}
