import 'dart:io';
import '../constants/nova_constants.dart';
import '../../domain/entities/media_asset.dart';

/// Pure static utility functions for file operations used
/// across the nova_picker package.
///
/// No Flutter dependencies — safe to use in pure Dart unit tests.
abstract final class FileUtils {
  FileUtils._();

  // ─── Path helpers ───────────────────────────────────────────

  /// Returns the file extension of [fileName] in lower case,
  /// including the leading dot (e.g. `.jpg`).
  /// Returns an empty string if [fileName] has no extension.
  static String extension(String fileName) {
    final int dotIndex = fileName.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == fileName.length - 1) return '';
    return fileName.substring(dotIndex).toLowerCase();
  }

  /// Returns the file name without its extension.
  /// e.g. `'IMG_0042.HEIC'` → `'IMG_0042'`
  static String stem(String fileName) {
    final int dotIndex = fileName.lastIndexOf('.');
    if (dotIndex == -1) return fileName;
    return fileName.substring(0, dotIndex);
  }

  /// Returns the base name (file name + extension) from a full path.
  /// e.g. `'/storage/IMG_0042.jpg'` → `'IMG_0042.jpg'`
  static String baseName(String filePath) {
    return filePath.split(Platform.pathSeparator).last;
  }

  /// Returns the directory part of a full path.
  /// e.g. `'/storage/emulated/0/DCIM/Camera/IMG.jpg'`
  ///   → `'/storage/emulated/0/DCIM/Camera'`
  static String directoryName(String filePath) {
    final int sepIndex = filePath.lastIndexOf(Platform.pathSeparator);
    if (sepIndex == -1) return '';
    return filePath.substring(0, sepIndex);
  }

  /// Joins path components using the platform path separator.
  static String join(String base, String path) {
    final String cleanBase = base.endsWith(Platform.pathSeparator)
        ? base.substring(0, base.length - 1)
        : base;
    final String cleanPath =
        path.startsWith(Platform.pathSeparator) ? path.substring(1) : path;
    return '$cleanBase${Platform.pathSeparator}$cleanPath';
  }

  // ─── Unique filename generation ─────────────────────────────

  /// Generates a unique file name for a trimmed video output.
  ///
  /// Format: `nova_trim_{assetId_stem}_{timestamp}.{ext}`
  ///
  /// Uses [outputDirectory] if provided, otherwise falls back to
  /// the system temporary directory.
  static Future<String> buildTrimOutputPath({
    required MediaAsset sourceAsset,
    String? outputDirectory,
  }) async {
    final String dir = outputDirectory ?? Directory.systemTemp.path;
    final String ext = extension(sourceAsset.fileName).isNotEmpty
        ? extension(sourceAsset.fileName)
        : '.mp4';
    final String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    final String safeStem =
        stem(sourceAsset.fileName).replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');
    final String fileName = 'nova_trim_${safeStem}_$timestamp$ext';
    return join(dir, fileName);
  }

  /// Generates a unique file name for a captured photo.
  ///
  /// Format: `nova_photo_{timestamp}.jpg`
  static Future<String> buildPhotoCaptureOutputPath({
    String? outputDirectory,
  }) async {
    final String dir = outputDirectory ?? Directory.systemTemp.path;
    final String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    final String fileName = 'nova_photo_$timestamp.jpg';
    return join(dir, fileName);
  }

  /// Generates a unique file name for a recorded video.
  ///
  /// Format: `nova_video_{timestamp}.mp4`
  static Future<String> buildVideoRecordingOutputPath({
    String? outputDirectory,
  }) async {
    final String dir = outputDirectory ?? Directory.systemTemp.path;
    final String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    final String fileName = 'nova_video_$timestamp.mp4';
    return join(dir, fileName);
  }

  /// Generates a unique file name for an edited image.
  ///
  /// Format: `nova_edit_{timestamp}.jpg`
  static Future<String> buildEditOutputPath({
    String? outputDirectory,
    String ext = '.jpg',
  }) async {
    final String dir = outputDirectory ?? Directory.systemTemp.path;
    final String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    final String fileName = 'nova_edit_$timestamp$ext';
    return join(dir, fileName);
  }

  // ─── MIME type helpers ──────────────────────────────────────

  /// Returns the MIME type string for the given file [extension].
  ///
  /// [ext] may include or omit the leading dot.
  /// Returns `'application/octet-stream'` for unknown extensions.
  static String mimeTypeForExtension(String ext) {
    final String clean = ext.startsWith('.')
        ? ext.substring(1).toLowerCase()
        : ext.toLowerCase();
    return _mimeTypes[clean] ?? 'application/octet-stream';
  }

  /// Returns the [NovaMediaType] for a given MIME type string.
  /// Returns `null` if the MIME type is neither image nor video.
  static NovaMediaType? mediaTypeForMime(String mimeType) {
    final String lower = mimeType.toLowerCase();
    if (lower.startsWith('image/')) return NovaMediaType.image;
    if (lower.startsWith('video/')) return NovaMediaType.video;
    return null;
  }

  /// Returns `true` if [mimeType] represents an image.
  static bool isImageMime(String mimeType) =>
      mimeType.toLowerCase().startsWith('image/');

  /// Returns `true` if [mimeType] represents a video.
  static bool isVideoMime(String mimeType) =>
      mimeType.toLowerCase().startsWith('video/');

  // ─── File size helpers ──────────────────────────────────────

  /// Returns a human-readable file size string for [bytes].
  /// e.g. `3355443` → `'3.2 MB'`
  static String formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  // ─── Duration helpers ───────────────────────────────────────

  /// Formats a [Duration] as `M:SS` (e.g. `'1:07'`).
  static String formatDuration(Duration duration) {
    final int minutes = duration.inMinutes;
    final int seconds = duration.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  /// Formats a [Duration] as `HH:MM:SS` (e.g. `'00:01:07'`).
  static String formatDurationLong(Duration duration) {
    final int hours = duration.inHours;
    final int minutes = duration.inMinutes % 60;
    final int seconds = duration.inSeconds % 60;
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  // ─── MIME type table ────────────────────────────────────────

  static const Map<String, String> _mimeTypes = {
    // Images
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'gif': 'image/gif',
    'webp': 'image/webp',
    'heic': 'image/heic',
    'heif': 'image/heif',
    'bmp': 'image/bmp',
    'tiff': 'image/tiff',
    'tif': 'image/tiff',
    'svg': 'image/svg+xml',
    // Videos
    'mp4': 'video/mp4',
    'mov': 'video/quicktime',
    'avi': 'video/x-msvideo',
    'mkv': 'video/x-matroska',
    'webm': 'video/webm',
    'm4v': 'video/x-m4v',
    '3gp': 'video/3gpp',
    'wmv': 'video/x-ms-wmv',
    'flv': 'video/x-flv',
    'ts': 'video/mp2t',
  };
}
