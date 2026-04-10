import 'package:flutter_test/flutter_test.dart';
import 'package:nova_picker/src/core/constants/nova_constants.dart';
import 'package:nova_picker/src/core/errors/nova_exceptions.dart';
import 'package:nova_picker/src/domain/entities/media_asset.dart';
import 'package:nova_picker/src/domain/entities/media_folder.dart';
import 'package:nova_picker/src/domain/repositories/media_repository.dart';
import 'package:nova_picker/src/domain/usecases/fetch_media_usecase.dart';

// ─────────────────────────────────────────────────────────────
// Mock
// ─────────────────────────────────────────────────────────────

class MockMediaRepository implements MediaRepository {
  List<MediaAsset> response = [];
  Exception? error;
  int callCount = 0;
  String? lastFolderId;
  NovaMediaType? lastMediaType;
  bool? lastHdOnly;
  int? lastPage;
  int? lastPageSize;

  // ── fetchAssets (the method under test) ─────────────────

  @override
  Future<List<MediaAsset>> fetchAssets({
    String? folderId,
    required NovaMediaType mediaType,
    required bool hdOnly,
    required int page,
    required int pageSize,
  }) async {
    callCount++;
    lastFolderId = folderId;
    lastMediaType = mediaType;
    lastHdOnly = hdOnly;
    lastPage = page;
    lastPageSize = pageSize;
    if (error != null) throw error!;
    return response;
  }

  // ── Stubs ────────────────────────────────────────────────

  @override
  Future<NovaPermissionStatus> checkPermission({
    required NovaMediaType mediaType,
  }) async =>
      NovaPermissionStatus.granted;

  @override
  Future<NovaPermissionStatus> requestPermission({
    required NovaMediaType mediaType,
  }) async =>
      NovaPermissionStatus.granted;

  @override
  Future<List<MediaFolder>> fetchFolders({
    required NovaMediaType mediaType,
  }) =>
      throw UnimplementedError();

  @override
  Future<List<int>?> fetchThumbnail({
    required String assetId,
    required NovaMediaType assetType,
    required int width,
    required int height,
  }) =>
      throw UnimplementedError();

  @override
  Future<List<List<int>>> fetchVideoFrames({
    required String assetId,
    required int frameCount,
    required int width,
    required int height,
  }) =>
      throw UnimplementedError();

  @override
  Future<MediaAsset> trimVideo({
    required String assetId,
    required String filePath,
    required Duration start,
    required Duration end,
    required String outputPath,
  }) =>
      throw UnimplementedError();

