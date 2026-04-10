import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../core/constants/nova_constants.dart';
import '../../core/extensions/context_extensions.dart';
import '../controllers/editor_controller.dart';
import '../theme/nova_picker_theme.dart';
import 'crop_painter.dart';

/// Full-screen image cropper.
class ImageCropperScreen extends StatefulWidget {
  /// Raw image bytes to crop.
  final List<int> imageBytes;

  /// The editor controller that owns crop state.
  final EditorController controller;

  /// Called when the user confirms the crop.
  final VoidCallback onConfirm;

  /// Called when the user cancels.
  final VoidCallback onCancel;

  const ImageCropperScreen({
    super.key,
    required this.imageBytes,
    required this.controller,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  State<ImageCropperScreen> createState() => _ImageCropperScreenState();
}

class _ImageCropperScreenState extends State<ImageCropperScreen> {
  // ── Crop rect in canvas coordinates ──────────────────────
  Rect _cropRect = Rect.zero;
  Size _canvasSize = Size.zero;
  bool _isInitialised = false;

  // ── Drag state ────────────────────────────────────────────
  CropHandle _activeHandle = CropHandle.none;
  Offset _dragStart = Offset.zero;
  Rect _cropRectAtDragStart = Rect.zero;
  bool _isDragging = false;

  // ── Current snapshot ──────────────────────────────────────

  @override
  void initState() {
    super.initState();
    final EditorState state = widget.controller.state;
    if (state is EditorReady) {}
  }

  // ─────────────────────────────────────────────────────────
  // Initialise crop rect from canvas size
  // ─────────────────────────────────────────────────────────

  void _initialiseCropRect(Size canvasSize) {
    if (_isInitialised && _canvasSize == canvasSize) return;
    _canvasSize = canvasSize;
    _isInitialised = true;

    final EditorState state = widget.controller.state;
    if (state is! EditorReady) return;

    final CropRect saved = state.snapshot.cropRect;
    if (saved.isFull) {
      // Default: full canvas inset by 16px
      const double inset = 0;
      _cropRect = Rect.fromLTRB(
        canvasSize.width * inset,
        canvasSize.height * inset,
        canvasSize.width * (1 - inset),
        canvasSize.height * (1 - inset),
      );
    } else {
      // Restore from saved normalised rect
      _cropRect = Rect.fromLTRB(
        saved.left * canvasSize.width,
        saved.top * canvasSize.height,
        saved.right * canvasSize.width,
        saved.bottom * canvasSize.height,
      );
    }

    _applyAspectRatio(state.snapshot.cropRatio);
  }

  // ─────────────────────────────────────────────────────────
  // Aspect ratio enforcement
  // ─────────────────────────────────────────────────────────

  void _applyAspectRatio(NovaAspectRatio ratio) {
    final double? r = ratio.ratio;
    if (r == null) return; // free / full — no constraint

    final double cx = _cropRect.center.dx;
    final double cy = _cropRect.center.dy;
    final double currentW = _cropRect.width;
    final double currentH = currentW / r;

    _cropRect = Rect.fromCenter(
      center: Offset(cx, cy),
      width: currentW,
      height: currentH,
    );
    _clampCropRect();
  }

  void _clampCropRect() {
    const double minSize = 48.0;
    double left = _cropRect.left.clamp(0, _canvasSize.width - minSize);
    double top = _cropRect.top.clamp(0, _canvasSize.height - minSize);
    double right = _cropRect.right.clamp(left + minSize, _canvasSize.width);
    double bottom = _cropRect.bottom.clamp(top + minSize, _canvasSize.height);
    _cropRect = Rect.fromLTRB(left, top, right, bottom);
  }

  // ─────────────────────────────────────────────────────────
  // Drag handlers
  // ─────────────────────────────────────────────────────────

  void _onPanStart(DragStartDetails details) {
    final Offset pos = details.localPosition;
    final CropHandle handle = hitTestCropHandle(
      point: pos,
      cropRect: _cropRect,
    );
    if (handle == CropHandle.none) return;

    setState(() {
      _activeHandle = handle;
      _dragStart = pos;
      _cropRectAtDragStart = _cropRect;
      _isDragging = true;
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_activeHandle == CropHandle.none) return;

    final Offset delta = details.localPosition - _dragStart;
    Rect r = _cropRectAtDragStart;
    const double minSize = 48.0;

    setState(() {
      switch (_activeHandle) {
        case CropHandle.topLeft:
          r = Rect.fromLTRB(
            (r.left + delta.dx).clamp(0, r.right - minSize),
            (r.top + delta.dy).clamp(0, r.bottom - minSize),
            r.right,
            r.bottom,
          );
        case CropHandle.topRight:
          r = Rect.fromLTRB(
            r.left,
            (r.top + delta.dy).clamp(0, r.bottom - minSize),
            (r.right + delta.dx).clamp(r.left + minSize, _canvasSize.width),
            r.bottom,
          );
        case CropHandle.bottomLeft:
          r = Rect.fromLTRB(
            (r.left + delta.dx).clamp(0, r.right - minSize),
            r.top,
            r.right,
            (r.bottom + delta.dy).clamp(r.top + minSize, _canvasSize.height),
          );
        case CropHandle.bottomRight:
          r = Rect.fromLTRB(
            r.left,
            r.top,
            (r.right + delta.dx).clamp(r.left + minSize, _canvasSize.width),
            (r.bottom + delta.dy).clamp(r.top + minSize, _canvasSize.height),
          );
        case CropHandle.topEdge:
          r = Rect.fromLTRB(
            r.left,
            (r.top + delta.dy).clamp(0, r.bottom - minSize),
            r.right,
            r.bottom,
          );
        case CropHandle.bottomEdge:
          r = Rect.fromLTRB(
            r.left,
            r.top,
            r.right,
            (r.bottom + delta.dy).clamp(r.top + minSize, _canvasSize.height),
          );
        case CropHandle.leftEdge:
          r = Rect.fromLTRB(
            (r.left + delta.dx).clamp(0, r.right - minSize),
            r.top,
            r.right,
            r.bottom,
          );
        case CropHandle.rightEdge:
          r = Rect.fromLTRB(
            r.left,
            r.top,
            (r.right + delta.dx).clamp(r.left + minSize, _canvasSize.width),
            r.bottom,
          );
        case CropHandle.interior:
          final double dx =
              delta.dx.clamp(-r.left, _canvasSize.width - r.right);
          final double dy =
              delta.dy.clamp(-r.top, _canvasSize.height - r.bottom);
          r = r.translate(dx, dy);
        case CropHandle.none:
          break;
      }

      // Enforce aspect ratio during drag
      final EditorState state = widget.controller.state;
      if (state is EditorReady) {
        final double? ratio = state.snapshot.cropRatio.ratio;
        if (ratio != null) {
          final double newH = r.width / ratio;
          r = Rect.fromLTWH(r.left, r.top, r.width, newH);
        }
      }

      _cropRect = r;
    });
  }

  void _onPanEnd(DragEndDetails details) {
    setState(() {
      _isDragging = false;
      _activeHandle = CropHandle.none;
    });
    _commitCropRect();
  }

  void _commitCropRect() {
    if (_canvasSize == Size.zero) return;
    final CropRect normalised = CropRect(
      left: _cropRect.left / _canvasSize.width,
      top: _cropRect.top / _canvasSize.height,
      right: _cropRect.right / _canvasSize.width,
      bottom: _cropRect.bottom / _canvasSize.height,
    );
    widget.controller.setCropRect(normalised);
  }

  // ─────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final NovaPickerTheme theme = context.novaTheme;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Column(
        children: [
          // ── Top bar ──────────────────────────────────────
          _TopBar(
            theme: theme,
            onCancel: widget.onCancel,
            onConfirm: () {
              _commitCropRect();
              widget.onConfirm();
            },
          ),

          // ── Canvas ───────────────────────────────────────
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final Size canvasSize = Size(
                  constraints.maxWidth,
                  constraints.maxHeight,
                );
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    setState(() => _initialiseCropRect(canvasSize));
                  }
                });

                return GestureDetector(
                  onPanStart: _onPanStart,
                  onPanUpdate: _onPanUpdate,
                  onPanEnd: _onPanEnd,
                  child: Stack(
                    children: [
                      // ── Image ─────────────────────────
                      StreamBuilder<EditorState>(
                        stream: widget.controller.stream,
                        initialData: widget.controller.state,
                        builder: (context, snapshot) {
                          final EditorState state =
                              snapshot.data ?? const EditorInitial();
                          if (state is! EditorReady) {
                            return const SizedBox.shrink();
                          }
                          return Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.identity()
                              ..rotateZ(state.snapshot.rotationQuarterTurns *
                                  1.5707963)
                              ..scale(
                                state.snapshot.isFlippedHorizontal ? -1.0 : 1.0,
                                state.snapshot.isFlippedVertical ? -1.0 : 1.0,
                              ),
                            child: Image.memory(
                              Uint8List.fromList(widget.imageBytes),
                              fit: BoxFit.contain,
                              width: canvasSize.width,
                              height: canvasSize.height,
                            ),
                          );
                        },
                      ),

                      // ── Crop overlay ──────────────────
                      if (_isInitialised)
                        CustomPaint(
                          size: canvasSize,
                          painter: CropPainter(
                            cropRect: _cropRect,
                            showGrid: _isDragging,
                            accentColor: theme.primaryColor,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),

          // ── Bottom toolbar ───────────────────────────────
          _BottomToolbar(
            controller: widget.controller,
            theme: theme,
            onAspectRatioChanged: (ratio) {
              widget.controller.setCropRatio(ratio);
              setState(() => _applyAspectRatio(ratio));
            },
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Top bar
// ─────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  final NovaPickerTheme theme;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  const _TopBar({
    required this.theme,
    required this.onCancel,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: onCancel,
              child: Text(
                'Cancel',
                style: TextStyle(color: theme.subTextColor, fontSize: 16),
              ),
            ),
            Text(
              'Crop',
              style: TextStyle(
                color: theme.textColor,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextButton(
              onPressed: onConfirm,
              child: Text(
                'Done',
                style: TextStyle(
                  color: theme.primaryColor,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Bottom toolbar
// ─────────────────────────────────────────────────────────────

class _BottomToolbar extends StatelessWidget {
  final EditorController controller;
  final NovaPickerTheme theme;
  final void Function(NovaAspectRatio) onAspectRatioChanged;

  static const List<NovaAspectRatio> _ratios = [
    NovaAspectRatio.free,
    NovaAspectRatio.square,
    NovaAspectRatio.ratio4x3,
    NovaAspectRatio.ratio3x4,
    NovaAspectRatio.ratio16x9,
    NovaAspectRatio.ratio9x16,
  ];

  const _BottomToolbar({
    required this.controller,
    required this.theme,
    required this.onAspectRatioChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        color: Colors.black,
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: StreamBuilder<EditorState>(
          stream: controller.stream,
          initialData: controller.state,
          builder: (context, snapshot) {
            final EditorState state = snapshot.data ?? const EditorInitial();
            if (state is! EditorReady) return const SizedBox.shrink();

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Rotate / flip ────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _ToolbarButton(
                      icon: Icons.rotate_90_degrees_ccw_rounded,
                      label: 'Rotate',
                      onTap: controller.rotate90,
                    ),
                    _ToolbarButton(
                      icon: Icons.flip_rounded,
                      label: 'Flip H',
                      onTap: controller.flipHorizontal,
                    ),
                    _ToolbarButton(
                      icon: Icons.flip_rounded,
                      label: 'Flip V',
                      onTap: controller.flipVertical,
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // ── Aspect ratio pills ───────────────────
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _ratios.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final NovaAspectRatio ratio = _ratios[index];
                      final bool isActive = state.snapshot.cropRatio == ratio;
                      return GestureDetector(
                        onTap: () => onAspectRatioChanged(ratio),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color:
                                isActive ? theme.primaryColor : Colors.white12,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(
                            ratio.label,
                            style: TextStyle(
                              color: isActive
                                  ? theme.onPrimaryColor
                                  : Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Toolbar button
// ─────────────────────────────────────────────────────────────

class _ToolbarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ToolbarButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 26),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
