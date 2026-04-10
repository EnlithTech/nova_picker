import 'dart:async';
import '../../config/picker_options.dart';
import '../../core/constants/nova_constants.dart';
import '../../core/errors/nova_exceptions.dart';
import '../../domain/entities/media_asset.dart';
import '../../domain/entities/media_folder.dart';
import '../../domain/usecases/fetch_folders_usecase.dart';
import '../../domain/usecases/fetch_media_usecase.dart';
import '../../domain/usecases/fetch_thumbnail_usecase.dart';
import 'selection_controller.dart';

// ─────────────────────────────────────────────────────────────
// State
// ─────────────────────────────────────────────────────────────

sealed class GalleryState {
  const GalleryState();
}

final class GalleryInitial extends GalleryState {
  const GalleryInitial();
}

final class GalleryLoading extends GalleryState {
  const GalleryLoading();
}

final class GalleryPermissionDenied extends GalleryState {
  final NovaPermissionStatus status;
  const GalleryPermissionDenied(this.status);
}

final class GalleryLoaded extends GalleryState {
  final List<MediaAsset> assets;
  final List<MediaFolder> folders;
  final MediaFolder activeFolder;
  final bool isLoadingMore;
  final bool hasReachedEnd;
  final bool hdOnly;
  final NovaGridColumns gridColumns;

  const GalleryLoaded({
    required this.assets,
    required this.folders,
    required this.activeFolder,
    required this.isLoadingMore,
    required this.hasReachedEnd,
    required this.hdOnly,
    required this.gridColumns,
  });

  GalleryLoaded copyWith({
    List<MediaAsset>? assets,
    List<MediaFolder>? folders,
    MediaFolder? activeFolder,
    bool? isLoadingMore,
    bool? hasReachedEnd,
    bool? hdOnly,
    NovaGridColumns? gridColumns,
  }) {
    return GalleryLoaded(
      assets: assets ?? this.assets,
      folders: folders ?? this.folders,
      activeFolder: activeFolder ?? this.activeFolder,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasReachedEnd: hasReachedEnd ?? this.hasReachedEnd,
      hdOnly: hdOnly ?? this.hdOnly,
      gridColumns: gridColumns ?? this.gridColumns,
    );
  }
}

final class GalleryError extends GalleryState {
  final NovaException exception;
  const GalleryError(this.exception);
}

// ─────────────────────────────────────────────────────────────
// Controller
// ─────────────────────────────────────────────────────────────

class GalleryController {
  final PickerOptions _options;
  final FetchMediaUseCase _fetchMedia;
  final FetchFoldersUseCase _fetchFolders;
  final FetchThumbnailUseCase _fetchThumbnail;

  /// Calls the platform requestPermission channel method.
  /// Injected so the controller stays decoupled from the repository.
  final Future<NovaPermissionStatus> Function() _requestPermission;

  final SelectionController selection;

  final StreamController<GalleryState> _stateController =
      StreamController<GalleryState>.broadcast();

  GalleryState _state = const GalleryInitial();

  int _currentPage = 0;
  bool _isFetchingPage = false;

  MediaFolder? _activeFolder;
  bool _hdOnly = false;
  NovaGridColumns _gridColumns;

  GalleryController({
    required PickerOptions options,
    required FetchMediaUseCase fetchMedia,
    required FetchFoldersUseCase fetchFolders,
    required FetchThumbnailUseCase fetchThumbnail,
    required Future<NovaPermissionStatus> Function() requestPermission,
  })  : _options = options,
        _fetchMedia = fetchMedia,
        _fetchFolders = fetchFolders,
        _fetchThumbnail = fetchThumbnail,
        _requestPermission = requestPermission,
        _gridColumns = options.initialGridColumns,
        selection = SelectionController(options: options);

  // ─────────────────────────────────────────────────────────
  // Stream
  // ─────────────────────────────────────────────────────────

  Stream<GalleryState> get stream => _stateController.stream;
  GalleryState get state => _state;

  // ─────────────────────────────────────────────────────────
  // Initialise
  // ─────────────────────────────────────────────────────────

  /// Requests permission then loads the initial folder + first page.
  Future<void> initialise() async {
    _emit(const GalleryLoading());
    try {
      // ── Step 1: Request permission ──────────────────────
      final NovaPermissionStatus status = await _requestPermission();

      if (status == NovaPermissionStatus.denied ||
          status == NovaPermissionStatus.permanentlyDenied) {
        _emit(GalleryPermissionDenied(status));
        return;
      }

      // ── Step 2: Load folders ────────────────────────────
      final List<MediaFolder> folders = await _fetchFolders.execute(
        FetchFoldersParams(
          mediaType: _options.mediaType,
          includeSmartRecents: _options.showSmartRecents,
          includeAllMedia: true,
        ),
      );

      if (folders.isEmpty) {
        _emit(const GalleryError(
          NovaMediaException('No media folders found on this device.'),
        ));
        return;
      }

      _activeFolder = folders.first;

      // ── Step 3: Load first page ─────────────────────────
      final List<MediaAsset> assets = await _loadPage(
        folderId: _activeFolderId,
        page: 0,
        reset: true,
      );

      _emit(GalleryLoaded(
        assets: assets,
        folders: folders,
        activeFolder: _activeFolder!,
        isLoadingMore: false,
        hasReachedEnd: assets.length < _options.pageSize,
        hdOnly: _hdOnly,
        gridColumns: _gridColumns,
      ));
    } on NovaPermissionException catch (e) {
      _emit(GalleryPermissionDenied(e.status));
    } on NovaException catch (e) {
      _emit(GalleryError(e));
    }
  }

