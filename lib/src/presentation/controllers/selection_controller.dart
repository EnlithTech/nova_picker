import 'dart:async';
import '../../domain/entities/media_asset.dart';
import '../../config/picker_options.dart';
import '../../core/constants/nova_constants.dart';

// ─────────────────────────────────────────────────────────────
// State
// ─────────────────────────────────────────────────────────────

/// Immutable snapshot of the current selection state.
sealed class SelectionState {
  const SelectionState();
}

/// The selection is empty — no assets have been chosen yet.
final class SelectionEmpty extends SelectionState {
  const SelectionEmpty();
}

/// One or more assets are currently selected.
final class SelectionActive extends SelectionState {
  /// Ordered list of selected assets (insertion order = tap order).
  final List<MediaAsset> selected;

  /// Whether the maximum selection count has been reached.
  final bool isAtMaxCount;

  /// The maximum number of assets allowed, or `null` if unlimited.
  final int? maxCount;

  const SelectionActive({
    required this.selected,
    required this.isAtMaxCount,
    this.maxCount,
  });

  /// The number of selected assets.
  int get count => selected.length;

  /// The 1-based selection index for [asset], or `null` if not selected.
  int? indexOfAsset(MediaAsset asset) {
    final int idx = selected.indexWhere((a) => a.id == asset.id);
    return idx == -1 ? null : idx + 1;
  }

  /// Whether [asset] is currently selected.
  bool isSelected(MediaAsset asset) => selected.any((a) => a.id == asset.id);
}

// ─────────────────────────────────────────────────────────────
// Controller
// ─────────────────────────────────────────────────────────────

/// Manages the user's current media selection.
///
/// Emits [SelectionState] on every change via [stream].
/// The controller is owned by [GalleryController] and disposed
/// alongside it.
class SelectionController {
  final PickerOptions _options;

  final StreamController<SelectionState> _controller =
      StreamController<SelectionState>.broadcast();

  /// The current ordered list of selected assets.
  final List<MediaAsset> _selected = [];

  SelectionController({required PickerOptions options}) : _options = options;

  // ─────────────────────────────────────────────────────────
  // Stream
  // ─────────────────────────────────────────────────────────

  /// Stream of [SelectionState] — emits on every selection change.
  Stream<SelectionState> get stream => _controller.stream;

  /// The current selection state synchronously.
  SelectionState get state {
    if (_selected.isEmpty) return const SelectionEmpty();
    return SelectionActive(
      selected: List.unmodifiable(_selected),
      isAtMaxCount: _isAtMaxCount,
      maxCount: _options.maxCount,
    );
  }

  // ─────────────────────────────────────────────────────────
  // Read
  // ─────────────────────────────────────────────────────────

  /// The current ordered list of selected assets (read-only).
  List<MediaAsset> get selected => List.unmodifiable(_selected);

  /// Whether [asset] is currently selected.
  bool isSelected(MediaAsset asset) => _selected.any((a) => a.id == asset.id);

  /// The 1-based selection badge number for [asset],
  /// or `null` if not selected.
  int? selectionIndexOf(MediaAsset asset) {
    final int idx = _selected.indexWhere((a) => a.id == asset.id);
    return idx == -1 ? null : idx + 1;
  }

  /// Whether the maximum selection count has been reached.
  bool get isAtMaxCount => _isAtMaxCount;

  bool get _isAtMaxCount {
    final int? max = _options.maxCount;
    if (max == null) return false;
    return _selected.length >= max;
  }

  /// The number of currently selected assets.
  int get count => _selected.length;

  /// Whether the selection is empty.
  bool get isEmpty => _selected.isEmpty;

  // ─────────────────────────────────────────────────────────
  // Toggle
  // ─────────────────────────────────────────────────────────

  /// Toggles the selection of [asset].
  ///
  /// If [asset] is already selected it is deselected.
  /// If [asset] is not selected and the selection mode is
  /// [NovaSelectionMode.single], any existing selection is
  /// cleared before adding the new asset.
  /// If max count is reached and [asset] is not selected,
  /// this call is a no-op.
  ///
  /// Returns `true` if the selection changed, `false` if not.
  bool toggle(MediaAsset asset) {
    if (isSelected(asset)) {
      _selected.removeWhere((a) => a.id == asset.id);
      _emit();
      return true;
    }

    // Cannot add — at max count
    if (_isAtMaxCount) return false;

    // Single selection mode — clear existing selection first
    if (_options.selectionMode == NovaSelectionMode.single) {
      _selected.clear();
    }

    _selected.add(asset);
    _emit();
    return true;
  }

  // ─────────────────────────────────────────────────────────
  // Reorder (selection preview bar drag-to-reorder)
  // ─────────────────────────────────────────────────────────

  /// Moves the selected asset at [oldIndex] to [newIndex].
  ///
  /// Used by the selection preview bar drag-to-reorder gesture.
  void reorder({required int oldIndex, required int newIndex}) {
    if (oldIndex < 0 ||
        oldIndex >= _selected.length ||
        newIndex < 0 ||
        newIndex >= _selected.length ||
        oldIndex == newIndex) {
      return;
    }

    final MediaAsset asset = _selected.removeAt(oldIndex);
    _selected.insert(newIndex, asset);
    _emit();
  }

  // ─────────────────────────────────────────────────────────
  // Bulk operations
  // ─────────────────────────────────────────────────────────

  /// Deselects [asset]. No-op if not selected.
  void deselect(MediaAsset asset) {
    if (_selected.removeWhereCount((a) => a.id == asset.id) > 0) {
      _emit();
    }
  }

  /// Clears the entire selection.
  void clear() {
    if (_selected.isEmpty) return;
    _selected.clear();
    _emit();
  }

  /// Replaces the entire selection with [assets].
  ///
  /// Respects [PickerOptions.maxCount] — excess assets are dropped.
  void setAll(List<MediaAsset> assets) {
    _selected.clear();
    final int? max = _options.maxCount;
    final List<MediaAsset> toAdd =
        max != null ? assets.take(max).toList() : assets;
    _selected.addAll(toAdd);
    _emit();
  }

  // ─────────────────────────────────────────────────────────
  // Lifecycle
  // ─────────────────────────────────────────────────────────

  /// Releases the stream controller.
  /// Must be called when the picker is dismissed.
  void dispose() {
    _controller.close();
  }

  // ─────────────────────────────────────────────────────────
  // Internal
  // ─────────────────────────────────────────────────────────

  void _emit() {
    if (_controller.isClosed) return;
    _controller.add(state);
  }
}

// ─────────────────────────────────────────────────────────────
// Extension on List — removeWhere with count
// ─────────────────────────────────────────────────────────────

extension _ListRemoveWhereCount<T> on List<T> {
  /// Like [removeWhere] but returns the number of removed items.
  int removeWhereCount(bool Function(T element) test) {
    final int before = length;
    final List<T> toRemove = where(test).toList();
    for (final item in toRemove) {
      remove(item);
    }
    return before - length;
  }
}
