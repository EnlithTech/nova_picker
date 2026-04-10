import 'dart:math' as math;
import 'package:flutter/material.dart';

/// The main camera capture button.
///
/// — Tap → photo capture
/// — Long-press → start video recording
/// — Tap during recording → stop recording
///
/// During recording renders a depleting arc ring around the
/// button and an animated red dot inside.
class CaptureButton extends StatefulWidget {
  /// Whether video recording is currently active.
  final bool isRecording;

  /// The elapsed recording duration (used for arc progress).
  final Duration recordingDuration;

  /// The maximum recording duration, or `null` for unlimited.
  /// When set, the arc ring depletes from full to empty over
  /// this duration.
  final Duration? maxDuration;

  /// Called on tap when not recording → triggers photo capture.
  final VoidCallback onCapture;

  /// Called on long-press → starts video recording.
  final VoidCallback onStartRecording;

  /// Called on tap when recording → stops video recording.
  final VoidCallback onStopRecording;

  /// Whether the button is enabled (disabled during processing).
  final bool enabled;

  const CaptureButton({
    super.key,
    required this.isRecording,
    required this.recordingDuration,
    required this.onCapture,
    required this.onStartRecording,
    required this.onStopRecording,
    this.maxDuration,
    this.enabled = true,
  });

  @override
  State<CaptureButton> createState() => _CaptureButtonState();
}

class _CaptureButtonState extends State<CaptureButton>
    with TickerProviderStateMixin {
  // ── Press scale animation ─────────────────────────────────
  late final AnimationController _scaleController;
  late final Animation<double> _scaleAnim;

  // ── Red dot pulse animation ───────────────────────────────
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();

    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.90).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.easeIn),
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────
  // Arc progress
  // ─────────────────────────────────────────────────────────

  double get _arcProgress {
    final Duration? max = widget.maxDuration;
    if (max == null || max.inMilliseconds == 0) return 0.0;
    final double progress =
        widget.recordingDuration.inMilliseconds / max.inMilliseconds;
    return progress.clamp(0.0, 1.0);
  }

  // ─────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // We use white/red directly — this is camera UI which always
    // renders over the live preview (always dark background).
    const Color ringColor = Colors.white;
    const Color recordingColor = Color(0xFFFF3B30);
    const double outerSize = 80;
    const double innerSize = 62;

    return GestureDetector(
      onTapDown: widget.enabled ? (_) => _scaleController.forward() : null,
      onTapUp: widget.enabled
          ? (_) {
              _scaleController.reverse();
              if (widget.isRecording) {
                widget.onStopRecording();
              } else {
                widget.onCapture();
              }
            }
          : null,
      onTapCancel: () => _scaleController.reverse(),
      onLongPress: widget.enabled && !widget.isRecording
          ? () {
              _scaleController.reverse();
              widget.onStartRecording();
            }
          : null,
      child: ScaleTransition(
        scale: _scaleAnim,
        child: SizedBox(
          width: outerSize,
          height: outerSize,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // ── Arc ring ──────────────────────────────
              CustomPaint(
                size: const Size(outerSize, outerSize),
                painter: _ArcRingPainter(
                  progress: _arcProgress,
                  isRecording: widget.isRecording,
                  ringColor: ringColor,
                  recordingColor: recordingColor,
                ),
              ),

              // ── Inner button ──────────────────────────
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                width: widget.isRecording ? innerSize * 0.55 : innerSize,
                height: widget.isRecording ? innerSize * 0.55 : innerSize,
                decoration: BoxDecoration(
                  color: widget.isRecording ? recordingColor : Colors.white,
                  borderRadius: BorderRadius.circular(
                    widget.isRecording ? 8 : innerSize / 2,
                  ),
                ),
                child: widget.isRecording
                    ? ScaleTransition(
                        scale: _pulseAnim,
                        child: Container(
                          decoration: BoxDecoration(
                            color: recordingColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Arc ring painter
// ─────────────────────────────────────────────────────────────

class _ArcRingPainter extends CustomPainter {
  final double progress;
  final bool isRecording;
  final Color ringColor;
  final Color recordingColor;

  const _ArcRingPainter({
    required this.progress,
    required this.isRecording,
    required this.ringColor,
    required this.recordingColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width / 2;
    final double cy = size.height / 2;
    final double radius = (size.width / 2) - 3;

    final Paint trackPaint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final Paint arcPaint = Paint()
      ..color = isRecording ? recordingColor : ringColor
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final Rect rect = Rect.fromCircle(
      center: Offset(cx, cy),
      radius: radius,
    );

    // ── Track (full circle, dimmed) ──────────────────────
    canvas.drawCircle(Offset(cx, cy), radius, trackPaint);

    // ── Arc (progress / static full ring) ────────────────
    if (isRecording && progress > 0) {
      // Depleting arc: starts full, shrinks as recording progresses
      final double sweepAngle = (1.0 - progress) * 2 * math.pi;
      canvas.drawArc(
        rect,
        -math.pi / 2, // start at top
        sweepAngle,
        false,
        arcPaint,
      );
    } else if (!isRecording) {
      // Static full ring when idle
      canvas.drawCircle(Offset(cx, cy), radius, arcPaint);
    }
  }

  @override
  bool shouldRepaint(_ArcRingPainter old) =>
      old.progress != progress || old.isRecording != isRecording;
}