  /// Re-runs [initialise] after the user has returned from Settings.
  /// Safe to call even if already loaded — it will re-check permission.
  Future<void> retryAfterPermission() => initialise();

  // ─────────────────────────────────────────────────────────
  // Pagination
  // ─────────────────────────────────────────────────────────

  Future<void> loadNextPage() async {
    final GalleryState current = _state;
    if (current is! GalleryLoaded) return;
    if (current.isLoadingMore || current.hasReachedEnd) return;
    if (_isFetchingPage) return;

    _emit(current.copyWith(isLoadingMore: true));

    try {
      final List<MediaAsset> newAssets = await _loadPage(
        folderId: _activeFolderId,
        page: _currentPage,
        reset: false,
      );

      final List<MediaAsset> allAssets = [...current.assets, ...newAssets];

      _emit(current.copyWith(
        assets: allAssets,
        isLoadingMore: false,
        hasReachedEnd: newAssets.length < _options.pageSize,
      ));
    } on NovaException {
      _emit(current.copyWith(isLoadingMore: false));
    }
  }

  // ─────────────────────────────────────────────────────────
  // Folder switching
  // ─────────────────────────────────────────────────────────

  Future<void> switchFolder(MediaFolder folder) async {
    final GalleryState current = _state;
    if (current is! GalleryLoaded) return;
    if (_activeFolder?.id == folder.id) return;

    _activeFolder = folder;
    _currentPage = 0;

    _emit(current.copyWith(
      activeFolder: folder,
      assets: [],
      isLoadingMore: true,
      hasReachedEnd: false,
    ));

    try {
      final List<MediaAsset> assets = await _loadPage(
        folderId: _activeFolderId,
        page: 0,
        reset: true,
      );

      _emit(current.copyWith(
        activeFolder: folder,
        assets: assets,
        isLoadingMore: false,
        hasReachedEnd: assets.length < _options.pageSize,
      ));
    } on NovaException catch (e) {
      _emit(GalleryError(e));
    }
  }

  // ─────────────────────────────────────────────────────────
  // HD filter
  // ─────────────────────────────────────────────────────────

  Future<void> toggleHdFilter() async {
    final GalleryState current = _state;
    if (current is! GalleryLoaded) return;

    _hdOnly = !_hdOnly;
    _currentPage = 0;

    _emit(current.copyWith(
      assets: [],
      isLoadingMore: true,
      hdOnly: _hdOnly,
      hasReachedEnd: false,
    ));

    try {
      final List<MediaAsset> assets = await _loadPage(
        folderId: _activeFolderId,
        page: 0,
        reset: true,
      );

      _emit(current.copyWith(
        assets: assets,
        isLoadingMore: false,
        hdOnly: _hdOnly,
        hasReachedEnd: assets.length < _options.pageSize,
      ));
    } on NovaException catch (e) {
      _emit(GalleryError(e));
    }
  }

  // ─────────────────────────────────────────────────────────
  // Grid columns
  // ─────────────────────────────────────────────────────────

  void setGridColumns(NovaGridColumns columns) {
    final GalleryState current = _state;
    if (current is! GalleryLoaded) return;
    if (_gridColumns == columns) return;
    _gridColumns = columns;
    _emit(current.copyWith(gridColumns: columns));
  }

  // ─────────────────────────────────────────────────────────
  // Thumbnail
  // ─────────────────────────────────────────────────────────

  Future<List<int>?> fetchThumbnail({
    required MediaAsset asset,
    required int width,
    required int height,
  }) {
    return _fetchThumbnail.execute(FetchThumbnailParams(
      assetId: asset.id,
      assetType: asset.type,
      width: width,
      height: height,
    ));
  }

  // ─────────────────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────────────────

  Future<List<MediaAsset>> _loadPage({
    required String? folderId,
    required int page,
    required bool reset,
  }) async {
    _isFetchingPage = true;
    try {
      final List<MediaAsset> assets = await _fetchMedia.execute(
        FetchMediaParams(
          folderId: folderId,
          mediaType: _options.mediaType,
          hdOnly: _hdOnly,
          page: page,
          pageSize: _options.pageSize,
        ),
      );
      _currentPage = reset ? 1 : _currentPage + 1;
      return assets;
    } finally {
      _isFetchingPage = false;
    }
  }

  String? get _activeFolderId {
    final String? id = _activeFolder?.id;
    if (id == '__nova_all_media__' || id == '__nova_smart_recents__') {
      return null;
    }
    return id;
  }

  void _emit(GalleryState newState) {
    _state = newState;
    if (!_stateController.isClosed) {
      _stateController.add(newState);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Lifecycle
  // ─────────────────────────────────────────────────────────

  void dispose() {
    selection.dispose();
    _stateController.close();
  }
}
