import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../core/constants/nova_constants.dart';
import '../../core/extensions/context_extensions.dart';
import '../../domain/entities/media_asset.dart';

/// Horizontal strip of recently captured asset thumbnails
/// shown at the bottom of the camera screen.
class GalleryStrip extends StatelessWidget {
  /// The recently captured assets in reverse-chronological order.
  final List<MediaAsset> assets;

  /// Provides thumbnail bytes for each asset.
  final Future<List<int>?> Function({
    required MediaAsset asset,
    required int width,
    required int height,
  }) thumbnailProvider;

  /// Called when the user taps a thumbnail.
  final void Function(MediaAsset asset) onThumbnailTap;

  /// Whether haptic feedback is enabled.
  final bool hapticsEnabled;

  const GalleryStrip({
    super.key,
    required this.assets,
    required this.thumbnailProvider,
    required this.onThumbnailTap,
    this.hapticsEnabled = true,
  });

  @override
  Widget build(BuildContext context) {
    if (assets.isEmpty) {
      return const SizedBox(width: 56, height: 56);
    }

    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        reverse: true, // newest first (leftmost)
        padding: const EdgeInsets.symmetric(horizontal: 4),
        itemCount: assets.length,
        separatorBuilder: (_, __) => const SizedBox(width: 4),
        itemBuilder: (context, index) {
          final MediaAsset asset = assets[index];
          return _StripThumbnail(
            key: ValueKey(asset.id),
            asset: asset,
            thumbnailProvider: thumbnailProvider,
            onTap: () {
              if (hapticsEnabled) context.hapticLight();
              onThumbnailTap(asset);
            },
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Strip thumbnail
// ─────────────────────────────────────────────────────────────

class _StripThumbnail extends StatelessWidget {
  final MediaAsset asset;
  final Future<List<int>?> Function({
    required MediaAsset asset,
    required int width,
    required int height,
  }) thumbnailProvider;
  final VoidCallback onTap;

  const _StripThumbnail({
    super.key,
    required this.asset,
    required this.thumbnailProvider,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const double size = 56;
    const int physicalSize = 168; // 56 × 3× scale

    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // ── Thumbnail ──────────────────────────────
              FutureBuilder<List<int>?>(
                future: thumbnailProvider(
                  asset: asset,
                  width: physicalSize,
                  height: physicalSize,
                ),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.done &&
                      snapshot.data != null) {
                    return Image.memory(
                      Uint8List.fromList(snapshot.data!),
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    );
                  }
                  return Container(color: Colors.white12);
                },
              ),

              // ── Video indicator ─────────────────────────
              if (asset.type == NovaMediaType.video)
                Positioned(
                  bottom: 3,
                  left: 3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: const Icon(
                      Icons.videocam_rounded,
                      color: Colors.white,
                      size: 10,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Captured asset preview overlay
// ─────────────────────────────────────────────────────────────

/// Full-screen preview overlay shown when the user taps a
/// thumbnail in the gallery strip.
class CapturedAssetPreview extends StatelessWidget {
  final MediaAsset asset;
  final Future<List<int>?> Function({
    required MediaAsset asset,
    required int width,
    required int height,
  }) thumbnailProvider;
  final VoidCallback onDismiss;
  final VoidCallback? onUsePhoto;

  const CapturedAssetPreview({
    super.key,
    required this.asset,
    required this.thumbnailProvider,
    required this.onDismiss,
    this.onUsePhoto,
  });

  @override
  Widget build(BuildContext context) {
    final double w =
        context.toPhysicalPixels(context.screenWidth).toInt().toDouble();
    final double h =
        context.toPhysicalPixels(context.screenHeight).toInt().toDouble();

    return GestureDetector(
      onTap: onDismiss,
      child: Container(
        color: Colors.black,
        child: Stack(
          children: [
            // ── Preview image ─────────────────────────
            Center(
              child: FutureBuilder<List<int>?>(
                future: thumbnailProvider(
                  asset: asset,
                  width: w.toInt(),
                  height: h.toInt(),
                ),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.done &&
                      snapshot.data != null) {
                    return Image.memory(
                      Uint8List.fromList(snapshot.data!),
                      fit: BoxFit.contain,
                    );
                  }
                  return const CircularProgressIndicator(
                    color: Colors.white54,
                    strokeWidth: 2,
                  );
                },
              ),
            ),

            // ── Close button ──────────────────────────
            Positioned(
              top: context.topSafeArea + 12,
              left: 16,
              child: GestureDetector(
                onTap: onDismiss,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),

            // ── Use photo button ──────────────────────
            if (onUsePhoto != null)
              Positioned(
                bottom: context.bottomSafeArea + 24,
                right: 16,
                child: GestureDetector(
                  onTap: onUsePhoto,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const Text(
                      'Use Photo',
                      style: TextStyle(
                        color: Colors.black,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
