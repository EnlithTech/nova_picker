import 'package:flutter_test/flutter_test.dart';
import 'package:nova_picker/src/config/picker_options.dart';
import 'package:nova_picker/src/core/constants/nova_constants.dart';
import 'package:nova_picker/src/domain/entities/media_asset.dart';
import 'package:nova_picker/src/presentation/controllers/selection_controller.dart';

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

/// Creates a [SelectionController] backed by a minimal [PickerOptions].
SelectionController _makeController({
  NovaSelectionMode selectionMode = NovaSelectionMode.multiple,
  int? maxCount = 3,
}) {
  final PickerOptions options = PickerOptions(
    mediaType: NovaMediaType.image,
    selectionMode: selectionMode,
    maxCount: maxCount,
  );
  return SelectionController(options: options);
}

// ─────────────────────────────────────────────────────────────
// Tests
// ─────────────────────────────────────────────────────────────

void main() {
  group('SelectionController — multiple mode', () {
    late SelectionController controller;

    setUp(() {
      controller = _makeController(
        selectionMode: NovaSelectionMode.multiple,
        maxCount: 3,
      );
    });

    tearDown(() => controller.dispose());

    // ── Initial state ────────────────────────────────────

    test('initial state is SelectionEmpty', () {
      expect(controller.state, isA<SelectionEmpty>());
    });

    test('selected list is empty initially', () {
      expect(controller.selected, isEmpty);
    });

    // ── Toggle — select ──────────────────────────────────

    test('toggling unselected asset selects it', () {
      final MediaAsset a = _asset('a');
      controller.toggle(a);

      expect(controller.selected, contains(a));
      expect(controller.state, isA<SelectionActive>());
    });

    test('toggling selected asset deselects it', () {
      final MediaAsset a = _asset('a');
      controller.toggle(a);
      controller.toggle(a);

      expect(controller.selected, isEmpty);
      expect(controller.state, isA<SelectionEmpty>());
    });

    test('can select up to maxCount assets', () {
      controller.toggle(_asset('a'));
      controller.toggle(_asset('b'));
      controller.toggle(_asset('c'));

      expect(controller.selected.length, equals(3));
    });

    test('cannot select beyond maxCount', () {
      controller.toggle(_asset('a'));
      controller.toggle(_asset('b'));
      controller.toggle(_asset('c'));
      controller.toggle(_asset('d')); // should be ignored

      expect(controller.selected.length, equals(3));
      expect(
        controller.selected.map((e) => e.id),
        isNot(contains('d')),
      );
    });

    test('isAtMaxCount is true when at limit', () {
      controller.toggle(_asset('a'));
      controller.toggle(_asset('b'));
      controller.toggle(_asset('c'));

      expect(controller.isAtMaxCount, isTrue);
    });

    test('isAtMaxCount is false when below limit', () {
      controller.toggle(_asset('a'));

      expect(controller.isAtMaxCount, isFalse);
    });

    // ── selectionIndexOf ─────────────────────────────────

    test('selectionIndexOf returns 1-based index for selected asset', () {
      final MediaAsset a = _asset('a');
      final MediaAsset b = _asset('b');
      controller.toggle(a);
      controller.toggle(b);

      expect(controller.selectionIndexOf(a), equals(1));
      expect(controller.selectionIndexOf(b), equals(2));
    });

    test('selectionIndexOf returns null for unselected asset', () {
      controller.toggle(_asset('a'));
      expect(controller.selectionIndexOf(_asset('z')), isNull);
    });

    // ── Deselect ─────────────────────────────────────────

    test('deselect removes the asset from selection', () {
      final MediaAsset a = _asset('a');
      final MediaAsset b = _asset('b');
      controller.toggle(a);
      controller.toggle(b);
      controller.deselect(a);

      expect(controller.selected, isNot(contains(a)));
      expect(controller.selected, contains(b));
    });

    test('deselect on unselected asset is a no-op', () {
      controller.toggle(_asset('a'));
      controller.deselect(_asset('z')); // not selected

      expect(controller.selected.length, equals(1));
    });

    // ── Clear ────────────────────────────────────────────

    test('clear empties the selection', () {
      controller.toggle(_asset('a'));
      controller.toggle(_asset('b'));
      controller.clear();

      expect(controller.selected, isEmpty);
      expect(controller.state, isA<SelectionEmpty>());
    });

    // ── setAll ───────────────────────────────────────────

    test('setAll replaces selection with provided assets', () {
      controller.toggle(_asset('old'));
      final List<MediaAsset> newAssets = [_asset('x'), _asset('y')];
      controller.setAll(newAssets);

      expect(controller.selected, equals(newAssets));
    });

    test('setAll respects maxCount and drops excess assets', () {
      final List<MediaAsset> assets = [
        _asset('a'),
        _asset('b'),
        _asset('c'),
        _asset('d'), // excess
      ];
      controller.setAll(assets);

      expect(controller.selected.length, equals(3));
      expect(
        controller.selected.map((e) => e.id),
        isNot(contains('d')),
      );
    });

    // ── Reorder ──────────────────────────────────────────

    test('reorder moves asset to new position', () {
      final MediaAsset a = _asset('a');
      final MediaAsset b = _asset('b');
      final MediaAsset c = _asset('c');
      controller.toggle(a);
      controller.toggle(b);
      controller.toggle(c);

      // Move a (index 0) to last (index 2)
      controller.reorder(oldIndex: 0, newIndex: 2);

      expect(controller.selected[0].id, equals('b'));
      expect(controller.selected[1].id, equals('c'));
      expect(controller.selected[2].id, equals('a'));
    });

    test('reorder with same oldIndex and newIndex is a no-op', () {
      final MediaAsset a = _asset('a');
      final MediaAsset b = _asset('b');
      controller.toggle(a);
      controller.toggle(b);

      controller.reorder(oldIndex: 0, newIndex: 0);

      expect(controller.selected[0].id, equals('a'));
      expect(controller.selected[1].id, equals('b'));
    });

    // ── Stream ───────────────────────────────────────────

    test('stream emits state after toggle', () async {
      final List<SelectionState> states = [];
      final sub = controller.stream.listen(states.add);

      controller.toggle(_asset('a'));
      await Future<void>.delayed(Duration.zero);

      expect(states, isNotEmpty);
      expect(states.last, isA<SelectionActive>());
      await sub.cancel();
    });

    test('stream emits SelectionEmpty after clear', () async {
      controller.toggle(_asset('a'));

      final List<SelectionState> states = [];
      final sub = controller.stream.listen(states.add);

      controller.clear();
      await Future<void>.delayed(Duration.zero);

      expect(states.last, isA<SelectionEmpty>());
      await sub.cancel();
    });
  });

  // ── Single mode ──────────────────────────────────────────

  group('SelectionController — single mode', () {
    late SelectionController controller;

    setUp(() {
      controller = _makeController(
        selectionMode: NovaSelectionMode.single,
        maxCount: null,
      );
    });

    tearDown(() => controller.dispose());

    test('selecting a second asset replaces the first', () {
      final MediaAsset a = _asset('a');
      final MediaAsset b = _asset('b');
      controller.toggle(a);
      controller.toggle(b);

      expect(controller.selected.length, equals(1));
      expect(controller.selected.first.id, equals('b'));
    });

    test('toggling the only selected asset deselects it', () {
      final MediaAsset a = _asset('a');
      controller.toggle(a);
      controller.toggle(a);

      expect(controller.selected, isEmpty);
    });
  });

  // ── Unlimited mode ───────────────────────────────────────

  group('SelectionController — unlimited (maxCount null)', () {
    late SelectionController controller;

    setUp(() {
      controller = _makeController(
        selectionMode: NovaSelectionMode.multiple,
        maxCount: null,
      );
    });

    tearDown(() => controller.dispose());

    test('can select more than default maxCount assets', () {
      for (int i = 0; i < 20; i++) {
        controller.toggle(_asset('asset_$i'));
      }
      expect(controller.selected.length, equals(20));
    });

    test('isAtMaxCount is always false', () {
      for (int i = 0; i < 10; i++) {
        controller.toggle(_asset('asset_$i'));
      }
      expect(controller.isAtMaxCount, isFalse);
    });
  });
}
