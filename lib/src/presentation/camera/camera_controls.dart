import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/constants/nova_constants.dart';
import '../../core/extensions/context_extensions.dart';

// ─────────────────────────────────────────────────────────────
// Flash button
// ─────────────────────────────────────────────────────────────

/// Cycles through flash modes: Off → On → Auto → Torch.
class FlashButton extends StatelessWidget {
  final NovaFlashMode mode;
  final VoidCallback onTap;
  final bool hapticsEnabled;

  const FlashButton({
    super.key,
    required this.mode,
    required this.onTap,
    this.hapticsEnabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return _CameraControlButton(
      icon: _iconFor(mode),
      label: _labelFor(mode),
      onTap: () {
        if (hapticsEnabled) context.hapticLight();
        onTap();
      },
    );
  }

  IconData _iconFor(NovaFlashMode mode) => switch (mode) {
        NovaFlashMode.off => Icons.flash_off_rounded,
        NovaFlashMode.on => Icons.flash_on_rounded,
        NovaFlashMode.auto => Icons.flash_auto_rounded,
        NovaFlashMode.torch => Icons.highlight_rounded,
      };

  String _labelFor(NovaFlashMode mode) => switch (mode) {
        NovaFlashMode.off => 'Off',
        NovaFlashMode.on => 'On',
        NovaFlashMode.auto => 'Auto',
        NovaFlashMode.torch => 'Torch',
      };
}

// ─────────────────────────────────────────────────────────────
// Lens flip button (3D Y-axis flip animation)
// ─────────────────────────────────────────────────────────────

/// Lens flip button with a 3D Y-axis rotation animation.
class LensFlipButton extends StatefulWidget {
  final NovaCameraLens currentLens;
  final VoidCallback onFlip;
  final bool hapticsEnabled;

  const LensFlipButton({
    super.key,
    required this.currentLens,
    required this.onFlip,
    this.hapticsEnabled = true,
  });

  @override
  State<LensFlipButton> createState() => _LensFlipButtonState();
}

class _LensFlipButtonState extends State<LensFlipButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _rotation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _rotation = Tween<double>(begin: 0, end: math.pi).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutBack),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTap() {
    if (widget.hapticsEnabled) context.hapticMedium();
    _controller.forward(from: 0);
    widget.onFlip();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _onTap,
      child: AnimatedBuilder(
        animation: _rotation,
        builder: (context, child) {
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(_rotation.value),
            child: child,
          );
        },
        child: _CameraControlButton(
          icon: Icons.flip_camera_ios_rounded,
          label: widget.currentLens == NovaCameraLens.rear ? 'Front' : 'Rear',
          onTap: () {},
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Self-timer button
// ─────────────────────────────────────────────────────────────

class SelfTimerButton extends StatelessWidget {
  final NovaSelfTimer timer;
  final VoidCallback onTap;
  final bool hapticsEnabled;

  const SelfTimerButton({
    super.key,
    required this.timer,
    required this.onTap,
    this.hapticsEnabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return _CameraControlButton(
      icon: Icons.timer_outlined,
      label: _labelFor(timer),
      isActive: timer != NovaSelfTimer.off,
      onTap: () {
        if (hapticsEnabled) context.hapticLight();
        onTap();
      },
    );
  }

  String _labelFor(NovaSelfTimer t) => switch (t) {
        NovaSelfTimer.off => 'Off',
        NovaSelfTimer.threeSeconds => '3s',
        NovaSelfTimer.fiveSeconds => '5s',
        NovaSelfTimer.tenSeconds => '10s',
      };
}

// ─────────────────────────────────────────────────────────────
// Aspect ratio selector
// ─────────────────────────────────────────────────────────────

/// Horizontal scrollable aspect ratio pill selector.
class AspectRatioSelector extends StatelessWidget {
  final NovaAspectRatio selected;
  final void Function(NovaAspectRatio ratio) onSelected;
  final bool hapticsEnabled;

  static const List<NovaAspectRatio> _ratios = [
    NovaAspectRatio.full,
    NovaAspectRatio.ratio16x9,
    NovaAspectRatio.ratio4x3,
    NovaAspectRatio.square,
  ];

  const AspectRatioSelector({
    super.key,
    required this.selected,
    required this.onSelected,
    this.hapticsEnabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _ratios.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final NovaAspectRatio ratio = _ratios[index];
          final bool isActive = ratio == selected;
          return GestureDetector(
            onTap: () {
              if (hapticsEnabled) context.hapticSelection();
              onSelected(ratio);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: isActive
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                ratio.label,
                style: TextStyle(
                  color: isActive ? Colors.black : Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Grid toggle button
// ─────────────────────────────────────────────────────────────

class GridToggleButton extends StatelessWidget {
  final bool showGrid;
  final VoidCallback onTap;
  final bool hapticsEnabled;

  const GridToggleButton({
    super.key,
    required this.showGrid,
    required this.onTap,
    this.hapticsEnabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return _CameraControlButton(
      icon: Icons.grid_3x3_rounded,
      label: 'Grid',
      isActive: showGrid,
      onTap: () {
        if (hapticsEnabled) context.hapticSelection();
        onTap();
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Recording timer display
// ─────────────────────────────────────────────────────────────

/// Live recording timer shown at the top of the camera screen.
/// Shows an animated red dot + elapsed time.
class RecordingTimerDisplay extends StatefulWidget {
  final Duration duration;

  const RecordingTimerDisplay({super.key, required this.duration});

  @override
  State<RecordingTimerDisplay> createState() => _RecordingTimerDisplayState();
}

class _RecordingTimerDisplayState extends State<RecordingTimerDisplay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dotController;
  late final Animation<double> _dotOpacity;

  @override
  void initState() {
    super.initState();
    _dotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..repeat(reverse: true);
    _dotOpacity = Tween<double>(begin: 0.2, end: 1.0).animate(
      CurvedAnimation(parent: _dotController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _dotController.dispose();
    super.dispose();
  }

  String _format(Duration d) {
    final int minutes = d.inMinutes.remainder(60);
    final int seconds = d.inSeconds.remainder(60);
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: _dotOpacity,
            child: Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: Color(0xFFFF3B30),
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            _format(widget.duration),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Self-timer countdown overlay
// ─────────────────────────────────────────────────────────────

/// Full-screen countdown overlay shown during self-timer.
class SelfTimerCountdownOverlay extends StatefulWidget {
  final int secondsRemaining;

  const SelfTimerCountdownOverlay({
    super.key,
    required this.secondsRemaining,
  });

  @override
  State<SelfTimerCountdownOverlay> createState() =>
      _SelfTimerCountdownOverlayState();
}

class _SelfTimerCountdownOverlayState extends State<SelfTimerCountdownOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..forward();
    _scale = Tween<double>(begin: 1.5, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.5),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black38,
      child: Center(
        child: FadeTransition(
          opacity: _opacity,
          child: ScaleTransition(
            scale: _scale,
            child: Text(
              '${widget.secondsRemaining}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 120,
                fontWeight: FontWeight.w200,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Generic control button
// ─────────────────────────────────────────────────────────────

class _CameraControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;

  const _CameraControlButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isActive
                  ? Colors.white.withValues(alpha: 0.25)
                  : Colors.black38,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
