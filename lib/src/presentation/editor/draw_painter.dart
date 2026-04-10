import 'package:flutter/material.dart';
import '../controllers/editor_controller.dart';

/// Paints all completed [DrawStroke]s and the active in-progress
/// stroke on top of the editor image canvas.
class DrawPainter extends CustomPainter {
  /// All completed strokes from [EditorSnapshot.drawStrokes].
  final List<DrawStroke> strokes;

  /// Points of the stroke currently being drawn (live preview).
  final List<Offset> activePoints;

  /// Colour of the active stroke.
  final Color activeColor;

  /// Width of the active stroke.
  final double activeStrokeWidth;

  /// Whether the active tool is an eraser.
  final bool isEraser;

  const DrawPainter({
    required this.strokes,
    required this.activePoints,
    required this.activeColor,
    required this.activeStrokeWidth,
    required this.isEraser,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // ── Completed strokes ────────────────────────────────
    for (final DrawStroke stroke in strokes) {
      _paintStroke(
        canvas: canvas,
        points: stroke.points,
        color: stroke.color,
        strokeWidth: stroke.strokeWidth,
        isEraser: stroke.isEraser,
      );
    }

    // ── Active (in-progress) stroke ──────────────────────
    if (activePoints.isNotEmpty) {
      _paintStroke(
        canvas: canvas,
        points: activePoints,
        color: activeColor,
        strokeWidth: activeStrokeWidth,
        isEraser: isEraser,
      );
    }
  }

  void _paintStroke({
    required Canvas canvas,
    required List<Offset> points,
    required Color color,
    required double strokeWidth,
    required bool isEraser,
  }) {
    if (points.isEmpty) return;

    final Paint paint = Paint()
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    if (isEraser) {
      // Eraser uses BlendMode.clear to cut through the canvas
      paint
        ..color = Colors.transparent
        ..blendMode = BlendMode.clear;
    } else {
      paint.color = color;
    }

    if (points.length == 1) {
      // Single tap — draw a dot
      canvas.drawCircle(points.first, strokeWidth / 2, paint);
      return;
    }

    final Path path = Path()..moveTo(points.first.dx, points.first.dy);

    for (int i = 1; i < points.length - 1; i++) {
      // Smooth the path with quadratic bezier curves
      final Offset mid = Offset(
        (points[i].dx + points[i + 1].dx) / 2,
        (points[i].dy + points[i + 1].dy) / 2,
      );
      path.quadraticBezierTo(
        points[i].dx,
        points[i].dy,
        mid.dx,
        mid.dy,
      );
    }

    // Final point
    path.lineTo(points.last.dx, points.last.dy);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(DrawPainter old) =>
      old.strokes != strokes ||
      old.activePoints != activePoints ||
      old.activeColor != activeColor ||
      old.activeStrokeWidth != activeStrokeWidth ||
      old.isEraser != isEraser;
}

// ─────────────────────────────────────────────────────────────
// Draw canvas widget
// ─────────────────────────────────────────────────────────────

/// A transparent interactive canvas that captures draw gestures
/// and renders strokes via [DrawPainter].
///
/// Wraps the painter in a `RepaintBoundary` so the draw layer
/// can be captured independently for export.
class DrawCanvas extends StatelessWidget {
  /// All completed strokes.
  final List<DrawStroke> strokes;

  /// Active in-progress stroke points.
  final List<Offset> activePoints;

  /// Current draw colour.
  final Color color;

  /// Current stroke width.
  final double strokeWidth;

  /// Whether the eraser tool is active.
  final bool isEraser;

  /// Called when a new stroke begins.
  final void Function(Offset point) onStrokeStart;

  /// Called as the stroke continues.
  final void Function(Offset point) onStrokeUpdate;

  /// Called when the stroke ends.
  final VoidCallback onStrokeEnd;

  const DrawCanvas({
    super.key,
    required this.strokes,
    required this.activePoints,
    required this.color,
    required this.strokeWidth,
    required this.isEraser,
    required this.onStrokeStart,
    required this.onStrokeUpdate,
    required this.onStrokeEnd,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: GestureDetector(
        onPanStart: (details) => onStrokeStart(details.localPosition),
        onPanUpdate: (details) => onStrokeUpdate(details.localPosition),
        onPanEnd: (_) => onStrokeEnd(),
        child: CustomPaint(
          painter: DrawPainter(
            strokes: strokes,
            activePoints: activePoints,
            activeColor: color,
            activeStrokeWidth: strokeWidth,
            isEraser: isEraser,
          ),
          // Transparent so the image beneath shows through
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Stroke colour + width picker row
// ─────────────────────────────────────────────────────────────

/// Horizontal colour swatch + stroke width picker for the draw tool.
class DrawToolbar extends StatelessWidget {
  final Color selectedColor;
  final double strokeWidth;
  final bool isEraser;
  final void Function(Color color) onColorChanged;
  final void Function(double width) onStrokeWidthChanged;
  final void Function(bool isEraser) onToolChanged;
  final VoidCallback onUndo;
  final bool canUndo;

  static const List<Color> _palette = [
    Colors.white,
    Colors.black,
    Color(0xFFFF3B30),
    Color(0xFFFF9500),
    Color(0xFFFFCC00),
    Color(0xFF34C759),
    Color(0xFF007AFF),
    Color(0xFF5856D6),
    Color(0xFFFF2D55),
  ];

  static const List<double> _widths = [2, 4, 8, 14];

  const DrawToolbar({
    super.key,
    required this.selectedColor,
    required this.strokeWidth,
    required this.isEraser,
    required this.onColorChanged,
    required this.onStrokeWidthChanged,
    required this.onToolChanged,
    required this.onUndo,
    required this.canUndo,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black87,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Colour swatches ──────────────────────────
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _palette.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final Color color = _palette[index];
                final bool isSelected = !isEraser && color == selectedColor;
                return GestureDetector(
                  onTap: () {
                    onToolChanged(false);
                    onColorChanged(color);
                  },
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? Colors.white : Colors.white24,
                        width: isSelected ? 2.5 : 1,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 10),

          // ── Stroke width + eraser + undo ─────────────
          Row(
            children: [
              // Stroke widths
              ..._widths.map((w) {
                final bool isSelected = !isEraser && strokeWidth == w;
                return GestureDetector(
                  onTap: () {
                    onToolChanged(false);
                    onStrokeWidthChanged(w);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Container(
                      width: w * 2.5,
                      height: w * 2.5,
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.white : Colors.white54,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                );
              }),

              const Spacer(),

              // Eraser
              GestureDetector(
                onTap: () => onToolChanged(true),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: isEraser ? Colors.white : Colors.white12,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.auto_fix_high_rounded,
                    color: isEraser ? Colors.black : Colors.white,
                    size: 18,
                  ),
                ),
              ),

              const SizedBox(width: 8),

              // Undo
              GestureDetector(
                onTap: canUndo ? onUndo : null,
                child: Icon(
                  Icons.undo_rounded,
                  color: canUndo ? Colors.white : Colors.white24,
                  size: 22,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
