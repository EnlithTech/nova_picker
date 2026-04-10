import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../core/extensions/context_extensions.dart';
import '../../domain/entities/media_folder.dart';
import '../theme/nova_picker_theme.dart';

/// Animated folder dropdown shown above the media grid.
class FolderDropdown extends StatefulWidget {
  final MediaFolder activeFolder;
  final List<MediaFolder> folders;
  final void Function(MediaFolder folder) onFolderSelected;
  final VoidCallback onShowAllFolders;
  final Future<List<int>?> Function(String assetId, String assetType)?
      coverThumbnailProvider;
  final bool hapticsEnabled;

  const FolderDropdown({
    super.key,
    required this.activeFolder,
    required this.folders,
    required this.onFolderSelected,
    required this.onShowAllFolders,
    this.coverThumbnailProvider,
    this.hapticsEnabled = true,
  });

  @override
  State<FolderDropdown> createState() => _FolderDropdownState();
}

class _FolderDropdownState extends State<FolderDropdown>
    with SingleTickerProviderStateMixin {
  bool _isOpen = false;
  late final AnimationController _animController;
  late final Animation<double> _chevronRotation;
  late final Animation<double> _dropdownOpacity;
  late final Animation<Offset> _dropdownSlide;

  OverlayEntry? _overlayEntry;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _chevronRotation = Tween<double>(begin: 0, end: 0.5).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );
    _dropdownOpacity = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );
    _dropdownSlide = Tween<Offset>(
      begin: const Offset(0, -0.05),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _closeDropdown();
    _animController.dispose();
    super.dispose();
  }

  void _toggleDropdown() {
    if (widget.hapticsEnabled) context.hapticLight();
    if (_isOpen) {
      _closeDropdown();
    } else {
      _openDropdown();
    }
  }

  void _openDropdown() {
    setState(() => _isOpen = true);
    _animController.forward();

    final RenderBox renderBox = context.findRenderObject() as RenderBox;
    final Offset offset = renderBox.localToGlobal(Offset.zero);
    final Size size = renderBox.size;
    final NovaPickerTheme theme = context.novaTheme;
    final double screenHeight = MediaQuery.sizeOf(context).height;
    final double screenWidth = MediaQuery.sizeOf(context).width;

    // How much space is available below and above the anchor
    final double anchorBottom = offset.dy + size.height;
    final double spaceBelow = screenHeight - anchorBottom - 8;
    final double spaceAbove = offset.dy - 8;
    final bool openDownward = spaceBelow >= 200 || spaceBelow >= spaceAbove;

    // Horizontal centering clamped to screen edges
    const double dropdownWidth = 260;
    final double left = ((screenWidth - dropdownWidth) / 2)
        .clamp(8.0, screenWidth - dropdownWidth - 8);

    _overlayEntry = OverlayEntry(
      builder: (overlayContext) => _DropdownOverlay(
        theme: theme,
        folders: widget.folders,
        activeFolder: widget.activeFolder,
        anchorOffset: offset,
        anchorSize: size,
        left: left,
        dropdownWidth: dropdownWidth,
        openDownward: openDownward,
        maxHeight: openDownward
            ? spaceBelow.clamp(120.0, screenHeight * 0.55)
            : spaceAbove.clamp(120.0, screenHeight * 0.55),
        screenHeight: screenHeight,
        opacity: _dropdownOpacity,
        slide: _dropdownSlide,
        onFolderSelected: (folder) {
          _closeDropdown();
          widget.onFolderSelected(folder);
        },
        onShowAllFolders: () {
          _closeDropdown();
          widget.onShowAllFolders();
        },
        onDismiss: _closeDropdown,
        coverThumbnailProvider: widget.coverThumbnailProvider,
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  void _closeDropdown() {
    if (!_isOpen) return;
    _animController.reverse().then((_) {
      _overlayEntry?.remove();
      _overlayEntry = null;
      if (mounted) setState(() => _isOpen = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final NovaPickerTheme theme = context.novaTheme;

    return GestureDetector(
      onTap: _toggleDropdown,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                widget.activeFolder.name,
                style: TextStyle(
                  color: theme.textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            RotationTransition(
              turns: _chevronRotation,
              child: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: theme.iconColor,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Dropdown overlay
// ─────────────────────────────────────────────────────────────

class _DropdownOverlay extends StatelessWidget {
  final NovaPickerTheme theme;
  final List<MediaFolder> folders;
  final MediaFolder activeFolder;
  final Offset anchorOffset;
  final Size anchorSize;
  final double left;
  final double dropdownWidth;
  final bool openDownward;
  final double maxHeight;
  final double screenHeight;
  final Animation<double> opacity;
  final Animation<Offset> slide;
  final void Function(MediaFolder) onFolderSelected;
  final VoidCallback onShowAllFolders;
  final VoidCallback onDismiss;
  final Future<List<int>?> Function(String assetId, String assetType)?
      coverThumbnailProvider;

  const _DropdownOverlay({
    required this.theme,
    required this.folders,
    required this.activeFolder,
    required this.anchorOffset,
    required this.anchorSize,
    required this.left,
    required this.dropdownWidth,
    required this.openDownward,
    required this.maxHeight,
    required this.screenHeight,
    required this.opacity,
    required this.slide,
    required this.onFolderSelected,
    required this.onShowAllFolders,
    required this.onDismiss,
    this.coverThumbnailProvider,
  });

  @override
  Widget build(BuildContext context) {
    // Position the panel above or below the anchor
    final double topVal = anchorOffset.dy + anchorSize.height + 4;
    final double bottomVal = screenHeight - anchorOffset.dy + 4;

    return Stack(
      children: [
        // ── Dismiss barrier ───────────────────────────────
        Positioned.fill(
          child: GestureDetector(
            onTap: onDismiss,
            behavior: HitTestBehavior.opaque,
            child: const SizedBox.expand(),
          ),
        ),

        // ── Dropdown panel ────────────────────────────────
        Positioned(
          left: left,
          top: openDownward ? topVal : null,
          bottom: openDownward ? null : bottomVal,
          width: dropdownWidth,
          child: FadeTransition(
            opacity: opacity,
            child: SlideTransition(
              position: slide,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  constraints: BoxConstraints(maxHeight: maxHeight),
                  decoration: BoxDecoration(
                    color: theme.surfaceColor,
                    borderRadius: BorderRadius.circular(theme.borderRadius),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // ── Folder list ──────────────────
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: folders.length,
                          itemBuilder: (context, index) {
                            final MediaFolder folder = folders[index];
                            final bool isActive = folder.id == activeFolder.id;
                            return _FolderRow(
                              folder: folder,
                              isActive: isActive,
                              theme: theme,
                              onTap: () => onFolderSelected(folder),
                              coverThumbnailProvider: coverThumbnailProvider,
                            );
                          },
                        ),
                      ),

                      // ── Divider ──────────────────────
                      Divider(
                        height: 1,
                        thickness: 0.5,
                        color: theme.dividerColor,
                      ),

                      // ── All folders button ────────────
                      InkWell(
                        onTap: onShowAllFolders,
                        borderRadius: BorderRadius.only(
                          bottomLeft: Radius.circular(theme.borderRadius),
                          bottomRight: Radius.circular(theme.borderRadius),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.grid_view_rounded,
                                color: theme.primaryColor,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'All Folders',
                                style: TextStyle(
                                  color: theme.primaryColor,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Folder row
// ─────────────────────────────────────────────────────────────

class _FolderRow extends StatelessWidget {
  final MediaFolder folder;
  final bool isActive;
  final NovaPickerTheme theme;
  final VoidCallback onTap;
  final Future<List<int>?> Function(String assetId, String assetType)?
      coverThumbnailProvider;

  const _FolderRow({
    required this.folder,
    required this.isActive,
    required this.theme,
    required this.onTap,
    this.coverThumbnailProvider,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            // ── Cover thumbnail ───────────────────────
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: 44,
                height: 44,
                child: _CoverThumbnail(
                  folder: folder,
                  theme: theme,
                  provider: coverThumbnailProvider,
                ),
              ),
            ),
            const SizedBox(width: 12),

            // ── Name + count ──────────────────────────
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    folder.name,
                    style: TextStyle(
                      color: theme.textColor,
                      fontSize: 14,
                      fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    folder.formattedAssetCount,
                    style: TextStyle(
                      color: theme.subTextColor,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            // ── Active checkmark ──────────────────────
            if (isActive)
              Icon(
                Icons.check_rounded,
                color: theme.primaryColor,
                size: 18,
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Cover thumbnail
// ─────────────────────────────────────────────────────────────

class _CoverThumbnail extends StatelessWidget {
  final MediaFolder folder;
  final NovaPickerTheme theme;
  final Future<List<int>?> Function(String assetId, String assetType)? provider;

  const _CoverThumbnail({
    required this.folder,
    required this.theme,
    this.provider,
  });

  @override
  Widget build(BuildContext context) {
    if (!folder.hasCover || provider == null || folder.coverAssetId == null) {
      return _Placeholder(theme: theme);
    }

    return FutureBuilder<List<int>?>(
      future: provider!(
        folder.coverAssetId!,
        folder.coverAssetType?.name ?? 'image',
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.data != null) {
          return Image.memory(
            Uint8List.fromList(snapshot.data!),
            fit: BoxFit.cover,
            gaplessPlayback: true,
          );
        }
        return _Placeholder(theme: theme);
      },
    );
  }
}

class _Placeholder extends StatelessWidget {
  final NovaPickerTheme theme;
  const _Placeholder({required this.theme});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: theme.dividerColor,
      child: Icon(
        Icons.photo_outlined,
        color: theme.subTextColor,
        size: 20,
      ),
    );
  }
}
