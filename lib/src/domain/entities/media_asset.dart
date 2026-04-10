import 'package:flutter/foundation.dart';
import '../../core/constants/nova_constants.dart';

/// A single media asset (image or video) from the device library
/// or freshly captured by the camera.
///
/// All fields are immutable. The [id] field is the platform-native
/// asset identifier — on Android this is the MediaStore `_ID`,
/// on iOS this is the `PHAsset.localIdentifier`.
@immutable
class MediaAsset {
  /// Platform-native unique identifier for this asset.
  /// Android: MediaStore `_ID` (as String).
  /// iOS: `PHAsset.localIdentifier`.
  final String id;

  /// The type of this asset — image or video.
  final NovaMediaType type;

  /// The file name including extension (e.g. `IMG_0042.HEIC`).
  final String fileName;

  /// Full absolute path to the file on disk.
  /// On iOS this may be a temporary path — prefer [id] for
  /// long-term references.
  final String filePath;

  /// File size in bytes.
  final int fileSize;

  /// Image or video width in pixels.
  final int width;

  /// Image or video height in pixels.
  final int height;

  /// Duration of the video. `null` for images.
  final Duration? duration;

  /// The date and time this asset was created (capture time).
  final DateTime createdAt;

  /// The date and time this asset was last modified.
  final DateTime modifiedAt;

  /// The name of the album / folder this asset belongs to.
  final String albumName;

  /// Whether this asset meets the HD threshold:
  /// - Images: width or height ≥ 1080px.
  /// - Videos: height ≥ 720px.
  final bool isHd;

  /// Whether this asset was just captured by the Nova camera
  /// in this session (as opposed to being picked from library).
  final bool isFromCamera;

  /// The MIME type string (e.g. `image/jpeg`, `video/mp4`).
  final String mimeType;

  /// The time-based recency group this asset belongs to.
  /// Computed from [createdAt] at construction time.
  final NovaRecentsGroup recentsGroup;

  const MediaAsset({
    required this.id,
    required this.type,
    required this.fileName,
    required this.filePath,
    required this.fileSize,
    required this.width,
    required this.height,
    this.duration,
    required this.createdAt,
    required this.modifiedAt,
    required this.albumName,
    required this.isHd,
    required this.isFromCamera,
    required this.mimeType,
    required this.recentsGroup,
  });

  /// Convenience factory that computes [isHd] and [recentsGroup]
  /// automatically from the provided values.
  factory MediaAsset.create({
    required String id,
    required NovaMediaType type,
    required String fileName,
    required String filePath,
    required int fileSize,
    required int width,
    required int height,
    Duration? duration,
    required DateTime createdAt,
    required DateTime modifiedAt,
    required String albumName,
    required String mimeType,
    bool isFromCamera = false,
  }) {
    final bool isHd = _computeIsHd(type: type, width: width, height: height);
    final NovaRecentsGroup group = _computeRecentsGroup(createdAt);

    return MediaAsset(
      id: id,
      type: type,
      fileName: fileName,
      filePath: filePath,
      fileSize: fileSize,
      width: width,
      height: height,
      duration: duration,
      createdAt: createdAt,
      modifiedAt: modifiedAt,
      albumName: albumName,
      isHd: isHd,
      isFromCamera: isFromCamera,
      mimeType: mimeType,
      recentsGroup: group,
    );
  }

  /// Constructs a [MediaAsset] from a raw map returned by
  /// the platform channel.
  factory MediaAsset.fromMap(Map<String, dynamic> map) {
    final NovaMediaType type =
        map['type'] == 'video' ? NovaMediaType.video : NovaMediaType.image;

    final DateTime createdAt = DateTime.fromMillisecondsSinceEpoch(
      (map['createdAt'] as int),
    );
    final DateTime modifiedAt = DateTime.fromMillisecondsSinceEpoch(
      (map['modifiedAt'] as int),
    );

    final int width = (map['width'] as int?) ?? 0;
    final int height = (map['height'] as int?) ?? 0;

    final Duration? duration = map['durationMs'] != null
        ? Duration(milliseconds: map['durationMs'] as int)
        : null;

    return MediaAsset.create(
      id: map['id'] as String,
      type: type,
      fileName: map['fileName'] as String,
      filePath: map['filePath'] as String,
      fileSize: (map['fileSize'] as int?) ?? 0,
      width: width,
      height: height,
      duration: duration,
      createdAt: createdAt,
      modifiedAt: modifiedAt,
      albumName: (map['albumName'] as String?) ?? '',
      mimeType: (map['mimeType'] as String?) ?? '',
      isFromCamera: (map['isFromCamera'] as bool?) ?? false,
    );
  }

