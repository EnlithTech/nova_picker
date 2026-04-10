import 'dart:typed_data';
import 'package:flutter/material.dart';

/// Paints the video trim track:
/// — Frame thumbnail strip
/// — Dimmed regions outside the trim range
/// — Yellow border around the selected region
/// — Left / right drag handles
/// — Playhead line
class TrimmerPainter extends CustomPainter {
  /// Frame thumbnails in chronological order.
  final List<List<int>> frames;

  /// Normalised trim start (0.0–1.0).
  final double trimStart;

  /// Normalised trim end (0.0–1.0).
  final double trimEnd;

  /// Normalised playhead position (0.0–1.0).
  final double playhead;

  /// The accent colour for handles and border.
  final Color accentColor;

  const TrimmerPainter({
    required this.frames,
    required this.trimStart,
    required this.trimEnd,
    required this.playhead,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (frames.isEmpty) {
      _drawEmptyTrack(canvas, size);
      return;
    }

    _drawFrames(canvas, size);
    _drawDimRegions(canvas, size);
    _drawTrimBorder(canvas, size);
    _drawHandles(canvas, size);
    _drawPlayhead(canvas, size);
  }

  // ─────────────────────────────────────────────────────────
  // Frame thumbnails
  // ─────────────────────────────────────────────────────────

  void _drawFrames(Canvas canvas, Size size) {
    final double frameWidth = size.width / frames.length;

    for (int i = 0; i < frames.length; i++) {
      final Rect dest = Rect.fromLTWH(
        i * frameWidth,
        0,
        frameWidth,
        size.height,
      );

      try {
        // Paint frames as coloured rectangles since we can't
        // decode images synchronously in a painter.
        // The actual image rendering is done in _FrameStrip widget.
        final Paint framePaint = Paint()..color = Colors.grey.shade800;
        canvas.drawRect(dest, framePaint);
      } catch (_) {
        // Fallback placeholder
        canvas.drawRect(
          dest,
          Paint()..color = Colors.grey.shade900,
        );
      }
    }
  }

  // ─────────────────────────────────────────────────────────
  // Dim regions outside trim range
  // ─────────────────────────────────────────────────────────

  void _drawDimRegions(Canvas canvas, Size size) {
    final Paint dimPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.55);

    final double startX = trimStart * size.width;
    final double endX = trimEnd * size.width;

    // Left dim
    if (startX > 0) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, startX, size.height),
        dimPaint,
      );
    }

    // Right dim
    if (endX < size.width) {
      canvas.drawRect(
        Rect.fromLTWH(endX, 0, size.width - endX, size.height),
        dimPaint,
      );
    }
  }

  // ─────────────────────────────────────────────────────────
  // Trim border
  // ─────────────────────────────────────────────────────────

  void _drawTrimBorder(Canvas canvas, Size size) {
    final double startX = trimStart * size.width;
    final double endX = trimEnd * size.width;

    final Paint borderPaint = Paint()
      ..color = accentColor
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;

    final Rect trimRect = Rect.fromLTRB(
      startX,
      0,
      endX,
      size.height,
    );

    canvas.drawRect(trimRect, borderPaint);
  }

  // ─────────────────────────────────────────────────────────
  // Drag handles
  // ─────────────────────────────────────────────────────────

  void _drawHandles(Canvas canvas, Size size) {
    final double startX = trimStart * size.width;
    final double endX = trimEnd * size.width;
    const double handleWidth = 14.0;
    final double handleHeight = size.height;

    final Paint handlePaint = Paint()..color = accentColor;
    final Paint iconPaint = Paint()
      ..color = Colors.black
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Left handle
    final RRect leftHandle = RRect.fromRectAndCorners(
      Rect.fromLTWH(startX - handleWidth / 2, 0, handleWidth, handleHeight),
      topLeft: const Radius.circular(4),
      bottomLeft: const Radius.circular(4),
    );
    canvas.drawRRect(leftHandle, handlePaint);
    _drawHandleChevron(canvas,
        center: Offset(startX, size.height / 2),
        pointingLeft: true,
        paint: iconPaint);

    // Right handle
    final RRect rightHandle = RRect.fromRectAndCorners(
      Rect.fromLTWH(endX - handleWidth / 2, 0, handleWidth, handleHeight),
      topRight: const Radius.circular(4),
      bottomRight: const Radius.circular(4),
    );
    canvas.drawRRect(rightHandle, handlePaint);
    _drawHandleChevron(canvas,
        center: Offset(endX, size.height / 2),
        pointingLeft: false,
        paint: iconPaint);
  }

  void _drawHandleChevron(
    Canvas canvas, {
    required Offset center,
    required bool pointingLeft,
    required Paint paint,
  }) {
    const double arm = 6.0;
    final double dir = pointingLeft ? -1.0 : 1.0;

    canvas.drawLine(
      center.translate(-arm * dir * 0.5, -arm),
      center.translate(arm * dir * 0.5, 0),
      paint,
    );
    canvas.drawLine(
      center.translate(arm * dir * 0.5, 0),
      center.translate(-arm * dir * 0.5, arm),
      paint,
    );
  }

  // ─────────────────────────────────────────────────────────
  // Playhead
  // ─────────────────────────────────────────────────────────

  void _drawPlayhead(Canvas canvas, Size size) {
    final double x = playhead * size.width;

    final Paint linePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.0;

    canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);

    // Playhead top knob
    final Paint knobPaint = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(x, 6), 5, knobPaint);
  }

  // ─────────────────────────────────────────────────────────
  // Empty track placeholder
  // ─────────────────────────────────────────────────────────

  void _drawEmptyTrack(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = Colors.grey.shade900,
    );
  }

  @override
  bool shouldRepaint(TrimmerPainter old) =>
      old.trimStart != trimStart ||
      old.trimEnd != trimEnd ||
      old.playhead != playhead ||
      old.frames != frames ||
      old.accentColor != accentColor;
}

// ─────────────────────────────────────────────────────────────
// Frame strip widget
// ─────────────────────────────────────────────────────────────

/// Renders the frame thumbnails as actual [Image.memory] widgets
/// stacked behind the [TrimmerPainter] overlay.
///
/// Separated from the painter because [Canvas] cannot decode
/// images asynchronously — image rendering is done in the
/// widget layer and the painter draws the trim UI on top.
class FrameStrip extends StatelessWidget {
  final List<List<int>> frames;
  final double height;

  const FrameStrip({
    super.key,
    required this.frames,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    if (frames.isEmpty) {
      return SizedBox(
        height: height,
        child: const ColoredBox(color: Colors.black),
      );
    }

    return SizedBox(
      height: height,
      child: Row(
        children: frames.map((frameBytes) {
          return Expanded(
            child: Image.memory(
              Uint8List.fromList(frameBytes),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => Container(
                color: Colors.grey.shade900,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Trim handle hit-test helper
// ─────────────────────────────────────────────────────────────

/// Which part of the trimmer track the user touched.
enum TrimHandle { left, right, none }

/// Returns the [TrimHandle] at [localX] for a track of [trackWidth].
TrimHandle hitTestTrimHandle({
  required double localX,
  required double trimStart,
  required double trimEnd,
  required double trackWidth,
  double hitSlop = 24.0,
}) {
  final double startX = trimStart * trackWidth;
  final double endX = trimEnd * trackWidth;

  if ((localX - startX).abs() <= hitSlop) return TrimHandle.left;
  if ((localX - endX).abs() <= hitSlop) return TrimHandle.right;
  return TrimHandle.none;
}
