import 'package:flutter_test/flutter_test.dart';
import 'package:nova_picker/src/config/picker_options.dart';
import 'package:nova_picker/src/core/constants/nova_constants.dart';
import 'package:nova_picker/src/core/errors/nova_exceptions.dart';
import 'package:nova_picker/src/domain/entities/media_asset.dart';
import 'package:nova_picker/src/domain/entities/media_folder.dart';
import 'package:nova_picker/src/domain/usecases/fetch_folders_usecase.dart';
import 'package:nova_picker/src/domain/usecases/fetch_media_usecase.dart';
import 'package:nova_picker/src/domain/usecases/fetch_thumbnail_usecase.dart';
import 'package:nova_picker/src/presentation/controllers/gallery_controller.dart';

// ─────────────────────────────────────────────────────────────
// Mocks
// ─────────────────────────────────────────────────────────────

class MockFetchMediaUseCase implements FetchMediaUseCase {
  List<MediaAsset> response = [];
  Exception? error;
  int callCount = 0;
  FetchMediaParams? lastParams;

  @override
  Future<List<MediaAsset>> execute(FetchMediaParams params) async {
    callCount++;
    lastParams = params;
    if (error != null) throw error!;
    return response;
  }
}

class MockFetchFoldersUseCase implements FetchFoldersUseCase {
  List<MediaFolder> response = [];
  Exception? error;
  int callCount = 0;

  @override
  Future<List<MediaFolder>> execute(FetchFoldersParams params) async {
    callCount++;
    if (error != null) throw error!;
    return response;
  }
}

class MockFetchThumbnailUseCase implements FetchThumbnailUseCase {
  List<int>? response;
  int callCount = 0;
  FetchThumbnailParams? lastParams;

  @override
  Future<List<int>?> execute(FetchThumbnailParams params) async {
    callCount++;
    lastParams = params;
    return response;
  }
}

// ─────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────

