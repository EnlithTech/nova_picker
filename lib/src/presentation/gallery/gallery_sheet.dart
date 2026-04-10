import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../config/picker_options.dart';
import '../../core/constants/nova_constants.dart';
import '../../core/extensions/context_extensions.dart';
import '../../domain/entities/media_asset.dart';
import '../../domain/entities/media_folder.dart';
import '../controllers/gallery_controller.dart';
import '../controllers/selection_controller.dart';
import '../theme/nova_picker_theme.dart';
import 'folder_dropdown.dart';
import 'media_grid.dart';
import 'selection_preview_bar.dart';
import 'folder_grid_screen.dart';
import 'hd_filter_toggle.dart';

class GallerySheet extends StatefulWidget {
  final GalleryController controller;
  final PickerOptions options;
  final void Function(List<MediaAsset> assets) onConfirm;
  final VoidCallback onCancel;

  const GallerySheet({
    super.key,
    required this.controller,
    required this.options,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  State<GallerySheet> createState() => _GallerySheetState();
}

class _GallerySheetState extends State<GallerySheet>
    with WidgetsBindingObserver {
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();

  double _currentSize = 0.5;
  MediaAsset? _previewAsset;

  /// Whether we sent the user to Settings and are waiting for them to return.
  bool _waitingForSettingsReturn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sheetController.addListener(_onSheetSizeChanged);
    widget.controller.initialise();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sheetController.removeListener(_onSheetSizeChanged);
    _sheetController.dispose();
    super.dispose();
  }

  // ── WidgetsBindingObserver ────────────────────────────────

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _waitingForSettingsReturn) {
      _waitingForSettingsReturn = false;
      // Re-run permission request + load after returning from Settings.
      widget.controller.retryAfterPermission();
    }
  }

  // ─────────────────────────────────────────────────────────

  void _onSheetSizeChanged() {
    if (!_sheetController.isAttached) return;
    final double size = _sheetController.size;
    if ((size - _currentSize).abs() > 0.005) {
      setState(() => _currentSize = size);
    }
  }

  void _onTileTap(MediaAsset asset) =>
      widget.controller.selection.toggle(asset);

  void _onTileLongPress(MediaAsset asset) =>
      setState(() => _previewAsset = asset);

  void _dismissPreview() => setState(() => _previewAsset = null);

  void _onConfirm() {
    final List<MediaAsset> selected = widget.controller.selection.selected;
    if (selected.isEmpty) return;
    widget.onConfirm(selected);
  }

  void _onFolderSelected(MediaFolder folder) =>
      widget.controller.switchFolder(folder);

  void _onShowAllFolders() {
    final GalleryState state = widget.controller.state;
    if (state is! GalleryLoaded) return;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FolderGridScreen(
          folders: state.folders,
          activeFolder: state.activeFolder,
          onFolderSelected: (folder) {
            widget.controller.switchFolder(folder);
          },
          coverThumbnailProvider: (assetId, assetType) {
            return widget.controller.fetchThumbnail(
              asset: MediaAsset(
                id: assetId,
                type: assetType == 'video'
                    ? NovaMediaType.video
                    : NovaMediaType.image,
                fileName: '',
                filePath: '',
                fileSize: 0,
                width: 0,
                height: 0,
                createdAt: DateTime.now(),
                modifiedAt: DateTime.now(),
                albumName: '',
                isHd: false,
                isFromCamera: false,
                mimeType: '',
                recentsGroup: NovaRecentsGroup.older,
              ),
              width: 256,
              height: 256,
            );
          },
        ),
      ),
    );
  }

  /// Opens the system app Settings page so the user can grant permission,
  /// then sets [_waitingForSettingsReturn] so [didChangeAppLifecycleState]
  /// triggers a retry when the app is foregrounded again.
  Future<void> _openSettings() async {
    _waitingForSettingsReturn = true;
    await SystemChannels.platform
        .invokeMethod<void>('SystemNavigator.routeUpdated');
    // Use the platform channel that opens app settings on both platforms.
    // This mirrors what permission_handler does internally without
    // requiring an external package.
    const MethodChannel settingsChannel =
        MethodChannel('com.novapicker/settings');
    try {
      await settingsChannel.invokeMethod<void>('openAppSettings');
    } catch (_) {
      // If the native side hasn't implemented this channel yet,
      // fall back gracefully — the observer will still fire on resume.
    }
  }

  @override
  Widget build(BuildContext context) {
    final NovaPickerTheme theme = context.novaTheme;
    final double topSafeArea = MediaQuery.of(context).padding.top;
    final double topPadding =
        ((_currentSize - 0.9) / 0.1).clamp(0.0, 1.0) * topSafeArea;

    return Stack(
      children: [
        DraggableScrollableSheet(
          controller: _sheetController,
          initialChildSize: 0.5,
          minChildSize: 0.25,
          maxChildSize: 1.0,
          snap: true,
          snapSizes: const [0.25, 0.5, 0.75, 1.0],
          builder: (context, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: theme.backgroundColor,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(
                    _currentSize >= 0.99 ? 0 : theme.borderRadius,
                  ),
                ),
              ),
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 50),
                    height: topPadding,
                  ),
                  _DragHandle(theme: theme),
                  _HeaderRow(
                    controller: widget.controller,
                    options: widget.options,
                    theme: theme,
                    onFolderSelected: _onFolderSelected,
                    onShowAllFolders: _onShowAllFolders,
                    onCancel: widget.onCancel,
                  ),
                  if (widget.options.showHdFilter)
                    _HdFilterRow(
                      controller: widget.controller,
                      theme: theme,
                    ),
                  Expanded(
                    child: _GalleryBody(
                      controller: widget.controller,
                      options: widget.options,
                      scrollController: scrollController,
                      onTileTap: _onTileTap,
                      onTileLongPress: _onTileLongPress,
                      onOpenSettings: _openSettings,
                    ),
                  ),
                  StreamBuilder<SelectionState>(
                    stream: widget.controller.selection.stream,
                    initialData: widget.controller.selection.state,
                    builder: (context, snapshot) {
                      final SelectionState selState =
                          snapshot.data ?? const SelectionEmpty();
                      final List<MediaAsset> selected =
                          selState is SelectionActive ? selState.selected : [];
                      return SelectionPreviewBar(
                        selected: selected,
                        onDeselect: (asset) =>
                            widget.controller.selection.deselect(asset),
                        onReorder: widget.controller.selection.reorder,
                        onConfirm: _onConfirm,
                        thumbnailProvider: widget.controller.fetchThumbnail,
                        hapticsEnabled: widget.options.hapticsEnabled,
                        maxCount: widget.options.maxCount,
                      );
                    },
                  ),
                ],
              ),
            );
          },
        ),
        if (_previewAsset != null)
          _FullScreenPreview(
            asset: _previewAsset!,
            theme: theme,
            thumbnailProvider: widget.controller.fetchThumbnail,
            onDismiss: _dismissPreview,
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Drag handle
// ─────────────────────────────────────────────────────────────

class _DragHandle extends StatelessWidget {
  final NovaPickerTheme theme;
  const _DragHandle({required this.theme});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: theme.dividerColor,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Header row
// ─────────────────────────────────────────────────────────────

class _HeaderRow extends StatelessWidget {
  final GalleryController controller;
  final PickerOptions options;
  final NovaPickerTheme theme;
  final void Function(MediaFolder) onFolderSelected;
  final VoidCallback onShowAllFolders;
  final VoidCallback onCancel;

  const _HeaderRow({
    required this.controller,
    required this.options,
    required this.theme,
    required this.onFolderSelected,
    required this.onShowAllFolders,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<GalleryState>(
      stream: controller.stream,
      initialData: controller.state,
      builder: (context, snapshot) {
        final GalleryState state = snapshot.data ?? const GalleryInitial();
        final List<MediaFolder> folders =
            state is GalleryLoaded ? state.folders : [];
        final MediaFolder? activeFolder =
            state is GalleryLoaded ? state.activeFolder : null;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                onPressed: onCancel,
                icon: Icon(Icons.close_rounded, color: theme.iconColor),
                iconSize: 22,
              ),
              Expanded(
                child: Center(
                  child: activeFolder != null
                      ? FolderDropdown(
                          activeFolder: activeFolder,
                          folders: folders,
                          onFolderSelected: onFolderSelected,
                          onShowAllFolders: onShowAllFolders,
                          hapticsEnabled: options.hapticsEnabled,
                          coverThumbnailProvider: (assetId, assetType) {
                            return controller.fetchThumbnail(
                              asset: MediaAsset(
                                id: assetId,
                                type: assetType == 'video'
                                    ? NovaMediaType.video
                                    : NovaMediaType.image,
                                fileName: '',
                                filePath: '',
                                fileSize: 0,
                                width: 0,
                                height: 0,
                                createdAt: DateTime.now(),
                                modifiedAt: DateTime.now(),
                                albumName: '',
                                isHd: false,
                                isFromCamera: false,
                                mimeType: '',
                                recentsGroup: NovaRecentsGroup.older,
                              ),
                              width: 132,
                              height: 132,
                            );
                          },
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────
// HD filter row
// ─────────────────────────────────────────────────────────────

class _HdFilterRow extends StatelessWidget {
  final GalleryController controller;
  final NovaPickerTheme theme;

  const _HdFilterRow({required this.controller, required this.theme});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<GalleryState>(
      stream: controller.stream,
      initialData: controller.state,
      builder: (context, snapshot) {
        final GalleryState state = snapshot.data ?? const GalleryInitial();
        final bool hdOnly = state is GalleryLoaded ? state.hdOnly : false;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: HdFilterToggle(
              isActive: hdOnly,
              onToggle: controller.toggleHdFilter,
              hapticsEnabled: true,
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Gallery body
// ─────────────────────────────────────────────────────────────

class _GalleryBody extends StatelessWidget {
  final GalleryController controller;
  final PickerOptions options;
  final ScrollController scrollController;
  final void Function(MediaAsset) onTileTap;
  final void Function(MediaAsset) onTileLongPress;
  final VoidCallback onOpenSettings;

  const _GalleryBody({
    required this.controller,
    required this.options,
    required this.scrollController,
    required this.onTileTap,
    required this.onTileLongPress,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final NovaPickerTheme theme = context.novaTheme;

    return StreamBuilder<GalleryState>(
      stream: controller.stream,
      initialData: controller.state,
      builder: (context, snapshot) {
        final GalleryState state = snapshot.data ?? const GalleryInitial();

        return switch (state) {
          GalleryInitial() || GalleryLoading() => Center(
              child: CircularProgressIndicator(
                color: theme.primaryColor,
                strokeWidth: 2,
              ),
            ),
          GalleryPermissionDenied(status: final status) =>
            _PermissionDeniedView(
              status: status,
              theme: theme,
              onOpenSettings: onOpenSettings,
            ),
          GalleryError(exception: final e) =>
            _ErrorView(message: e.toString(), theme: theme),
          GalleryLoaded() => StreamBuilder<SelectionState>(
              stream: controller.selection.stream,
              initialData: controller.selection.state,
              builder: (context, selSnapshot) {
                final SelectionState selState =
                    selSnapshot.data ?? const SelectionEmpty();
                final bool isAtMaxCount =
                    selState is SelectionActive ? selState.isAtMaxCount : false;

                return MediaGrid(
                  assets: state.assets,
                  gridColumns: state.gridColumns,
                  isLoadingMore: state.isLoadingMore,
                  hasReachedEnd: state.hasReachedEnd,
                  selectionIndexOf: controller.selection.selectionIndexOf,
                  isAtMaxCount: isAtMaxCount,
                  onTap: onTileTap,
                  onLongPress: onTileLongPress,
                  onLoadMore: controller.loadNextPage,
                  onColumnsChanged: controller.setGridColumns,
                  thumbnailProvider: controller.fetchThumbnail,
                  scrollController: scrollController,
                  hapticsEnabled: options.hapticsEnabled,
                );
              },
            ),
        };
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Permission denied view
// ─────────────────────────────────────────────────────────────

class _PermissionDeniedView extends StatelessWidget {
  final NovaPermissionStatus status;
  final NovaPickerTheme theme;
  final VoidCallback onOpenSettings;

  const _PermissionDeniedView({
    required this.status,
    required this.theme,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final bool isPermanent = status == NovaPermissionStatus.permanentlyDenied;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.photo_library_outlined,
              size: 56,
              color: theme.subTextColor,
            ),
            const SizedBox(height: 16),
            Text(
              'Photo Access Required',
              style: TextStyle(
                color: theme.textColor,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              isPermanent
                  ? 'Photo access was denied. Please enable it in Settings to browse your media.'
                  : 'Photo and video access is required to browse your media library.',
              style: TextStyle(
                color: theme.subTextColor,
                fontSize: 14,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            // Show "Open Settings" for permanent denial,
            // "Grant Access" (re-requests) for soft denial.
            GestureDetector(
              onTap: onOpenSettings,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: theme.primaryColor,
                  borderRadius: BorderRadius.circular(theme.borderRadius),
                ),
                child: Text(
                  isPermanent ? 'Open Settings' : 'Grant Access',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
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
// Error view
// ─────────────────────────────────────────────────────────────

class _ErrorView extends StatelessWidget {
  final String message;
  final NovaPickerTheme theme;

  const _ErrorView({required this.message, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded,
                size: 48, color: theme.errorColor),
            const SizedBox(height: 12),
            Text(
              'Something went wrong',
              style: TextStyle(
                color: theme.textColor,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              style: TextStyle(color: theme.subTextColor, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Full-screen preview overlay
// ─────────────────────────────────────────────────────────────

class _FullScreenPreview extends StatelessWidget {
  final MediaAsset asset;
  final NovaPickerTheme theme;
  final Future<List<int>?> Function({
    required MediaAsset asset,
    required int width,
    required int height,
  }) thumbnailProvider;
  final VoidCallback onDismiss;

  const _FullScreenPreview({
    required this.asset,
    required this.theme,
    required this.thumbnailProvider,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onDismiss,
      child: Container(
        color: theme.overlayColor,
        child: Center(
          child: Hero(
            tag: 'nova_preview_${asset.id}',
            child: FutureBuilder<List<int>?>(
              future: thumbnailProvider(
                asset: asset,
                width: context.toPhysicalPixels(context.screenWidth).toInt(),
                height: context.toPhysicalPixels(context.screenHeight).toInt(),
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.done &&
                    snapshot.data != null) {
                  return Image.memory(
                    Uint8List.fromList(snapshot.data!),
                    fit: BoxFit.contain,
                  );
                }
                return CircularProgressIndicator(
                  color: theme.primaryColor,
                  strokeWidth: 2,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
