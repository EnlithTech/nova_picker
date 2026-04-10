import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../domain/entities/media_asset.dart';
import '../../core/constants/nova_constants.dart';
import '../../core/extensions/context_extensions.dart';
import '../theme/nova_picker_theme.dart';

/// A single tile in the media grid.
///
/// Displays the thumbnail, selection badge, duration badge,
/// and HD badge. All state is passed in — no internal state
/// except the thumbnail future.
class MediaTile extends StatefulWidget {
  /// The asset this tile represents.
  final MediaAsset asset;

  /// The 1-based selection index, or `null` if not selected.
  final int? selectionIndex;

  /// Whether selection is at max count and this tile is NOT selected.
  /// When true the tile is dimmed to indicate it cannot be selected.
  final bool isDisabled;

  /// Called when the tile is tapped.
  final VoidCallback onTap;

  /// Called when the tile is long-pressed (opens full-screen preview).
  final VoidCallback onLongPress;

  /// Provides thumbnail bytes for [asset] at [width]×[height] pixels.
  final Future<List<int>?> Function({
    required MediaAsset asset,
    required int width,
    required int height,
  }) thumbnailProvider;

  /// Whether haptic feedback is enabled.
  final bool hapticsEnabled;

  const MediaTile({
    super.key,
    required this.asset,
    required this.selectionIndex,
    required this.isDisabled,
    required this.onTap,
    required this.onLongPress,
    required this.thumbnailProvider,
    this.hapticsEnabled = true,
  });

  @override
  State<MediaTile> createState() => _MediaTileState();
}

class _MediaTileState extends State<MediaTile>
    with SingleTickerProviderStateMixin {
  Future<List<int>?>? _thumbnailFuture;
  int? _lastWidth;

  // ── Badge animation ───────────────────────────────────────
  late final AnimationController _badgeController;
  late final Animation<double> _badgeScale;

  @override
  void initState() {
    super.initState();
    _badgeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _badgeScale = CurvedAnimation(
      parent: _badgeController,
      curve: Curves.elasticOut,
    );
  }

  @override
  void didUpdateWidget(MediaTile oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Animate badge in/out on selection change
    final bool wasSelected = oldWidget.selectionIndex != null;
    final bool isSelected = widget.selectionIndex != null;
    if (!wasSelected && isSelected) {
      _badgeController.forward(from: 0);
    } else if (wasSelected && !isSelected) {
      _badgeController.reverse();
    }
  }

  @override
  void dispose() {
    _badgeController.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final NovaPickerTheme theme = context.novaTheme;
    final bool isSelected = widget.selectionIndex != null;

    return GestureDetector(
      onTap: () {
        if (widget.hapticsEnabled) context.hapticLight();
        widget.onTap();
      },
      onLongPress: () {
        if (widget.hapticsEnabled) context.hapticHeavy();
        widget.onLongPress();
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final int physicalSize =
              context.toPhysicalPixels(constraints.maxWidth).ceil();

          // Rebuild thumbnail future only when size changes
          if (_thumbnailFuture == null || physicalSize != _lastWidth) {
            _lastWidth = physicalSize;
            _thumbnailFuture = widget.thumbnailProvider(
              asset: widget.asset,
              width: physicalSize,
              height: physicalSize,
            );
          }

          return Stack(
            fit: StackFit.expand,
            children: [
              // ── Thumbnail ─────────────────────────────
              _ThumbnailImage(
                future: _thumbnailFuture!,
                backgroundColor: theme.surfaceColor,
              ),

              // ── Selected overlay ──────────────────────
              if (isSelected)
                AnimatedOpacity(
                  opacity: isSelected ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 150),
                  child: Container(
                    color: theme.primaryColor.withValues(alpha: 0.25),
                  ),
                ),

              // ── Disabled overlay ──────────────────────
              if (widget.isDisabled)
                Container(color: theme.overlayColor.withValues(alpha: 0.5)),

              // ── Video badges (duration + HD) ──────────
              if (widget.asset.type == NovaMediaType.video)
                Positioned(
                  left: 4,
                  bottom: 4,
                  child: _VideoBadges(
                    asset: widget.asset,
                    theme: theme,
                  ),
                ),

              // ── HD badge (images) ─────────────────────
              if (widget.asset.type == NovaMediaType.image && widget.asset.isHd)
                Positioned(
                  left: 4,
                  bottom: 4,
                  child: _HdBadge(theme: theme),
                ),

              // ── Selection badge ───────────────────────
              Positioned(
                top: 4,
                right: 4,
                child: ScaleTransition(
                  scale: _badgeScale,
                  child: _SelectionBadge(
                    index: widget.selectionIndex,
                    theme: theme,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Thumbnail image
// ─────────────────────────────────────────────────────────────

class _ThumbnailImage extends StatelessWidget {
  final Future<List<int>?> future;
  final Color backgroundColor;

  const _ThumbnailImage({
    required this.future,
    required this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<int>?>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.data != null) {
          return Image.memory(
            Uint8List.fromList(snapshot.data!),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => _Placeholder(color: backgroundColor),
          );
        }
        return _Placeholder(color: backgroundColor);
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Placeholder
// ─────────────────────────────────────────────────────────────

class _Placeholder extends StatelessWidget {
  final Color color;
  const _Placeholder({required this.color});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: color,
      child: const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 1.5,
            color: Colors.white24,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Selection badge
// ─────────────────────────────────────────────────────────────

class _SelectionBadge extends StatelessWidget {
  final int? index;
  final NovaPickerTheme theme;

  const _SelectionBadge({required this.index, required this.theme});

  @override
  Widget build(BuildContext context) {
    final bool isSelected = index != null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isSelected ? theme.primaryColor : Colors.transparent,
        border: Border.all(
          color: isSelected ? theme.primaryColor : Colors.white,
          width: 2,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: theme.primaryColor.withValues(alpha: 0.4),
                  blurRadius: 6,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: isSelected
          ? Center(
              child: Text(
                '$index',
                style: TextStyle(
                  color: theme.onPrimaryColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
            )
          : null,
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Video badges
// ─────────────────────────────────────────────────────────────

class _VideoBadges extends StatelessWidget {
  final MediaAsset asset;
  final NovaPickerTheme theme;

  const _VideoBadges({required this.asset, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Duration badge
        if (asset.duration != null)
          _Badge(
            label: asset.formattedDuration,
            icon: Icons.videocam_rounded,
            theme: theme,
          ),

        if (asset.duration != null && asset.isHd) const SizedBox(width: 4),

        // HD badge
        if (asset.isHd)
          _Badge(
            label: 'HD',
            theme: theme,
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
// HD badge (images)
// ─────────────────────────────────────────────────────────────

class _HdBadge extends StatelessWidget {
  final NovaPickerTheme theme;
  const _HdBadge({required this.theme});

  @override
  Widget build(BuildContext context) {
    return _Badge(label: 'HD', theme: theme);
  }
}

// ─────────────────────────────────────────────────────────────
// Generic badge
// ─────────────────────────────────────────────────────────────

class _Badge extends StatelessWidget {
  final String label;
  final IconData? icon;
  final NovaPickerTheme theme;

  const _Badge({
    required this.label,
    required this.theme,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: theme.overlayColor,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, color: Colors.white, size: 10),
            const SizedBox(width: 2),
          ],
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}