  /// Serialises this asset to a raw map (used in tests and caching).
  Map<String, dynamic> toMap() => {
        'id': id,
        'type': type == NovaMediaType.video ? 'video' : 'image',
        'fileName': fileName,
        'filePath': filePath,
        'fileSize': fileSize,
        'width': width,
        'height': height,
        'durationMs': duration?.inMilliseconds,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'modifiedAt': modifiedAt.millisecondsSinceEpoch,
        'albumName': albumName,
        'mimeType': mimeType,
        'isFromCamera': isFromCamera,
      };

  /// Returns a copy of this [MediaAsset] with the given fields replaced.
  MediaAsset copyWith({
    String? id,
    NovaMediaType? type,
    String? fileName,
    String? filePath,
    int? fileSize,
    int? width,
    int? height,
    Duration? duration,
    DateTime? createdAt,
    DateTime? modifiedAt,
    String? albumName,
    bool? isHd,
    bool? isFromCamera,
    String? mimeType,
    NovaRecentsGroup? recentsGroup,
  }) {
    return MediaAsset(
      id: id ?? this.id,
      type: type ?? this.type,
      fileName: fileName ?? this.fileName,
      filePath: filePath ?? this.filePath,
      fileSize: fileSize ?? this.fileSize,
      width: width ?? this.width,
      height: height ?? this.height,
      duration: duration ?? this.duration,
      createdAt: createdAt ?? this.createdAt,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      albumName: albumName ?? this.albumName,
      isHd: isHd ?? this.isHd,
      isFromCamera: isFromCamera ?? this.isFromCamera,
      mimeType: mimeType ?? this.mimeType,
      recentsGroup: recentsGroup ?? this.recentsGroup,
    );
  }

  // ─── Helpers ───────────────────────────────────────────────

  static bool _computeIsHd({
    required NovaMediaType type,
    required int width,
    required int height,
  }) {
    if (type == NovaMediaType.video) {
      return height >= 720 || width >= 1280;
    }
    return width >= 1080 || height >= 1080;
  }

  static NovaRecentsGroup _computeRecentsGroup(DateTime createdAt) {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime thisWeekStart =
        today.subtract(Duration(days: today.weekday - 1));
    final DateTime thisMonthStart = DateTime(now.year, now.month, 1);

    if (!createdAt.isBefore(today)) {
      return NovaRecentsGroup.today;
    } else if (!createdAt.isBefore(thisWeekStart)) {
      return NovaRecentsGroup.thisWeek;
    } else if (!createdAt.isBefore(thisMonthStart)) {
      return NovaRecentsGroup.thisMonth;
    } else {
      return NovaRecentsGroup.older;
    }
  }

  /// Human-readable file size string (e.g. `3.2 MB`).
  String get formattedFileSize {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) {
      return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    }
    if (fileSize < 1024 * 1024 * 1024) {
      return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(fileSize / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  /// Human-readable video duration string (e.g. `1:23`).
  /// Returns an empty string for images.
  String get formattedDuration {
    if (duration == null) return '';
    final int minutes = duration!.inMinutes;
    final int seconds = duration!.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  /// Aspect ratio as a double (width / height).
  /// Returns `1.0` if height is zero to avoid division by zero.
  double get aspectRatio => height == 0 ? 1.0 : width / height;

  /// Whether this asset is a portrait-oriented image or video.
  bool get isPortrait => height > width;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MediaAsset && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'MediaAsset('
      'id: $id, '
      'type: $type, '
      'fileName: $fileName, '
      'size: $formattedFileSize, '
      'dimensions: ${width}x$height'
      ')';
}
