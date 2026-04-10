import 'package:flutter/foundation.dart';
import '../../core/constants/nova_constants.dart';

/// A media album or folder from the device library.
///
/// On Android this maps to a MediaStore bucket.
/// On iOS this maps to a [PHAssetCollection].
///
/// The [id] is platform-native:
/// — Android: `BUCKET_ID` (as String)
/// — iOS: `PHAssetCollection.localIdentifier`
@immutable
class MediaFolder {
  /// Platform-native unique identifier for this folder.
  final String id;

  /// Display name of the folder (e.g. "Camera", "Screenshots").
  final String name;

  /// Total number of assets in this folder that match the
  /// current [NovaMediaType] filter.
  final int assetCount;

  /// The id of the asset used as the folder cover thumbnail.
  /// Points to the most recent asset in the folder.
  /// `null` if the folder is empty.
  final String? coverAssetId;

  /// The file path of the cover asset for quick thumbnail loading.
  /// `null` if the folder is empty.
  final String? coverAssetPath;

  /// The media type of the cover asset.
  /// `null` if the folder is empty.
  final NovaMediaType? coverAssetType;

  /// Whether this is a virtual "Smart Recents" folder that groups
  /// assets by Today / This Week / This Month rather than by album.
  final bool isSmartRecents;

  /// Whether this is the "All Media" virtual folder that contains
  /// every asset regardless of album.
  final bool isAllMedia;

  const MediaFolder({
    required this.id,
    required this.name,
    required this.assetCount,
    this.coverAssetId,
    this.coverAssetPath,
    this.coverAssetType,
    this.isSmartRecents = false,
    this.isAllMedia = false,
  });

  /// The virtual "Smart Recents" folder shown at the top of the
  /// folder list. Its assets are filtered by recency group in
  /// the gallery controller.
  factory MediaFolder.smartRecents({required int assetCount}) {
    return MediaFolder(
      id: '__nova_smart_recents__',
      name: 'Recents',
      assetCount: assetCount,
      isSmartRecents: true,
    );
  }

  /// The virtual "All Media" folder that contains every asset.
  factory MediaFolder.allMedia({
    required int assetCount,
    String? coverAssetId,
    String? coverAssetPath,
    NovaMediaType? coverAssetType,
  }) {
    return MediaFolder(
      id: '__nova_all_media__',
      name: 'All',
      assetCount: assetCount,
      coverAssetId: coverAssetId,
      coverAssetPath: coverAssetPath,
      coverAssetType: coverAssetType,
      isAllMedia: true,
    );
  }

  /// Constructs a [MediaFolder] from a raw map returned by
  /// the platform channel.
  factory MediaFolder.fromMap(Map<String, dynamic> map) {
    final NovaMediaType? coverType = switch (map['coverAssetType'] as String?) {
      'video' => NovaMediaType.video,
      'image' => NovaMediaType.image,
      _ => null,
    };

    return MediaFolder(
      id: map['id'] as String,
      name: map['name'] as String,
      assetCount: (map['assetCount'] as int?) ?? 0,
      coverAssetId: map['coverAssetId'] as String?,
      coverAssetPath: map['coverAssetPath'] as String?,
      coverAssetType: coverType,
      isSmartRecents: (map['isSmartRecents'] as bool?) ?? false,
      isAllMedia: (map['isAllMedia'] as bool?) ?? false,
    );
  }

  /// Serialises this folder to a raw map (used in tests).
  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'assetCount': assetCount,
        'coverAssetId': coverAssetId,
        'coverAssetPath': coverAssetPath,
        'coverAssetType': switch (coverAssetType) {
          NovaMediaType.video => 'video',
          NovaMediaType.image => 'image',
          _ => null,
        },
        'isSmartRecents': isSmartRecents,
        'isAllMedia': isAllMedia,
      };

  /// Returns a copy of this [MediaFolder] with the given fields replaced.
  MediaFolder copyWith({
    String? id,
    String? name,
    int? assetCount,
    String? coverAssetId,
    String? coverAssetPath,
    NovaMediaType? coverAssetType,
    bool? isSmartRecents,
    bool? isAllMedia,
  }) {
    return MediaFolder(
      id: id ?? this.id,
      name: name ?? this.name,
      assetCount: assetCount ?? this.assetCount,
      coverAssetId: coverAssetId ?? this.coverAssetId,
      coverAssetPath: coverAssetPath ?? this.coverAssetPath,
      coverAssetType: coverAssetType ?? this.coverAssetType,
      isSmartRecents: isSmartRecents ?? this.isSmartRecents,
      isAllMedia: isAllMedia ?? this.isAllMedia,
    );
  }

  /// Whether this folder has a cover thumbnail to display.
  bool get hasCover => coverAssetId != null && coverAssetPath != null;

  /// A formatted asset count string (e.g. `"42 items"` / `"1 item"`).
  String get formattedAssetCount =>
      assetCount == 1 ? '1 item' : '$assetCount items';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MediaFolder && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'MediaFolder('
      'id: $id, '
      'name: $name, '
      'assetCount: $assetCount'
      ')';
}
