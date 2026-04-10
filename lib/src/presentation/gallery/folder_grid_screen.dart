import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../core/extensions/context_extensions.dart';
import '../../domain/entities/media_folder.dart';
import '../theme/nova_picker_theme.dart';

/// Full-screen grid of all available folders.
///
/// Shown when the user taps "All Folders" in [FolderDropdown].
class FolderGridScreen extends StatelessWidget {
  final List<MediaFolder> folders;
  final MediaFolder activeFolder;
  final void Function(MediaFolder folder) onFolderSelected;
  final Future<List<int>?> Function(String assetId, String assetType)?
      coverThumbnailProvider;

  const FolderGridScreen({
    super.key,
    required this.folders,
    required this.activeFolder,
    required this.onFolderSelected,
    this.coverThumbnailProvider,
  });

  @override
  Widget build(BuildContext context) {
    final NovaPickerTheme theme = context.novaTheme;
    const int columns = 2;
    final double tileWidth = (context.screenWidth - 16 * 2 - 12) / columns;

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      appBar: AppBar(
        backgroundColor: theme.backgroundColor,
        title: Text(
          'Albums',
          style: TextStyle(
            color: theme.textColor,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              color: theme.iconColor, size: 18),
          onPressed: () => context.pop(),
        ),
        elevation: 0,
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 12,
          mainAxisSpacing: 16,
          childAspectRatio: 0.85,
        ),
        itemCount: folders.length,
        itemBuilder: (context, index) {
          final MediaFolder folder = folders[index];
          final bool isActive = folder.id == activeFolder.id;
          return _FolderCard(
            folder: folder,
            isActive: isActive,
            tileWidth: tileWidth,
            theme: theme,
            coverThumbnailProvider: coverThumbnailProvider,
            onTap: () {
              onFolderSelected(folder);
              context.pop();
            },
          );
        },
      ),
    );
  }
}

class _FolderCard extends StatelessWidget {
  final MediaFolder folder;
  final bool isActive;
  final double tileWidth;
  final NovaPickerTheme theme;
  final Future<List<int>?> Function(String assetId, String assetType)?
      coverThumbnailProvider;
  final VoidCallback onTap;

  const _FolderCard({
    required this.folder,
    required this.isActive,
    required this.tileWidth,
    required this.theme,
    required this.coverThumbnailProvider,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Cover image ──────────────────────────────
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(theme.borderRadius / 2),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _CoverImage(
                    folder: folder,
                    theme: theme,
                    provider: coverThumbnailProvider,
                  ),
                  if (isActive)
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: theme.primaryColor,
                          width: 3,
                        ),
                        borderRadius: BorderRadius.circular(
                          theme.borderRadius / 2,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),

          // ── Name ─────────────────────────────────────
          Text(
            folder.name,
            style: TextStyle(
              color: theme.textColor,
              fontSize: 13,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),

          // ── Count ─────────────────────────────────────
          Text(
            folder.formattedAssetCount,
            style: TextStyle(
              color: theme.subTextColor,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverImage extends StatelessWidget {
  final MediaFolder folder;
  final NovaPickerTheme theme;
  final Future<List<int>?> Function(String assetId, String assetType)? provider;

  const _CoverImage({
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
      child: Center(
        child: Icon(Icons.photo_outlined, color: theme.subTextColor, size: 32),
      ),
    );
  }
}
