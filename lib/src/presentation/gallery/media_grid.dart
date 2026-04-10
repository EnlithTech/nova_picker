import 'package:flutter/material.dart';
import '../../core/constants/nova_constants.dart';
import '../../core/extensions/context_extensions.dart';
import '../../domain/entities/media_asset.dart';
import '../theme/nova_picker_theme.dart';
import 'media_tile.dart';

/// The scrollable media asset grid.
///
/// Renders [MediaTile] widgets, handles infinite scroll,
/// and supports pinch-to-zoom column resizing.
class MediaGrid extends StatefulWidget {
  /// The assets to display.
  final List<MediaAsset> assets;

  /// The current grid column count.
  final NovaGridColumns gridColumns;

  /// Whether more assets are currently being fetched.
  final bool isLoadingMore;

  /// Whether all pages have been loaded.
  final bool hasReachedEnd;

  /// Returns the 1-based selection index for [asset],
  /// or `null` if not selected.
  final int? Function(MediaAsset asset) selectionIndexOf;

  /// Whether the max selection count has been reached.
  final bool isAtMaxCount;

  /// Called when a tile is tapped.
  final void Function(MediaAsset asset) onTap;

  /// Called when a tile is long-pressed.
  final void Function(MediaAsset asset) onLongPress;

  /// Called when the grid needs the next page of assets.
  final VoidCallback onLoadMore;

  /// Called when the user pinch-zooms to a new column count.
  final void Function(NovaGridColumns columns) onColumnsChanged;

  /// Provides thumbnail bytes for a given asset.
  final Future<List<int>?> Function({
    required MediaAsset asset,
    required int width,
    required int height,
  }) thumbnailProvider;

  /// An optional scroll controller (e.g. from a DraggableScrollableSheet).
  final ScrollController? scrollController;

  /// Whether haptic feedback is enabled.
  final bool hapticsEnabled;

  const MediaGrid({
    super.key,
    required this.assets,
    required this.gridColumns,
    required this.isLoadingMore,
    required this.hasReachedEnd,
    required this.selectionIndexOf,
    required this.isAtMaxCount,
    required this.onTap,
    required this.onLongPress,
    required this.onLoadMore,
    required this.onColumnsChanged,
    required this.thumbnailProvider,
    this.scrollController,
    this.hapticsEnabled = true,
  });

  @override
  State<MediaGrid> createState() => _MediaGridState();
}

class _MediaGridState extends State<MediaGrid> {
  late final ScrollController _scrollController;
  bool _ownsScrollController = false;

  // ── Pinch-to-zoom ─────────────────────────────────────────
  double _baseScaleDelta = 0.0;

  @override
  void initState() {
    super.initState();
    if (widget.scrollController != null) {
      _scrollController = widget.scrollController!;
    } else {
      _scrollController = ScrollController();
      _ownsScrollController = true;
    }
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    if (_ownsScrollController) _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final double maxScroll = _scrollController.position.maxScrollExtent;
    final double current = _scrollController.offset;
    // Trigger load more when within 300px of the bottom
    if (current >= maxScroll - 300) {
      widget.onLoadMore();
    }
  }

  // ─────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final NovaPickerTheme theme = context.novaTheme;
    final int columns = widget.gridColumns.count;

    return GestureDetector(
      onScaleStart: (_) => _baseScaleDelta = 0.0,
      onScaleUpdate: (details) {
        final double delta = details.scale - 1.0 - _baseScaleDelta;
        if (delta.abs() > 0.15) {
          _baseScaleDelta = details.scale - 1.0;
          final NovaGridColumns next = NovaGridColumnsX.fromPinch(
            currentColumns: widget.gridColumns,
            scaleDelta: delta,
          );
          if (next != widget.gridColumns) {
            if (widget.hapticsEnabled) context.hapticSelection();
            widget.onColumnsChanged(next);
          }
        }
      },
      child: CustomScrollView(
        controller: _scrollController,
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ── Asset grid ────────────────────────────────
          SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 1.5,
              mainAxisSpacing: 1.5,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final MediaAsset asset = widget.assets[index];
                final int? selectionIdx = widget.selectionIndexOf(asset);
                final bool isSelected = selectionIdx != null;
                final bool isDisabled = widget.isAtMaxCount && !isSelected;

                return MediaTile(
                  key: ValueKey(asset.id),
                  asset: asset,
                  selectionIndex: selectionIdx,
                  isDisabled: isDisabled,
                  onTap: () => widget.onTap(asset),
                  onLongPress: () => widget.onLongPress(asset),
                  thumbnailProvider: widget.thumbnailProvider,
                  hapticsEnabled: widget.hapticsEnabled,
                );
              },
              childCount: widget.assets.length,
            ),
          ),

          // ── Loading indicator ─────────────────────────
          SliverToBoxAdapter(
            child: _LoadingFooter(
              isLoadingMore: widget.isLoadingMore,
              hasReachedEnd: widget.hasReachedEnd,
              assetCount: widget.assets.length,
              theme: theme,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Loading footer
// ─────────────────────────────────────────────────────────────

class _LoadingFooter extends StatelessWidget {
  final bool isLoadingMore;
  final bool hasReachedEnd;
  final int assetCount;
  final NovaPickerTheme theme;

  const _LoadingFooter({
    required this.isLoadingMore,
    required this.hasReachedEnd,
    required this.assetCount,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoadingMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: theme.primaryColor,
            ),
          ),
        ),
      );
    }

    if (hasReachedEnd && assetCount > 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: Text(
            '$assetCount items',
            style: TextStyle(
              color: theme.subTextColor,
              fontSize: 12,
            ),
          ),
        ),
      );
    }

    // Empty state
    if (assetCount == 0 && !isLoadingMore) {
      return SizedBox(
        height: 300,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.photo_library_outlined,
                size: 48,
                color: theme.subTextColor,
              ),
              const SizedBox(height: 12),
              Text(
                'No media found',
                style: TextStyle(
                  color: theme.subTextColor,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}
