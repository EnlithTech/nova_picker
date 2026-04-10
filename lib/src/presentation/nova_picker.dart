import 'dart:io';
import 'package:flutter/material.dart';
import '../config/picker_options.dart';
import '../data/cache/disk_cache.dart';
import '../data/cache/lru_memory_cache.dart';
import '../data/datasources/camera_channel.dart';
import '../data/datasources/media_channel.dart';
import '../data/repositories/camera_repository_impl.dart';
import '../data/repositories/media_repository_impl.dart';
import '../domain/entities/media_asset.dart';
import '../domain/usecases/fetch_folders_usecase.dart';
import '../domain/usecases/fetch_media_usecase.dart';
import '../domain/usecases/fetch_thumbnail_usecase.dart';
import '../domain/usecases/trim_video_usecase.dart';
import '../config/camera_options.dart';
import '../config/edit_options.dart';
import 'controllers/camera_controller.dart' show CameraController;
import 'controllers/editor_controller.dart' show EditorController;
import 'controllers/gallery_controller.dart';
import 'camera/camera_screen.dart';
import 'editor/image_editor_screen.dart';
import 'editor/video_editor_screen.dart';
import 'gallery/gallery_sheet.dart';
import 'theme/default_theme.dart';
import 'theme/nova_picker_theme.dart';

/// The primary entry point for Nova Picker.
///
/// All methods are static — no instantiation required.
///
/// ## Gallery sheet
/// ```dart
/// final assets = await NovaPicker.openSheet(
///   context,
///   options: const PickerOptions(maxCount: 5),
/// );
/// ```
///
/// ## Camera
/// ```dart
/// final asset = await NovaPicker.openCamera(context);
/// ```
///
/// ## Editor
/// ```dart
/// final edited = await NovaPicker.openEditor(
///   context,
///   asset: myAsset,
///   imageBytes: bytes,
/// );
/// ```
abstract final class NovaPicker {
  NovaPicker._();

  // ─────────────────────────────────────────────────────────
  // Gallery sheet
  // ─────────────────────────────────────────────────────────

  /// Opens the Nova Picker gallery as a modal bottom sheet.
  ///
  /// Returns the confirmed [List<MediaAsset>] or `null` if the
  /// user dismissed the sheet without selecting.
  static Future<List<MediaAsset>?> openSheet(
    BuildContext context, {
    PickerOptions options = const PickerOptions(),
  }) async {
    final NovaPickerTheme theme = DefaultTheme.resolve(options);

    // Wire dependencies
    final ThumbnailMemoryCache memoryCache = ThumbnailMemoryCache();
    final ThumbnailDiskCache diskCache = ThumbnailDiskCache(
      appCacheDirectory: Directory.systemTemp,
    );
    final MediaChannel mediaChannel = MediaChannel();
    final MediaRepositoryImpl mediaRepository = MediaRepositoryImpl(
      channel: mediaChannel,
      memoryCache: memoryCache,
      diskCache: diskCache,
    );

    final GalleryController galleryController = GalleryController(
      options: options,
      fetchMedia: FetchMediaUseCase(mediaRepository),
      fetchFolders: FetchFoldersUseCase(mediaRepository),
      fetchThumbnail: FetchThumbnailUseCase(mediaRepository),
      requestPermission: () => mediaChannel.requestPermission(
        mediaType: options.mediaType,
      ),
    );

    List<MediaAsset>? result;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      builder: (sheetContext) {
        return NovaPickerScope(
          theme: theme,
          child: GallerySheet(
            controller: galleryController,
            options: options,
            onConfirm: (assets) {
              result = assets;
              Navigator.of(sheetContext).pop();
            },
            onCancel: () => Navigator.of(sheetContext).pop(),
          ),
        );
      },
    );

