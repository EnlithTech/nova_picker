import 'package:flutter/material.dart';

/// Animated tap-to-focus reticle with exposure slider.
///
/// Appears at the tap point, animates in, then fades out
/// after [holdDuration]. The exposure slider appears vertically
/// to the right of the reticle.
class FocusReticle extends StatefulWidget {
  /// Normalised position (0.0–1.0) of the focus point.
  final double x;
  final double y;

  /// Called when the user drags the exposure slider.
  /// [delta] is in EV steps (−2.0 to +2.0).
  final void Function(double delta) onExposureChanged;

  /// How long the reticle stays fully visible before fading.
  final Duration holdDuration;

  const FocusReticle({
    super.key,
    required this.x,
    required this.y,
    required this.onExposureChanged,
    this.holdDuration = const Duration(seconds: 2),
  });

  @override
  State<FocusReticle> createState() => _FocusReticleState();
}

class _FocusReticleState extends State<FocusReticle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;

  double _exposureDelta = 0.0;

  // Layout constants
  static const double _reticleSize = 70.0;
  static const double _sliderWidth = 15.0;
  static const double _sliderHeight = 90.0;
  static const double _gap = 12.0;
  // Total widget footprint
  static const double _totalWidth = _reticleSize + _gap + _sliderWidth;
  static const double _totalHeight = _sliderHeight;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );

    _scale = Tween<double>(begin: 1.5, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );

    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.5)),
    );

    _controller.forward();

    Future<void>.delayed(widget.holdDuration, () {
      if (mounted) _controller.reverse();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);

    // Centre the whole widget on the tap point, then clamp inside screen
    final double left = (widget.x * screen.width - _totalWidth / 2)
        .clamp(0.0, screen.width - _totalWidth);
    final double top = (widget.y * screen.height - _totalHeight / 2)
        .clamp(0.0, screen.height - _totalHeight);

    return Positioned(
      left: left,
      top: top,
      width: _totalWidth,
      height: _totalHeight,
      child: FadeTransition(
        opacity: _opacity,
        child: ScaleTransition(
          scale: _scale,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // ── Bracket reticle ───────────────────────
              SizedBox(
                width: _reticleSize,
                height: _reticleSize,
                child: CustomPaint(painter: _ReticlePainter()),
              ),

              const SizedBox(width: _gap),

              // ── Vertical exposure slider ──────────────
              // RotatedBox turns a horizontal Slider into a
              // vertical one. We give it an explicit size so
              // it doesn't overflow.
              SizedBox(
                width: _sliderWidth,
                height: _sliderHeight,
                child: Center(
                  child: RotatedBox(
                    quarterTurns: 3,
                    child: SizedBox(
                      width: _sliderHeight,
                      child: SliderTheme(
                        data: SliderThemeData(
                          trackHeight: 1.5,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 4.0,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 8.0,
                          ),
                          activeTrackColor: Colors.yellow,
                          inactiveTrackColor: Colors.white38,
                          thumbColor: Colors.yellow,
                          overlayColor: Colors.yellow.shade200,
                        ),
                        child: Slider(
                          value: _exposureDelta,
                          min: -2.0,
                          max: 2.0,
                          onChanged: (value) {
                            final double delta = value - _exposureDelta;
                            setState(() => _exposureDelta = value);
                            widget.onExposureChanged(delta);
                          },
                        ),
                      ),
                    ),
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
// Reticle painter — bracket corner style
// ─────────────────────────────────────────────────────────────

class _ReticlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square;

    final double w = size.width;
    final double h = size.height;
    const double arm = 20.0; // longer arms — more visible

    // ── Drop shadow pass for contrast on bright backgrounds ──
    final Paint shadow = Paint()
      ..color = Colors.black38
      ..strokeWidth = 4.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square;

    void drawCorners(Paint p) {
      // Top-left
      canvas.drawLine(const Offset(0, arm), const Offset(0, 0), p);
      canvas.drawLine(const Offset(0, 0), const Offset(arm, 0), p);
      // Top-right
      canvas.drawLine(Offset(w - arm, 0), Offset(w, 0), p);
      canvas.drawLine(Offset(w, 0), Offset(w, arm), p);
      // Bottom-left
      canvas.drawLine(Offset(0, h - arm), Offset(0, h), p);
      canvas.drawLine(Offset(0, h), Offset(arm, h), p);
      // Bottom-right
      canvas.drawLine(Offset(w - arm, h), Offset(w, h), p);
      canvas.drawLine(Offset(w, h), Offset(w, h - arm), p);
    }

    drawCorners(shadow); // shadow first
    drawCorners(paint); // white on top

    // ── Centre dot ────────────────────────────────────────
    canvas.drawCircle(
      Offset(w / 2, h / 2),
      2.5,
      Paint()
        ..color = Colors.black38
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      Offset(w / 2, h / 2),
      2.0,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
