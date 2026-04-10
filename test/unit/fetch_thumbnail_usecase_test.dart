import 'package:flutter_test/flutter_test.dart';
import 'package:nova_picker/src/core/constants/nova_constants.dart';
import 'package:nova_picker/src/domain/entities/media_asset.dart';
import 'package:nova_picker/src/domain/entities/media_folder.dart';
import 'package:nova_picker/src/domain/repositories/media_repository.dart';
import 'package:nova_picker/src/domain/usecases/fetch_thumbnail_usecase.dart';

// ─────────────────────────────────────────────────────────────
// Mock repository
// ─────────────────────────────────────────────────────────────

class MockMediaRepository implements MediaRepository {
  // ── Configurable responses ────────────────────────────────
  List<int>? thumbnailResponse;
  Exception? thumbnailException;

  // ── Call tracking ─────────────────────────────────────────
  int fetchThumbnailCallCount = 0;
  String? lastAssetId;
  NovaMediaType? lastAssetType;
  int? lastWidth;
  int? lastHeight;

  @override
  Future<List<int>?> fetchThumbnail({
    required String assetId,
    required NovaMediaType assetType,
    required int width,
    required int height,
  }) async {
    fetchThumbnailCallCount++;
    lastAssetId = assetId;
    lastAssetType = assetType;
    lastWidth = width;
    lastHeight = height;
    if (thumbnailException != null) throw thumbnailException!;
    return thumbnailResponse;
  }

  // ── Unused stubs ──────────────────────────────────────────

  @override
  Future<NovaPermissionStatus> requestPermission(
          {required NovaMediaType mediaType}) async =>
      NovaPermissionStatus.granted;

  @override
  Future<NovaPermissionStatus> checkPermission(
          {required NovaMediaType mediaType}) async =>
      NovaPermissionStatus.granted;

  @override
  Future<List<MediaAsset>> fetchAssets({
    String? folderId,
    required NovaMediaType mediaType,
    required bool hdOnly,
    required int page,
    required int pageSize,
  }) async =>
      [];

  @override
  Future<List<MediaFolder>> fetchFolders(
          {required NovaMediaType mediaType}) async =>
      [];

  @override
  Future<List<List<int>>> fetchVideoFrames({
    required String assetId,
    required int frameCount,
    required int width,
    required int height,
  }) async =>
      [];

  @override
  Future<MediaAsset> trimVideo({
    required String assetId,
    required String filePath,
    required Duration start,
    required Duration end,
    required String outputPath,
  }) async =>
      _dummyAsset();

  @override
  Future<MediaAsset> saveToLibrary({
    required String filePath,
    required NovaMediaType mediaType,
  }) async =>
      _dummyAsset();

  @override
  Future<void> evictThumbnailCache({required String assetId}) async {}

  @override
  Future<void> clearThumbnailCache() async {}

  MediaAsset _dummyAsset() => MediaAsset(
        id: 'dummy',
        type: NovaMediaType.image,
        fileName: 'dummy.jpg',
        filePath: '/dummy.jpg',
        fileSize: 0,
        width: 0,
        height: 0,
        createdAt: DateTime(2024),
        modifiedAt: DateTime(2024),
        albumName: '',
        isHd: false,
        isFromCamera: false,
        mimeType: 'image/jpeg',
        recentsGroup: NovaRecentsGroup.older,
      );
}

// ─────────────────────────────────────────────────────────────
// Tests
// ─────────────────────────────────────────────────────────────

void main() {
  late MockMediaRepository repository;
  late FetchThumbnailUseCase useCase;

  setUp(() {
    repository = MockMediaRepository();
    useCase = FetchThumbnailUseCase(repository);
  });

  group('FetchThumbnailUseCase', () {
    // ── Argument validation ───────────────────────────────

    test('throws ArgumentError when width is 0', () async {
      expect(
        () => useCase.execute(const FetchThumbnailParams(
          assetId: 'abc',
          assetType: NovaMediaType.image,
          width: 0,
          height: 100,
        )),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('throws ArgumentError when height is 0', () async {
      expect(
        () => useCase.execute(const FetchThumbnailParams(
          assetId: 'abc',
          assetType: NovaMediaType.image,
          width: 100,
          height: 0,
        )),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('throws ArgumentError when width is negative', () async {
      expect(
        () => useCase.execute(const FetchThumbnailParams(
          assetId: 'abc',
          assetType: NovaMediaType.image,
          width: -1,
          height: 100,
        )),
        throwsA(isA<ArgumentError>()),
      );
    });

    // ── Delegation ────────────────────────────────────────

    test('delegates to repository with correct params', () async {
      repository.thumbnailResponse = [1, 2, 3];

      await useCase.execute(const FetchThumbnailParams(
        assetId: 'asset_123',
        assetType: NovaMediaType.video,
        width: 256,
        height: 256,
      ));

      expect(repository.fetchThumbnailCallCount, equals(1));
      expect(repository.lastAssetId, equals('asset_123'));
      expect(repository.lastAssetType, equals(NovaMediaType.video));
      expect(repository.lastWidth, equals(256));
      expect(repository.lastHeight, equals(256));
    });

    test('returns bytes from repository on hit', () async {
      repository.thumbnailResponse = [10, 20, 30, 40];

      final List<int>? result = await useCase.execute(
        const FetchThumbnailParams(
          assetId: 'asset_abc',
          assetType: NovaMediaType.image,
          width: 128,
          height: 128,
        ),
      );

      expect(result, equals([10, 20, 30, 40]));
    });

    test('returns null when repository returns null', () async {
      repository.thumbnailResponse = null;

      final List<int>? result = await useCase.execute(
        const FetchThumbnailParams(
          assetId: 'missing_asset',
          assetType: NovaMediaType.image,
          width: 128,
          height: 128,
        ),
      );

      expect(result, isNull);
    });

    test('propagates repository exceptions', () async {
      repository.thumbnailException = Exception('Platform thumbnail error');

      expect(
        () => useCase.execute(const FetchThumbnailParams(
          assetId: 'asset_err',
          assetType: NovaMediaType.image,
          width: 128,
          height: 128,
        )),
        throwsA(isA<Exception>()),
      );
    });

    // ── Cache key ─────────────────────────────────────────

    test('FetchThumbnailParams.cacheKey encodes id and dimensions', () {
      const FetchThumbnailParams params = FetchThumbnailParams(
        assetId: 'abc123',
        assetType: NovaMediaType.image,
        width: 256,
        height: 256,
      );
      expect(params.cacheKey, equals('abc123_256x256'));
    });

    test('different dimensions produce different cache keys', () {
      const FetchThumbnailParams a = FetchThumbnailParams(
        assetId: 'abc',
        assetType: NovaMediaType.image,
        width: 128,
        height: 128,
      );
      const FetchThumbnailParams b = FetchThumbnailParams(
        assetId: 'abc',
        assetType: NovaMediaType.image,
        width: 256,
        height: 256,
      );
      expect(a.cacheKey, isNot(equals(b.cacheKey)));
    });
  });
}
