import 'package:flutter/services.dart';
import '../../core/constants/nova_constants.dart';
import '../../core/errors/nova_exceptions.dart';
import '../../domain/entities/media_asset.dart';
import '../../domain/entities/media_folder.dart';

/// Dart-side client for the `com.novapicker/media` platform channel.
///
/// All method names and argument keys mirror those defined in
/// [NovaPickerPlugin.kt] and [NovaPickerPlugin.swift] exactly.
class MediaChannel {
  static const MethodChannel _channel = MethodChannel('com.novapicker/media');

  // ─────────────────────────────────────────────────────────
  // Permission
  // ─────────────────────────────────────────────────────────

  /// Checks the current media library permission status.
  Future<NovaPermissionStatus> checkPermission({
    required NovaMediaType mediaType,
  }) async {
    try {
      final String result = await _channel.invokeMethod<String>(
            'checkPermission',
            {'mediaType': _mediaTypeString(mediaType)},
          ) ??
          'denied';
      return _parsePermissionStatus(result);
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  /// Requests media library permission from the OS.
  Future<NovaPermissionStatus> requestPermission({
    required NovaMediaType mediaType,
  }) async {
    try {
      final String result = await _channel.invokeMethod<String>(
            'requestPermission',
            {'mediaType': _mediaTypeString(mediaType)},
          ) ??
          'denied';
      return _parsePermissionStatus(result);
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Assets
  // ─────────────────────────────────────────────────────────

  /// Fetches a paginated list of media assets from the platform.
  Future<List<MediaAsset>> fetchAssets({
    String? folderId,
    required NovaMediaType mediaType,
    required bool hdOnly,
    required int page,
    required int pageSize,
  }) async {
    try {
      final List<dynamic>? raw = await _channel.invokeListMethod<dynamic>(
        'fetchAssets',
        {
          'folderId': folderId,
          'mediaType': _mediaTypeString(mediaType),
          'hdOnly': hdOnly,
          'page': page,
          'pageSize': pageSize,
        },
      );

      if (raw == null) return [];

      return raw
          .whereType<Map>()
          .map((m) => MediaAsset.fromMap(Map<String, dynamic>.from(m)))
          .toList();
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  /// Fetches all media folders from the platform.
  Future<List<MediaFolder>> fetchFolders({
    required NovaMediaType mediaType,
  }) async {
    try {
      final List<dynamic>? raw = await _channel.invokeListMethod<dynamic>(
        'fetchFolders',
        {'mediaType': _mediaTypeString(mediaType)},
      );

      if (raw == null) return [];

      return raw
          .whereType<Map>()
          .map((m) => MediaFolder.fromMap(Map<String, dynamic>.from(m)))
          .toList();
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Thumbnails
  // ─────────────────────────────────────────────────────────

  /// Fetches thumbnail bytes for a single asset at exact tile size.
  Future<List<int>?> fetchThumbnail({
    required String assetId,
    required NovaMediaType assetType,
    required int width,
    required int height,
  }) async {
    try {
      final dynamic raw = await _channel.invokeMethod<dynamic>(
        'fetchThumbnail',
        {
          'assetId': assetId,
          'assetType': assetType == NovaMediaType.video ? 'video' : 'image',
          'width': width,
          'height': height,
        },
      );

      if (raw == null) return null;

      if (raw is List) return raw.cast<int>();
      if (raw is Uint8List) return raw.toList();
      return null;
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  /// Fetches evenly-spaced video frame thumbnails for the trimmer.
  Future<List<List<int>>> fetchVideoFrames({
    required String assetId,
    required int frameCount,
    required int width,
    required int height,
  }) async {
    try {
      final List<dynamic>? raw = await _channel.invokeListMethod<dynamic>(
        'fetchVideoFrames',
        {
          'assetId': assetId,
          'frameCount': frameCount,
          'width': width,
          'height': height,
        },
      );

      if (raw == null) return [];

      return raw.map((frame) {
        if (frame is List) return frame.cast<int>();
        if (frame is Uint8List) return frame.toList();
        return <int>[];
      }).toList();
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Video trim
  // ─────────────────────────────────────────────────────────

  /// Trims a video asset and returns the trimmed [MediaAsset].
  Future<MediaAsset> trimVideo({
    required String assetId,
    required String filePath,
    required Duration start,
    required Duration end,
    required String outputPath,
  }) async {
    try {
      final Map<dynamic, dynamic>? raw =
          await _channel.invokeMapMethod<dynamic, dynamic>(
        'trimVideo',
        {
          'assetId': assetId,
          'filePath': filePath,
          'startMs': start.inMilliseconds,
          'endMs': end.inMilliseconds,
          'outputPath': outputPath,
        },
      );

      if (raw == null) {
        throw NovaTrimException(
          assetId: assetId,
          message: 'Trim returned null result',
        );
      }

      return MediaAsset.fromMap(Map<String, dynamic>.from(raw));
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Save to library
  // ─────────────────────────────────────────────────────────

  /// Saves a file to the device media library.
  Future<MediaAsset> saveToLibrary({
    required String filePath,
    required NovaMediaType mediaType,
  }) async {
    try {
      final Map<dynamic, dynamic>? raw =
          await _channel.invokeMapMethod<dynamic, dynamic>(
        'saveToLibrary',
        {
          'filePath': filePath,
          'mediaType': _mediaTypeString(mediaType),
        },
      );

      if (raw == null) {
        throw const NovaMediaException('saveToLibrary returned null result');
      }

      return MediaAsset.fromMap(Map<String, dynamic>.from(raw));
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Cache management
  // ─────────────────────────────────────────────────────────

  /// Evicts the thumbnail cache entry for [assetId].
  Future<void> evictThumbnailCache({required String assetId}) async {
    try {
      await _channel.invokeMethod<void>(
        'evictThumbnailCache',
        {'assetId': assetId},
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  /// Clears the entire thumbnail cache on both platforms.
  Future<void> clearThumbnailCache() async {
    try {
      await _channel.invokeMethod<void>('clearThumbnailCache');
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────────────────

  String _mediaTypeString(NovaMediaType type) {
    return switch (type) {
      NovaMediaType.image => 'image',
      NovaMediaType.video => 'video',
      NovaMediaType.mixed => 'mixed',
    };
  }

  NovaPermissionStatus _parsePermissionStatus(String raw) {
    return switch (raw) {
      'granted' => NovaPermissionStatus.granted,
      'limited' => NovaPermissionStatus.limited,
      'denied' => NovaPermissionStatus.denied,
      'permanentlyDenied' => NovaPermissionStatus.permanentlyDenied,
      'undetermined' => NovaPermissionStatus.undetermined,
      _ => NovaPermissionStatus.denied,
    };
  }

  NovaException _mapPlatformException(PlatformException e) {
    return switch (e.code) {
      'PERMISSION_DENIED' => NovaPermissionException(
          e.message ?? 'Permission denied',
          status: NovaPermissionStatus.denied,
          cause: e,
        ),
      'ASSET_NOT_FOUND' => NovaAssetNotFoundException(
          assetId: e.details?.toString() ?? '',
          message: e.message,
          cause: e,
        ),
      'TRIM_ERROR' => NovaTrimException(
          assetId: '',
          message: e.message,
          cause: e,
        ),
      _ => NovaPlatformException(
          code: e.code,
          message: e.message,
          details: e.details,
          cause: e,
        ),
    };
  }
}
