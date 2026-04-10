import 'package:flutter/material.dart';

/// Paints the crop overlay:
/// — Dark scrim outside the crop rect
/// — Bright border around the crop rect
/// — Corner and mid-edge drag handles
/// — Rule-of-thirds grid lines (shown while dragging)
class CropPainter extends CustomPainter {
  /// The crop rectangle in local canvas coordinates.
  final Rect cropRect;

  /// Whether to show the rule-of-thirds grid lines.
  final bool showGrid;

  /// The accent colour for handles and border.
  final Color accentColor;

  /// Opacity of the scrim (0.0–1.0).
  final double scrimOpacity;

  const CropPainter({
    required this.cropRect,
    required this.showGrid,
    required this.accentColor,
    this.scrimOpacity = 0.55,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _drawScrim(canvas, size);
    _drawBorder(canvas);
    if (showGrid) _drawGrid(canvas);
    _drawHandles(canvas);
  }

  // ─────────────────────────────────────────────────────────
  // Scrim
  // ─────────────────────────────────────────────────────────

  void _drawScrim(Canvas canvas, Size size) {
    final Paint scrimPaint = Paint()
      ..color = Colors.black.withValues(alpha: scrimOpacity);

    // Top
    canvas.drawRect(
      Rect.fromLTRB(0, 0, size.width, cropRect.top),
      scrimPaint,
    );
    // Bottom
    canvas.drawRect(
      Rect.fromLTRB(0, cropRect.bottom, size.width, size.height),
      scrimPaint,
    );
    // Left
    canvas.drawRect(
      Rect.fromLTRB(0, cropRect.top, cropRect.left, cropRect.bottom),
      scrimPaint,
    );
    // Right
    canvas.drawRect(
      Rect.fromLTRB(cropRect.right, cropRect.top, size.width, cropRect.bottom),
      scrimPaint,
    );
  }

  // ─────────────────────────────────────────────────────────
  // Border
  // ─────────────────────────────────────────────────────────

  void _drawBorder(Canvas canvas) {
    final Paint borderPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    canvas.drawRect(cropRect, borderPaint);
  }

  // ─────────────────────────────────────────────────────────
  // Rule-of-thirds grid
  // ─────────────────────────────────────────────────────────

  void _drawGrid(Canvas canvas) {
    final Paint gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 0.75;

    final double thirdW = cropRect.width / 3;
    final double thirdH = cropRect.height / 3;

    // Vertical lines
    for (int i = 1; i <= 2; i++) {
      final double x = cropRect.left + thirdW * i;
      canvas.drawLine(
        Offset(x, cropRect.top),
        Offset(x, cropRect.bottom),
        gridPaint,
      );
    }

    // Horizontal lines
    for (int i = 1; i <= 2; i++) {
      final double y = cropRect.top + thirdH * i;
      canvas.drawLine(
        Offset(cropRect.left, y),
        Offset(cropRect.right, y),
        gridPaint,
      );
    }
  }

  // ─────────────────────────────────────────────────────────
  // Corner + mid-edge handles
  // ─────────────────────────────────────────────────────────

  void _drawHandles(Canvas canvas) {
    final Paint handlePaint = Paint()
      ..color = accentColor
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const double arm = 18.0;

    final List<Offset> corners = [
      cropRect.topLeft,
      cropRect.topRight,
      cropRect.bottomLeft,
      cropRect.bottomRight,
    ];

    for (final Offset corner in corners) {
      final bool isRight = corner.dx == cropRect.right;
      final bool isBottom = corner.dy == cropRect.bottom;

      final double dx = isRight ? -arm : arm;
      final double dy = isBottom ? -arm : arm;

      // Horizontal arm
      canvas.drawLine(
        corner,
        corner.translate(dx, 0),
        handlePaint,
      );
      // Vertical arm
      canvas.drawLine(
        corner,
        corner.translate(0, dy),
        handlePaint,
      );
    }

    // Mid-edge handles
    final List<Offset> midEdges = [
      Offset(cropRect.center.dx, cropRect.top), // top
      Offset(cropRect.center.dx, cropRect.bottom), // bottom
      Offset(cropRect.left, cropRect.center.dy), // left
      Offset(cropRect.right, cropRect.center.dy), // right
    ];

    final Paint midPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < midEdges.length; i++) {
      final Offset edge = midEdges[i];
      final bool isHorizontal = i < 2; // top/bottom

      if (isHorizontal) {
        canvas.drawLine(
          edge.translate(-arm / 2, 0),
          edge.translate(arm / 2, 0),
          midPaint,
        );
      } else {
        canvas.drawLine(
          edge.translate(0, -arm / 2),
          edge.translate(0, arm / 2),
          midPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(CropPainter old) =>
      old.cropRect != cropRect ||
      old.showGrid != showGrid ||
      old.accentColor != accentColor ||
      old.scrimOpacity != scrimOpacity;
}

// ─────────────────────────────────────────────────────────────
// Crop handle hit-test helper
// ─────────────────────────────────────────────────────────────

/// Identifies which part of the crop rect a touch point hits.
enum CropHandle {
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
  topEdge,
  bottomEdge,
  leftEdge,
  rightEdge,
  interior,
  none,
}

/// Returns the [CropHandle] at [point] for [cropRect].
/// [hitSlop] is the tap tolerance in logical pixels.
CropHandle hitTestCropHandle({
  required Offset point,
  required Rect cropRect,
  double hitSlop = 24.0,
}) {
  final double hs = hitSlop;

  bool nearX(double x) => (point.dx - x).abs() < hs;
  bool nearY(double y) => (point.dy - y).abs() < hs;
  bool inX() =>
      point.dx >= cropRect.left - hs && point.dx <= cropRect.right + hs;
  bool inY() =>
      point.dy >= cropRect.top - hs && point.dy <= cropRect.bottom + hs;

  // Corners (highest priority)
  if (nearX(cropRect.left) && nearY(cropRect.top)) return CropHandle.topLeft;
  if (nearX(cropRect.right) && nearY(cropRect.top)) return CropHandle.topRight;
  if (nearX(cropRect.left) && nearY(cropRect.bottom)) {
    return CropHandle.bottomLeft;
  }
  if (nearX(cropRect.right) && nearY(cropRect.bottom)) {
    return CropHandle.bottomRight;
  }

  // Edges
  if (nearY(cropRect.top) && inX()) return CropHandle.topEdge;
  if (nearY(cropRect.bottom) && inX()) return CropHandle.bottomEdge;
  if (nearX(cropRect.left) && inY()) return CropHandle.leftEdge;
  if (nearX(cropRect.right) && inY()) return CropHandle.rightEdge;

  // Interior (pan)
  if (cropRect.contains(point)) return CropHandle.interior;

  return CropHandle.none;
}
