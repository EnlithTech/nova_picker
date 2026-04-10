import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova_picker/src/core/constants/nova_constants.dart';
import 'package:nova_picker/src/core/utils/file_utils.dart';
import 'package:nova_picker/src/domain/entities/media_asset.dart';

void main() {
  final String sep = Platform.pathSeparator;

  // ── extension ────────────────────────────────────────────

  group('FileUtils.extension', () {
    test('returns lower-case extension with dot', () {
      expect(FileUtils.extension('IMG_0042.JPG'), equals('.jpg'));
    });

    test('returns lower-case for mixed-case extension', () {
      expect(FileUtils.extension('video.MOV'), equals('.mov'));
    });

    test('returns empty string when no extension', () {
      expect(FileUtils.extension('filename'), equals(''));
    });

    test('returns empty string for trailing dot', () {
      expect(FileUtils.extension('filename.'), equals(''));
    });

    test('handles multiple dots — uses last', () {
      expect(FileUtils.extension('my.archive.tar.gz'), equals('.gz'));
    });

    test('handles hidden file with no extension', () {
      expect(FileUtils.extension('.gitignore'), equals('.gitignore'));
    });

    test('handles heic extension', () {
      expect(FileUtils.extension('photo.HEIC'), equals('.heic'));
    });
  });

  // ── stem ─────────────────────────────────────────────────

  group('FileUtils.stem', () {
    test('returns filename without extension', () {
      expect(FileUtils.stem('IMG_0042.jpg'), equals('IMG_0042'));
    });

    test('returns full name when no extension', () {
      expect(FileUtils.stem('filename'), equals('filename'));
    });

    test('handles multiple dots — removes only last extension', () {
      expect(FileUtils.stem('my.archive.tar.gz'), equals('my.archive.tar'));
    });

    test('returns empty string for extension-only name', () {
      expect(FileUtils.stem('.jpg'), equals(''));
    });
  });

  // ── baseName ─────────────────────────────────────────────

  group('FileUtils.baseName', () {
    test('extracts file name from absolute path', () {
      expect(
        FileUtils.baseName('/storage/emulated/0/DCIM/Camera/IMG.jpg'),
        equals('IMG.jpg'),
      );
    });

    test('returns the name unchanged if no separator present', () {
      expect(FileUtils.baseName('IMG.jpg'), equals('IMG.jpg'));
    });

    test('handles path with multiple segments', () {
      expect(
        FileUtils.baseName('${sep}a${sep}b${sep}c.mp4'),
        equals('c.mp4'),
      );
    });
  });

  // ── directoryName ────────────────────────────────────────

  group('FileUtils.directoryName', () {
    test('returns directory portion of path', () {
      expect(
        FileUtils.directoryName('${sep}storage${sep}DCIM${sep}IMG.jpg'),
        equals('${sep}storage${sep}DCIM'),
      );
    });

    test('returns empty string when no separator present', () {
      expect(FileUtils.directoryName('IMG.jpg'), equals(''));
    });
  });

  // ── join ─────────────────────────────────────────────────

  group('FileUtils.join', () {
    test('joins base and path with separator', () {
      expect(
        FileUtils.join('${sep}storage${sep}DCIM', 'nova_photo.jpg'),
        equals('${sep}storage${sep}DCIM${sep}nova_photo.jpg'),
      );
    });

    test('does not double separator when base ends with sep', () {
      expect(
        FileUtils.join('${sep}tmp$sep', 'file.mp4'),
        equals('${sep}tmp${sep}file.mp4'),
      );
    });

    test('does not double separator when path starts with sep', () {
      expect(
        FileUtils.join('${sep}tmp', '${sep}file.mp4'),
        equals('${sep}tmp${sep}file.mp4'),
      );
    });
  });

  // ── mimeTypeForExtension ─────────────────────────────────

  group('FileUtils.mimeTypeForExtension', () {
    test('jpg returns image/jpeg', () {
      expect(FileUtils.mimeTypeForExtension('jpg'), equals('image/jpeg'));
    });

    test('jpeg returns image/jpeg', () {
      expect(FileUtils.mimeTypeForExtension('jpeg'), equals('image/jpeg'));
    });

    test('png returns image/png', () {
      expect(FileUtils.mimeTypeForExtension('png'), equals('image/png'));
    });

    test('heic returns image/heic', () {
      expect(FileUtils.mimeTypeForExtension('heic'), equals('image/heic'));
    });

    test('mp4 returns video/mp4', () {
      expect(FileUtils.mimeTypeForExtension('mp4'), equals('video/mp4'));
    });

    test('mov returns video/quicktime', () {
      expect(
        FileUtils.mimeTypeForExtension('mov'),
        equals('video/quicktime'),
      );
    });

    test('extension with leading dot is handled', () {
      expect(FileUtils.mimeTypeForExtension('.jpg'), equals('image/jpeg'));
    });

    test('upper-case extension is normalised', () {
      expect(FileUtils.mimeTypeForExtension('PNG'), equals('image/png'));
    });

    test('unknown extension returns octet-stream', () {
      expect(
        FileUtils.mimeTypeForExtension('xyz'),
        equals('application/octet-stream'),
      );
    });
  });

  // ── mediaTypeForMime ─────────────────────────────────────

  group('FileUtils.mediaTypeForMime', () {
    test('image/jpeg returns NovaMediaType.image', () {
      expect(
        FileUtils.mediaTypeForMime('image/jpeg'),
        equals(NovaMediaType.image),
      );
    });

    test('image/png returns NovaMediaType.image', () {
      expect(
        FileUtils.mediaTypeForMime('image/png'),
        equals(NovaMediaType.image),
      );
    });

    test('video/mp4 returns NovaMediaType.video', () {
      expect(
        FileUtils.mediaTypeForMime('video/mp4'),
        equals(NovaMediaType.video),
      );
    });

    test('video/quicktime returns NovaMediaType.video', () {
      expect(
        FileUtils.mediaTypeForMime('video/quicktime'),
        equals(NovaMediaType.video),
      );
    });

    test('application/pdf returns null', () {
      expect(FileUtils.mediaTypeForMime('application/pdf'), isNull);
    });

    test('upper-case MIME is normalised', () {
      expect(
        FileUtils.mediaTypeForMime('IMAGE/JPEG'),
        equals(NovaMediaType.image),
      );
    });
  });

  // ── isImageMime / isVideoMime ────────────────────────────

  group('FileUtils.isImageMime / isVideoMime', () {
    test('isImageMime true for image/jpeg', () {
      expect(FileUtils.isImageMime('image/jpeg'), isTrue);
    });

    test('isImageMime false for video/mp4', () {
      expect(FileUtils.isImageMime('video/mp4'), isFalse);
    });

    test('isVideoMime true for video/mp4', () {
      expect(FileUtils.isVideoMime('video/mp4'), isTrue);
    });

    test('isVideoMime false for image/png', () {
      expect(FileUtils.isVideoMime('image/png'), isFalse);
    });
  });

  // ── formatFileSize ───────────────────────────────────────

  group('FileUtils.formatFileSize', () {
    test('bytes below 1 KB', () {
      expect(FileUtils.formatFileSize(512), equals('512 B'));
    });

    test('exactly 1 KB', () {
      expect(FileUtils.formatFileSize(1024), equals('1.0 KB'));
    });

    test('value in KB range', () {
      expect(FileUtils.formatFileSize(2048), equals('2.0 KB'));
    });

    test('value in MB range', () {
      expect(
        FileUtils.formatFileSize(3 * 1024 * 1024),
        equals('3.0 MB'),
      );
    });

    test('value in GB range', () {
      expect(
        FileUtils.formatFileSize(2 * 1024 * 1024 * 1024),
        equals('2.00 GB'),
      );
    });

    test('zero bytes', () {
      expect(FileUtils.formatFileSize(0), equals('0 B'));
    });
  });

  // ── formatDuration ───────────────────────────────────────

  group('FileUtils.formatDuration', () {
    test('formats zero duration as 0:00', () {
      expect(FileUtils.formatDuration(Duration.zero), equals('0:00'));
    });

    test('formats seconds only', () {
      expect(
        FileUtils.formatDuration(const Duration(seconds: 7)),
        equals('0:07'),
      );
    });

    test('formats minutes and seconds', () {
      expect(
        FileUtils.formatDuration(const Duration(seconds: 67)),
        equals('1:07'),
      );
    });

    test('pads seconds with leading zero', () {
      expect(
        FileUtils.formatDuration(const Duration(minutes: 2, seconds: 5)),
        equals('2:05'),
      );
    });
  });

  // ── formatDurationLong ───────────────────────────────────

  group('FileUtils.formatDurationLong', () {
    test('formats zero as 00:00:00', () {
      expect(FileUtils.formatDurationLong(Duration.zero), equals('00:00:00'));
    });

    test('formats hours, minutes, seconds', () {
      expect(
        FileUtils.formatDurationLong(
          const Duration(hours: 1, minutes: 2, seconds: 3),
        ),
        equals('01:02:03'),
      );
    });

    test('pads all components with leading zeros', () {
      expect(
        FileUtils.formatDurationLong(const Duration(seconds: 5)),
        equals('00:00:05'),
      );
    });
  });

  // ── buildTrimOutputPath ──────────────────────────────────

  group('FileUtils.buildTrimOutputPath', () {
    test('generates path in system temp when outputDirectory is null',
        () async {
      final MediaAsset asset = MediaAsset(
        id: 'vid1',
        type: NovaMediaType.video,
        fileName: 'clip.mp4',
        filePath: '/tmp/clip.mp4',
        fileSize: 1024,
        width: 1920,
        height: 1080,
        createdAt: DateTime(2024),
        modifiedAt: DateTime(2024),
        albumName: '',
        isHd: true,
        isFromCamera: false,
        mimeType: 'video/mp4',
        recentsGroup: NovaRecentsGroup.older,
      );

      final String path = await FileUtils.buildTrimOutputPath(
        sourceAsset: asset,
      );

      expect(path, contains('nova_trim_'));
      expect(path, contains('clip'));
      expect(path, endsWith('.mp4'));
    });

    test('uses provided outputDirectory', () async {
      final MediaAsset asset = MediaAsset(
        id: 'vid1',
        type: NovaMediaType.video,
        fileName: 'clip.mp4',
        filePath: '/tmp/clip.mp4',
        fileSize: 1024,
        width: 1920,
        height: 1080,
        createdAt: DateTime(2024),
        modifiedAt: DateTime(2024),
        albumName: '',
        isHd: true,
        isFromCamera: false,
        mimeType: 'video/mp4',
        recentsGroup: NovaRecentsGroup.older,
      );

      final String path = await FileUtils.buildTrimOutputPath(
        sourceAsset: asset,
        outputDirectory: '${sep}custom${sep}dir',
      );

      expect(path, startsWith('${sep}custom${sep}dir'));
    });

    test('two successive calls produce unique paths', () async {
      final MediaAsset asset = MediaAsset(
        id: 'vid1',
        type: NovaMediaType.video,
        fileName: 'clip.mp4',
        filePath: '/tmp/clip.mp4',
        fileSize: 1024,
        width: 1920,
        height: 1080,
        createdAt: DateTime(2024),
        modifiedAt: DateTime(2024),
        albumName: '',
        isHd: true,
        isFromCamera: false,
        mimeType: 'video/mp4',
        recentsGroup: NovaRecentsGroup.older,
      );

      final String path1 = await FileUtils.buildTrimOutputPath(
        sourceAsset: asset,
      );
      await Future<void>.delayed(const Duration(milliseconds: 2));
      final String path2 = await FileUtils.buildTrimOutputPath(
        sourceAsset: asset,
      );

      expect(path1, isNot(equals(path2)));
    });
  });
}
