import 'dart:io';

import 'package:flutter/material.dart';
import '../config/picker_options.dart';
import '../data/datasources/media_channel.dart';
import '../data/cache/disk_cache.dart';
import '../data/cache/lru_memory_cache.dart';
import '../data/repositories/media_repository_impl.dart';
import '../domain/usecases/fetch_folders_usecase.dart';
import '../domain/usecases/fetch_media_usecase.dart';
import '../domain/usecases/fetch_thumbnail_usecase.dart';
import '../domain/entities/media_asset.dart';
import 'controllers/gallery_controller.dart';
import 'gallery/gallery_sheet.dart';
import 'theme/default_theme.dart';
import 'theme/nova_picker_theme.dart';

/// An embeddable Nova Picker widget.
///
/// Renders the full gallery picker inline within your widget tree.
/// For a modal sheet presentation use [NovaPicker.openSheet].
///
/// Example:
/// ```dart
/// NovaPickerWidget(
///   options: PickerOptions(maxCount: 5),
///   onConfirm: (assets) => print(assets),
///   onCancel: () {},
/// )
/// ```
class NovaPickerWidget extends StatefulWidget {
  /// Configuration for the picker behaviour and appearance.
  final PickerOptions options;

  /// Called when the user confirms their selection.
  final void Function(List<MediaAsset> assets) onConfirm;

  /// Called when the user dismisses the picker without selecting.
  final VoidCallback onCancel;

  const NovaPickerWidget({
    super.key,
    required this.options,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  State<NovaPickerWidget> createState() => _NovaPickerWidgetState();
}

class _NovaPickerWidgetState extends State<NovaPickerWidget> {
  // ── Dependencies (wired once in initState) ────────────────
  late final ThumbnailMemoryCache _memoryCache;
  late final ThumbnailDiskCache _diskCache;
  late final MediaChannel _mediaChannel;
  late final MediaRepositoryImpl _mediaRepository;
  late final GalleryController _galleryController;

  @override
  void initState() {
    super.initState();
    _wire();
  }

  void _wire() {
    _memoryCache = ThumbnailMemoryCache();

    // DiskCache requires the app cache directory path.
    // We use a relative path here; in production resolve via
    // path_provider before calling _wire().
    _diskCache = ThumbnailDiskCache(
      appCacheDirectory: Directory.systemTemp,
    );

    _mediaChannel = MediaChannel();

    _mediaRepository = MediaRepositoryImpl(
      channel: _mediaChannel,
      memoryCache: _memoryCache,
      diskCache: _diskCache,
    );

    final FetchMediaUseCase fetchMedia = FetchMediaUseCase(_mediaRepository);
    final FetchFoldersUseCase fetchFolders =
        FetchFoldersUseCase(_mediaRepository);
    final FetchThumbnailUseCase fetchThumbnail =
        FetchThumbnailUseCase(_mediaRepository);

    _galleryController = GalleryController(
      options: widget.options,
      fetchMedia: fetchMedia,
      fetchFolders: fetchFolders,
      fetchThumbnail: fetchThumbnail,
      requestPermission: () => _mediaChannel.requestPermission(
        mediaType: widget.options.mediaType,
      ),
    );
  }

  @override
  void dispose() {
    _galleryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final NovaPickerTheme theme = DefaultTheme.resolve(widget.options);

    return NovaPickerScope(
      theme: theme,
      child: GallerySheet(
        controller: _galleryController,
        options: widget.options,
        onConfirm: widget.onConfirm,
        onCancel: widget.onCancel,
      ),
    );
  }
}
