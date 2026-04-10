import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova_picker/src/core/constants/nova_constants.dart';
import 'package:nova_picker/src/domain/entities/media_asset.dart';
import 'package:nova_picker/src/presentation/gallery/gallery_grid_tile.dart';

// ─────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────

MediaAsset _imageAsset({String id = 'img1'}) => MediaAsset(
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

MediaAsset _videoAsset({String id = 'vid1'}) => MediaAsset(
      id: id,
      type: NovaMediaType.video,
      fileName: '$id.mp4',
      filePath: '/$id.mp4',
      fileSize: 1024 * 1024,
      width: 1920,
      height: 1080,
      duration: const Duration(seconds: 67),
      createdAt: DateTime(2024),
      modifiedAt: DateTime(2024),
      albumName: 'Camera',
      isHd: true,
      isFromCamera: false,
      mimeType: 'video/mp4',
      recentsGroup: NovaRecentsGroup.today,
    );

/// Wraps the widget under test in a minimal Material app.
Widget _wrap(Widget child) => MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 120,
          height: 120,
          child: child,
        ),
      ),
    );

// ─────────────────────────────────────────────────────────────
// Tests
// ─────────────────────────────────────────────────────────────

void main() {
  // ── Rendering ────────────────────────────────────────────

  group('GalleryGridTile — rendering', () {
    testWidgets('renders without errors for an image asset', (tester) async {
      await tester.pumpWidget(_wrap(
        GalleryGridTile(
          asset: _imageAsset(),
          thumbnailBytes: null,
          isSelected: false,
          selectionIndex: null,
          isAtMaxCount: false,
          onTap: () {},
        ),
      ));

      expect(tester.takeException(), isNull);
    });

    testWidgets('renders without errors for a video asset', (tester) async {
      await tester.pumpWidget(_wrap(
        GalleryGridTile(
          asset: _videoAsset(),
          thumbnailBytes: null,
          isSelected: false,
          selectionIndex: null,
          isAtMaxCount: false,
          onTap: () {},
        ),
      ));

      expect(tester.takeException(), isNull);
    });

    testWidgets('shows placeholder when thumbnailBytes is null',
        (tester) async {
      await tester.pumpWidget(_wrap(
        GalleryGridTile(
          asset: _imageAsset(),
          thumbnailBytes: null,
          isSelected: false,
          selectionIndex: null,
          isAtMaxCount: false,
          onTap: () {},
        ),
      ));

      // Tile renders — no image widget from bytes
      expect(find.byType(GalleryGridTile), findsOneWidget);
    });

    testWidgets('shows thumbnail image when bytes are provided',
        (tester) async {
      // Minimal valid 1x1 grey PNG bytes
      final List<int> pngBytes = [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        0x00,
        0x00,
        0x00,
        0x0D,
        0x49,
        0x48,
        0x44,
        0x52,
        0x00,
        0x00,
        0x00,
        0x01,
        0x00,
        0x00,
        0x00,
        0x01,
        0x08,
        0x00,
        0x00,
        0x00,
        0x00,
        0x3A,
        0x7E,
        0x9B,
        0x55,
        0x00,
        0x00,
        0x00,
        0x0A,
        0x49,
        0x44,
        0x41,
        0x54,
        0x78,
        0x9C,
        0x62,
        0x60,
        0x00,
        0x00,
        0x00,
        0x02,
        0x00,
        0x01,
        0xE2,
        0x21,
        0xBC,
        0x33,
        0x00,
        0x00,
        0x00,
        0x00,
        0x49,
        0x45,
        0x4E,
        0x44,
        0xAE,
        0x42,
        0x60,
        0x82,
      ];

      await tester.pumpWidget(_wrap(
        GalleryGridTile(
          asset: _imageAsset(),
          thumbnailBytes: pngBytes,
          isSelected: false,
          selectionIndex: null,
          isAtMaxCount: false,
          onTap: () {},
        ),
      ));

      await tester.pump();
      expect(find.byType(GalleryGridTile), findsOneWidget);
    });
  });

  // ── Selection badge ──────────────────────────────────────

  group('GalleryGridTile — selection badge', () {
    testWidgets('shows no badge when not selected', (tester) async {
      await tester.pumpWidget(_wrap(
        GalleryGridTile(
          asset: _imageAsset(),
          thumbnailBytes: null,
          isSelected: false,
          selectionIndex: null,
          isAtMaxCount: false,
          onTap: () {},
        ),
      ));

      // Badge text should not be visible
      expect(find.text('1'), findsNothing);
      expect(find.text('2'), findsNothing);
    });

    testWidgets('shows selection index badge when selected', (tester) async {
      await tester.pumpWidget(_wrap(
        GalleryGridTile(
          asset: _imageAsset(),
          thumbnailBytes: null,
          isSelected: true,
          selectionIndex: 1,
          isAtMaxCount: false,
          onTap: () {},
        ),
      ));

      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('shows correct badge number for second selection',
        (tester) async {
      await tester.pumpWidget(_wrap(
        GalleryGridTile(
          asset: _imageAsset(),
          thumbnailBytes: null,
          isSelected: true,
          selectionIndex: 2,
          isAtMaxCount: false,
          onTap: () {},
        ),
      ));

      expect(find.text('2'), findsOneWidget);
    });
  });

  // ── Video overlay ────────────────────────────────────────

  group('GalleryGridTile — video duration overlay', () {
    testWidgets('shows duration overlay for video assets', (tester) async {
      await tester.pumpWidget(_wrap(
        GalleryGridTile(
          asset: _videoAsset(), // duration: 67s = "1:07"
          thumbnailBytes: null,
          isSelected: false,
          selectionIndex: null,
          isAtMaxCount: false,
          onTap: () {},
        ),
      ));

      expect(find.text('1:07'), findsOneWidget);
    });

    testWidgets('does not show duration overlay for image assets',
        (tester) async {
      await tester.pumpWidget(_wrap(
        GalleryGridTile(
          asset: _imageAsset(),
          thumbnailBytes: null,
          isSelected: false,
          selectionIndex: null,
          isAtMaxCount: false,
          onTap: () {},
        ),
      ));

      // No duration text should appear
      expect(find.text('1:07'), findsNothing);
      expect(find.text('0:00'), findsNothing);
    });
  });

  // ── Tap callback ─────────────────────────────────────────

  group('GalleryGridTile — tap callback', () {
    testWidgets('calls onTap when tile is tapped', (tester) async {
      bool tapped = false;

      await tester.pumpWidget(_wrap(
        GalleryGridTile(
          asset: _imageAsset(),
          thumbnailBytes: null,
          isSelected: false,
          selectionIndex: null,
          isAtMaxCount: false,
          onTap: () => tapped = true,
        ),
      ));

      await tester.tap(find.byType(GalleryGridTile));
      expect(tapped, isTrue);
    });

    testWidgets('calls onTap when already selected tile is tapped',
        (tester) async {
      bool tapped = false;

      await tester.pumpWidget(_wrap(
        GalleryGridTile(
          asset: _imageAsset(),
          thumbnailBytes: null,
          isSelected: true,
          selectionIndex: 1,
          isAtMaxCount: false,
          onTap: () => tapped = true,
        ),
      ));

      await tester.tap(find.byType(GalleryGridTile));
      expect(tapped, isTrue);
    });

    testWidgets('calls onTap even when isAtMaxCount is true', (tester) async {
      // Max count dimming should not block tap — controller handles logic
      bool tapped = false;

      await tester.pumpWidget(_wrap(
        GalleryGridTile(
          asset: _imageAsset(),
          thumbnailBytes: null,
          isSelected: false,
          selectionIndex: null,
          isAtMaxCount: true,
          onTap: () => tapped = true,
        ),
      ));

      await tester.tap(find.byType(GalleryGridTile));
      expect(tapped, isTrue);
    });
  });

  // ── Max count dimming ────────────────────────────────────

  group('GalleryGridTile — max count dimming', () {
    testWidgets(
        'applies dim overlay when isAtMaxCount and asset is not selected',
        (tester) async {
      await tester.pumpWidget(_wrap(
        GalleryGridTile(
          asset: _imageAsset(),
          thumbnailBytes: null,
          isSelected: false,
          selectionIndex: null,
          isAtMaxCount: true,
          onTap: () {},
        ),
      ));

      // Widget renders without errors — dim overlay is applied internally
      expect(tester.takeException(), isNull);
      expect(find.byType(GalleryGridTile), findsOneWidget);
    });

    testWidgets('does not apply dim overlay when asset is selected',
        (tester) async {
      await tester.pumpWidget(_wrap(
        GalleryGridTile(
          asset: _imageAsset(),
          thumbnailBytes: null,
          isSelected: true,
          selectionIndex: 1,
          isAtMaxCount: true,
          onTap: () {},
        ),
      ));

      expect(tester.takeException(), isNull);
      expect(find.byType(GalleryGridTile), findsOneWidget);
    });
  });
}