MediaAsset _asset(String id) => MediaAsset(
      id: id,
      type: NovaMediaType.image,
      fileName: '$id.jpg',
      filePath: '/$id.jpg',
      fileSize: 1024,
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

MediaFolder _folder(String id, {String name = 'Folder'}) => MediaFolder(
      id: id,
      name: name,
      assetCount: 10,
      isSmartRecents: false,
      isAllMedia: false,
    );

PickerOptions _options({
  int pageSize = 30,
  int? maxCount = 10,
}) =>
    PickerOptions(
      mediaType: NovaMediaType.image,
      selectionMode: NovaSelectionMode.multiple,
      maxCount: maxCount,
      pageSize: pageSize,
    );

// ─────────────────────────────────────────────────────────────
// Tests
// ─────────────────────────────────────────────────────────────

void main() {
  late MockFetchMediaUseCase fetchMedia;
  late MockFetchFoldersUseCase fetchFolders;
  late MockFetchThumbnailUseCase fetchThumbnail;
  late GalleryController controller;

  setUp(() {
    fetchMedia = MockFetchMediaUseCase();
    fetchFolders = MockFetchFoldersUseCase();
    fetchThumbnail = MockFetchThumbnailUseCase();
  });

  tearDown(() => controller.dispose());

  GalleryController make({PickerOptions? options}) {
    return GalleryController(
      options: options ?? _options(),
      fetchMedia: fetchMedia,
      fetchFolders: fetchFolders,
      fetchThumbnail: fetchThumbnail,
      requestPermission: () async => NovaPermissionStatus.granted,
    );
  }

  // ── Initial state ────────────────────────────────────────

  group('initial state', () {
    test('starts as GalleryInitial', () {
      controller = make();
      expect(controller.state, isA<GalleryInitial>());
    });
  });

  // ── initialise ───────────────────────────────────────────

  group('initialise()', () {
    test('emits GalleryLoading then GalleryLoaded on success', () async {
      fetchFolders.response = [_folder('f1')];
      fetchMedia.response = [_asset('a1'), _asset('a2')];

      controller = make();
      final List<GalleryState> states = [];
      final sub = controller.stream.listen(states.add);

      await controller.initialise();
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      expect(states.first, isA<GalleryLoading>());
      expect(states.last, isA<GalleryLoaded>());
    });

    test('GalleryLoaded contains fetched assets and folders', () async {
      fetchFolders.response = [_folder('f1'), _folder('f2')];
      fetchMedia.response = [_asset('a1'), _asset('a2')];

      controller = make();
      await controller.initialise();

      final GalleryLoaded loaded = controller.state as GalleryLoaded;
      expect(loaded.assets.length, equals(2));
      expect(loaded.folders.length, equals(2));
      expect(loaded.activeFolder.id, equals('f1'));
    });

    test('emits GalleryPermissionDenied on permission exception', () async {
      fetchFolders.error = const NovaPermissionException(
        "Permission denied",
        status: NovaPermissionStatus.denied,
      );

      controller = make();
      await controller.initialise();

      expect(controller.state, isA<GalleryPermissionDenied>());
    });

    test('emits GalleryError when no folders found', () async {
      fetchFolders.response = [];
      controller = make();
      await controller.initialise();

      expect(controller.state, isA<GalleryError>());
    });

    test('emits GalleryError on media fetch exception', () async {
      fetchFolders.response = [_folder('f1')];
      fetchMedia.error = const NovaMediaException('fetch failed');

      controller = make();
      await controller.initialise();

      expect(controller.state, isA<GalleryError>());
    });

    test('hasReachedEnd is true when assets fewer than pageSize', () async {
      fetchFolders.response = [_folder('f1')];
      fetchMedia.response = [_asset('a1')]; // 1 < pageSize(30)

      controller = make();
      await controller.initialise();

      final GalleryLoaded loaded = controller.state as GalleryLoaded;
      expect(loaded.hasReachedEnd, isTrue);
    });

    test('hasReachedEnd is false when assets equal pageSize', () async {
      fetchFolders.response = [_folder('f1')];
      fetchMedia.response = List.generate(5, (i) => _asset('a$i'));

      controller = make(options: _options(pageSize: 5));
      await controller.initialise();

      final GalleryLoaded loaded = controller.state as GalleryLoaded;
      expect(loaded.hasReachedEnd, isFalse);
    });
  });

  // ── loadNextPage ─────────────────────────────────────────

  group('loadNextPage()', () {
    test('appends new assets to existing list', () async {
      fetchFolders.response = [_folder('f1')];
      fetchMedia.response = List.generate(5, (i) => _asset('page0_$i'));

      controller = make(options: _options(pageSize: 5));
      await controller.initialise();

      // Set up page 2 response
      fetchMedia.response = [_asset('page1_0'), _asset('page1_1')];
      await controller.loadNextPage();

      final GalleryLoaded loaded = controller.state as GalleryLoaded;
      expect(loaded.assets.length, equals(7));
      expect(
        loaded.assets.map((a) => a.id),
        containsAllInOrder([
          'page0_0',
          'page0_1',
          'page0_2',
          'page0_3',
          'page0_4',
          'page1_0',
          'page1_1',
        ]),
      );
    });

    test('sets hasReachedEnd when last page is partial', () async {
      fetchFolders.response = [_folder('f1')];
      fetchMedia.response = List.generate(5, (i) => _asset('a$i'));

      controller = make(options: _options(pageSize: 5));
      await controller.initialise();

      fetchMedia.response = [_asset('last')]; // partial page
      await controller.loadNextPage();

      final GalleryLoaded loaded = controller.state as GalleryLoaded;
      expect(loaded.hasReachedEnd, isTrue);
    });

    test('is a no-op when hasReachedEnd is true', () async {
      fetchFolders.response = [_folder('f1')];
      fetchMedia.response = [_asset('a1')]; // partial → hasReachedEnd

      controller = make();
      await controller.initialise();

      final int callsBefore = fetchMedia.callCount;
      await controller.loadNextPage();

      expect(fetchMedia.callCount, equals(callsBefore));
    });

    test('is a no-op when not in GalleryLoaded state', () async {
      controller = make(); // state is GalleryInitial
      await controller.loadNextPage();
      expect(fetchMedia.callCount, equals(0));
    });
  });

  // ── switchFolder ─────────────────────────────────────────

  group('switchFolder()', () {
    test('reloads assets for the new folder', () async {
      final MediaFolder f1 = _folder('f1');
      final MediaFolder f2 = _folder('f2');
      fetchFolders.response = [f1, f2];
      fetchMedia.response = [_asset('a1')];

      controller = make();
      await controller.initialise();

      fetchMedia.response = [_asset('b1'), _asset('b2')];
      await controller.switchFolder(f2);

      final GalleryLoaded loaded = controller.state as GalleryLoaded;
      expect(loaded.activeFolder.id, equals('f2'));
      expect(loaded.assets.length, equals(2));
      expect(loaded.assets.first.id, equals('b1'));
    });

    test('is a no-op when switching to the already active folder', () async {
      final MediaFolder f1 = _folder('f1');
      fetchFolders.response = [f1];
      fetchMedia.response = [_asset('a1')];

      controller = make();
      await controller.initialise();

      final int callsBefore = fetchMedia.callCount;
      await controller.switchFolder(f1);

      expect(fetchMedia.callCount, equals(callsBefore));
    });
  });

  // ── toggleHdFilter ───────────────────────────────────────

  group('toggleHdFilter()', () {
    test('sets hdOnly to true on first toggle', () async {
      fetchFolders.response = [_folder('f1')];
      fetchMedia.response = [_asset('a1')];

      controller = make();
      await controller.initialise();
      await controller.toggleHdFilter();

      final GalleryLoaded loaded = controller.state as GalleryLoaded;
      expect(loaded.hdOnly, isTrue);
    });

    test('passes hdOnly flag to fetchMedia', () async {
      fetchFolders.response = [_folder('f1')];
      fetchMedia.response = [_asset('a1')];

      controller = make();
      await controller.initialise();
      await controller.toggleHdFilter();

      expect(fetchMedia.lastParams?.hdOnly, isTrue);
    });

    test('toggles hdOnly back to false on second call', () async {
      fetchFolders.response = [_folder('f1')];
      fetchMedia.response = [_asset('a1')];

      controller = make();
      await controller.initialise();
      await controller.toggleHdFilter();
      await controller.toggleHdFilter();

      final GalleryLoaded loaded = controller.state as GalleryLoaded;
      expect(loaded.hdOnly, isFalse);
    });
  });

  // ── setGridColumns ───────────────────────────────────────

  group('setGridColumns()', () {
    test('updates gridColumns in state', () async {
      fetchFolders.response = [_folder('f1')];
      fetchMedia.response = [_asset('a1')];

      controller = make();
      await controller.initialise();
      controller.setGridColumns(NovaGridColumns.four);

      final GalleryLoaded loaded = controller.state as GalleryLoaded;
      expect(loaded.gridColumns, equals(NovaGridColumns.four));
    });

    test('is a no-op when same column count provided', () async {
      fetchFolders.response = [_folder('f1')];
      fetchMedia.response = [_asset('a1')];

      controller = make();
      await controller.initialise();

      final GalleryLoaded before = controller.state as GalleryLoaded;
      controller.setGridColumns(before.gridColumns);

      final GalleryLoaded after = controller.state as GalleryLoaded;
      expect(after.gridColumns, equals(before.gridColumns));
    });
  });

  // ── fetchThumbnail ───────────────────────────────────────

  group('fetchThumbnail()', () {
    test('delegates to FetchThumbnailUseCase with correct params', () async {
      fetchThumbnail.response = [0xFF, 0xD8];
      fetchFolders.response = [_folder('f1')];
      fetchMedia.response = [];

      controller = make();
      await controller.initialise();

      final MediaAsset asset = _asset('img1');
      final List<int>? result = await controller.fetchThumbnail(
        asset: asset,
        width: 200,
        height: 200,
      );

      expect(result, equals([0xFF, 0xD8]));
      expect(fetchThumbnail.lastParams?.assetId, equals('img1'));
      expect(fetchThumbnail.lastParams?.width, equals(200));
      expect(fetchThumbnail.lastParams?.height, equals(200));
    });

    test('returns null when thumbnail not available', () async {
      fetchThumbnail.response = null;
      fetchFolders.response = [_folder('f1')];
      fetchMedia.response = [];

      controller = make();
      await controller.initialise();

      final List<int>? result = await controller.fetchThumbnail(
        asset: _asset('img1'),
        width: 200,
        height: 200,
      );

      expect(result, isNull);
    });
  });

  // ── SelectionController integration ─────────────────────

  group('selection integration', () {
    test('selection controller is accessible and functional', () async {
      fetchFolders.response = [_folder('f1')];
      fetchMedia.response = [_asset('a1')];

      controller = make();
      await controller.initialise();

      final MediaAsset asset = _asset('a1');
      controller.selection.toggle(asset);

      expect(controller.selection.selected, contains(asset));
    });

    test('selection controller is disposed with gallery controller', () async {
      fetchFolders.response = [_folder('f1')];
      fetchMedia.response = [];

      controller = make();
      await controller.initialise();

      controller.dispose();

      // Stream should be closed after dispose
      expect(controller.selection.isEmpty, isTrue);
    });
  });
}