  @override
  Future<MediaAsset> saveToLibrary({
    required String filePath,
    required NovaMediaType mediaType,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> evictThumbnailCache({required String assetId}) async {}

  @override
  Future<void> clearThumbnailCache() async {}
}

// ─────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────

MediaAsset _asset(String id) => MediaAsset(
      id: id,
      type: NovaMediaType.image,
      fileName: '$id.jpg',
      filePath: '/$id.jpg',
      fileSize: 2048,
      width: 1920,
      height: 1080,
      createdAt: DateTime(2024),
      modifiedAt: DateTime(2024),
      albumName: 'Camera',
      isHd: true,
      isFromCamera: false,
      mimeType: 'image/jpeg',
      recentsGroup: NovaRecentsGroup.older,
    );

// ─────────────────────────────────────────────────────────────
// Tests
// ─────────────────────────────────────────────────────────────

void main() {
  late MockMediaRepository repository;
  late FetchMediaUseCase useCase;

  setUp(() {
    repository = MockMediaRepository();
    useCase = FetchMediaUseCase(repository);
  });

  // ── Delegation ───────────────────────────────────────────

  group('FetchMediaUseCase — delegation', () {
    test('calls repository exactly once', () async {
      repository.response = [_asset('a1')];

      await useCase.execute(
        const FetchMediaParams(
          mediaType: NovaMediaType.image,
          page: 0,
          pageSize: 30,
        ),
      );

      expect(repository.callCount, equals(1));
    });

    test('returns assets from repository', () async {
      repository.response = [_asset('a1'), _asset('a2'), _asset('a3')];

      final List<MediaAsset> result = await useCase.execute(
        const FetchMediaParams(
          mediaType: NovaMediaType.image,
          page: 0,
          pageSize: 30,
        ),
      );

      expect(result.length, equals(3));
      expect(result.map((a) => a.id), containsAll(['a1', 'a2', 'a3']));
    });

    test('returns empty list when repository returns empty', () async {
      repository.response = [];

      final List<MediaAsset> result = await useCase.execute(
        const FetchMediaParams(
          mediaType: NovaMediaType.image,
          page: 0,
          pageSize: 30,
        ),
      );

      expect(result, isEmpty);
    });
  });

  // ── Params forwarding ────────────────────────────────────

  group('FetchMediaUseCase — params forwarding', () {
    test('forwards mediaType to repository', () async {
      repository.response = [];

      await useCase.execute(
        const FetchMediaParams(
          mediaType: NovaMediaType.video,
          page: 0,
          pageSize: 30,
        ),
      );

      expect(repository.lastMediaType, equals(NovaMediaType.video));
    });

    test('forwards folderId to repository', () async {
      repository.response = [];

      await useCase.execute(
        const FetchMediaParams(
          folderId: 'folder_123',
          mediaType: NovaMediaType.image,
          page: 0,
          pageSize: 30,
        ),
      );

      expect(repository.lastFolderId, equals('folder_123'));
    });

    test('forwards null folderId to repository', () async {
      repository.response = [];

      await useCase.execute(
        const FetchMediaParams(
          mediaType: NovaMediaType.image,
          page: 0,
          pageSize: 30,
        ),
      );

      expect(repository.lastFolderId, isNull);
    });

    test('forwards hdOnly flag when true', () async {
      repository.response = [];

      await useCase.execute(
        const FetchMediaParams(
          mediaType: NovaMediaType.image,
          hdOnly: true,
          page: 0,
          pageSize: 30,
        ),
      );

      expect(repository.lastHdOnly, isTrue);
    });

    test('hdOnly defaults to false', () async {
      repository.response = [];

      await useCase.execute(
        const FetchMediaParams(
          mediaType: NovaMediaType.image,
          page: 0,
          pageSize: 30,
        ),
      );

      expect(repository.lastHdOnly, isFalse);
    });

    test('forwards page number to repository', () async {
      repository.response = [];

      await useCase.execute(
        const FetchMediaParams(
          mediaType: NovaMediaType.image,
          page: 3,
          pageSize: 30,
        ),
      );

      expect(repository.lastPage, equals(3));
    });

    test('forwards pageSize to repository', () async {
      repository.response = [];

      await useCase.execute(
        const FetchMediaParams(
          mediaType: NovaMediaType.image,
          page: 0,
          pageSize: 50,
        ),
      );

      expect(repository.lastPageSize, equals(50));
    });
  });

  // ── Validation ───────────────────────────────────────────

  group('FetchMediaUseCase — validation', () {
    test('throws ArgumentError for negative page', () async {
      await expectLater(
        () => useCase.execute(
          const FetchMediaParams(
            mediaType: NovaMediaType.image,
            page: -1,
            pageSize: 30,
          ),
        ),
        throwsArgumentError,
      );
      expect(repository.callCount, equals(0));
    });

    test('throws ArgumentError for pageSize below 1', () async {
      await expectLater(
        () => useCase.execute(
          const FetchMediaParams(
            mediaType: NovaMediaType.image,
            page: 0,
            pageSize: 0,
          ),
        ),
        throwsArgumentError,
      );
      expect(repository.callCount, equals(0));
    });

    test('throws ArgumentError for pageSize above 200', () async {
      await expectLater(
        () => useCase.execute(
          const FetchMediaParams(
            mediaType: NovaMediaType.image,
            page: 0,
            pageSize: 201,
          ),
        ),
        throwsArgumentError,
      );
      expect(repository.callCount, equals(0));
    });
  });

  // ── Pagination ───────────────────────────────────────────

  group('FetchMediaUseCase — pagination', () {
    test('page 0 returns first batch', () async {
      repository.response = List.generate(30, (i) => _asset('p0_$i'));

      final List<MediaAsset> result = await useCase.execute(
        const FetchMediaParams(
          mediaType: NovaMediaType.image,
          page: 0,
          pageSize: 30,
        ),
      );

      expect(result.length, equals(30));
      expect(result.first.id, equals('p0_0'));
    });

    test('page 1 forwards correct page to repository', () async {
      repository.response = List.generate(30, (i) => _asset('p1_$i'));

      await useCase.execute(
        const FetchMediaParams(
          mediaType: NovaMediaType.image,
          page: 1,
          pageSize: 30,
        ),
      );

      expect(repository.lastPage, equals(1));
    });

    test('partial page signals end of results', () async {
      repository.response = List.generate(7, (i) => _asset('last_$i'));

      final List<MediaAsset> result = await useCase.execute(
        const FetchMediaParams(
          mediaType: NovaMediaType.image,
          page: 2,
          pageSize: 30,
        ),
      );

      expect(result.length, equals(7));
      expect(result.length < 30, isTrue);
    });
  });

  // ── Media type filtering ─────────────────────────────────

  group('FetchMediaUseCase — media type', () {
    for (final type in NovaMediaType.values) {
      test('$type is forwarded correctly', () async {
        repository.response = [];

        await useCase.execute(
          FetchMediaParams(
            mediaType: type,
            page: 0,
            pageSize: 30,
          ),
        );

        expect(repository.lastMediaType, equals(type));
      });
    }
  });

  // ── Error propagation ────────────────────────────────────

  group('FetchMediaUseCase — error propagation', () {
    test('propagates NovaMediaException', () async {
      repository.error = const NovaMediaException('fetch failed');

      await expectLater(
        () => useCase.execute(
          const FetchMediaParams(
            mediaType: NovaMediaType.image,
            page: 0,
            pageSize: 30,
          ),
        ),
        throwsA(isA<NovaMediaException>()),
      );
    });

    test('propagates unexpected exceptions', () async {
      repository.error = Exception('unexpected');

      await expectLater(
        () => useCase.execute(
          const FetchMediaParams(
            mediaType: NovaMediaType.image,
            page: 0,
            pageSize: 30,
          ),
        ),
        throwsA(isA<Exception>()),
      );
    });
  });
}