    galleryController.dispose();
    return result;
  }

  // ─────────────────────────────────────────────────────────
  // Camera
  // ─────────────────────────────────────────────────────────

  /// Opens the Nova camera screen as a full-screen route.
  ///
  /// Returns the captured [MediaAsset] or `null` if the user
  /// closed the camera without capturing.
  static Future<MediaAsset?> openCamera(
    BuildContext context, {
    CameraOptions options = const CameraOptions(),
    NovaPickerTheme? theme,
  }) async {
    final NovaPickerTheme resolvedTheme = DefaultTheme.resolveOrDefault(theme);

    // Wire camera dependencies
    final ThumbnailMemoryCache memoryCache = ThumbnailMemoryCache();
    final ThumbnailDiskCache diskCache = ThumbnailDiskCache(
      appCacheDirectory: Directory.systemTemp,
    );
    final MediaChannel mediaChannel = MediaChannel();
    final CameraChannel cameraChannel = CameraChannel();
    final MediaRepositoryImpl mediaRepository = MediaRepositoryImpl(
      channel: mediaChannel,
      memoryCache: memoryCache,
      diskCache: diskCache,
    );
    final CameraRepositoryImpl cameraRepository = CameraRepositoryImpl(
      channel: cameraChannel,
    );

    final CameraController cameraController = CameraController(
      repository: cameraRepository,
      options: options,
    );

    MediaAsset? result;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => NovaPickerScope(
          theme: resolvedTheme,
          child: CameraScreen(
            controller: cameraController,
            options: options,
            onCapture: (asset) {
              result = asset;
              Navigator.of(context).pop();
            },
            onClose: () => Navigator.of(context).pop(),
            fetchMedia: FetchMediaUseCase(mediaRepository),
            thumbnailProvider: ({
              required MediaAsset asset,
              required int width,
              required int height,
            }) =>
                FetchThumbnailUseCase(mediaRepository).execute(
              FetchThumbnailParams(
                assetId: asset.id,
                assetType: asset.type,
                width: width,
                height: height,
              ),
            ),
          ),
        ),
      ),
    );

    await cameraController.dispose();
    return result;
  }

  // ─────────────────────────────────────────────────────────
  // Editor
  // ─────────────────────────────────────────────────────────

  /// Opens the image editor for [asset].
  ///
  /// [imageBytes] must be the raw JPEG/PNG bytes of the image.
  /// Returns the edited [MediaAsset] or `null` if cancelled.
  static Future<MediaAsset?> openImageEditor(
    BuildContext context, {
    required MediaAsset asset,
    required List<int> imageBytes,
    EditOptions options = const EditOptions(),
    NovaPickerTheme? theme,
  }) async {
    final NovaPickerTheme resolvedTheme = DefaultTheme.resolveOrDefault(theme);

    final MediaChannel mediaChannel = MediaChannel();
    final TrimVideoUseCase trimVideo = TrimVideoUseCase(MediaRepositoryImpl(
      channel: mediaChannel,
      memoryCache: ThumbnailMemoryCache(),
      diskCache: ThumbnailDiskCache(
        appCacheDirectory: Directory.systemTemp,
      ),
    ));

    final EditorController editorController = EditorController(
      options: options,
      trimVideoUseCase: trimVideo,
    );

    MediaAsset? result;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => NovaPickerScope(
          theme: resolvedTheme,
          child: ImageEditorScreen(
            asset: asset,
            imageBytes: imageBytes,
            controller: editorController,
            onConfirm: () {
              result = asset;
              Navigator.of(context).pop();
            },
            onCancel: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    );

    editorController.dispose();
    return result;
  }

  /// Opens the video editor for [asset].
  ///
  /// [frames] is the pre-fetched list of frame thumbnail bytes
  /// for the trimmer strip. Returns the exported [MediaAsset]
  /// or `null` if cancelled.
  static Future<MediaAsset?> openVideoEditor(
    BuildContext context, {
    required MediaAsset asset,
    required List<List<int>> frames,
    EditOptions options = const EditOptions(),
    NovaPickerTheme? theme,
  }) async {
    final NovaPickerTheme resolvedTheme = DefaultTheme.resolveOrDefault(theme);

    final MediaChannel mediaChannel = MediaChannel();
    final TrimVideoUseCase trimVideo = TrimVideoUseCase(MediaRepositoryImpl(
      channel: mediaChannel,
      memoryCache: ThumbnailMemoryCache(),
      diskCache: ThumbnailDiskCache(
        appCacheDirectory: Directory.systemTemp,
      ),
    ));

    final EditorController editorController = EditorController(
      options: options,
      trimVideoUseCase: trimVideo,
    );

    MediaAsset? result;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => NovaPickerScope(
          theme: resolvedTheme,
          child: VideoEditorScreen(
            asset: asset,
            controller: editorController,
            frames: frames,
            onConfirm: (exported) {
              result = exported;
              Navigator.of(context).pop();
            },
            onCancel: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    );

    editorController.dispose();
    return result;
  }
}
