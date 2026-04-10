import 'package:flutter/material.dart';
import '../../core/extensions/context_extensions.dart';
import '../../domain/entities/media_asset.dart';
import '../controllers/editor_controller.dart';
import '../theme/nova_picker_theme.dart';
import 'trimmer_painter.dart';

/// Full-screen video trimmer.
///
/// Renders the frame strip + trim handles. Delegates all
/// trim state to [EditorController].
class VideoTrimmerScreen extends StatefulWidget {
  final MediaAsset asset;
  final EditorController controller;

  /// Pre-fetched video frame thumbnails.
  final List<List<int>> frames;

  /// Called when the user confirms the trim.
  final VoidCallback onConfirm;

  /// Called when the user cancels.
  final VoidCallback onCancel;

  const VideoTrimmerScreen({
    super.key,
    required this.asset,
    required this.controller,
    required this.frames,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  State<VideoTrimmerScreen> createState() => _VideoTrimmerScreenState();
}

class _VideoTrimmerScreenState extends State<VideoTrimmerScreen> {
  // ── Normalised trim positions (0.0–1.0) ───────────────────
  double _trimStart = 0.0;
  double _trimEnd = 1.0;

  // ── Playhead ──────────────────────────────────────────────
  double _playhead = 0.0;

  // ── Drag state ────────────────────────────────────────────
  TrimHandle _activeHandle = TrimHandle.none;
  double _trackWidth = 0.0;

  // ── Total duration ────────────────────────────────────────
  Duration get _totalDuration => widget.asset.duration ?? Duration.zero;

  Duration get _trimStartDuration => _totalDuration * _trimStart;

  Duration get _trimEndDuration => _totalDuration * _trimEnd;

  Duration get _selectedDuration => _trimEndDuration - _trimStartDuration;

  @override
  void initState() {
    super.initState();
    final EditorState state = widget.controller.state;
    if (state is EditorReady) {
      final Duration total = _totalDuration;
      if (total.inMilliseconds > 0) {
        _trimStart =
            state.snapshot.trimStart.inMilliseconds / total.inMilliseconds;
        _trimEnd = state.snapshot.trimEnd.inMilliseconds / total.inMilliseconds;
      }
    }
  }

  // ─────────────────────────────────────────────────────────
  // Drag handlers
  // ─────────────────────────────────────────────────────────

  void _onPanStart(DragStartDetails details) {
    final double localX = details.localPosition.dx;
    _activeHandle = hitTestTrimHandle(
      localX: localX,
      trimStart: _trimStart,
      trimEnd: _trimEnd,
      trackWidth: _trackWidth,
    );
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_activeHandle == TrimHandle.none) return;
    if (_trackWidth == 0) return;

    final double delta = details.delta.dx / _trackWidth;
    const double minGap = 0.05; // 5% minimum clip length

    setState(() {
      switch (_activeHandle) {
        case TrimHandle.left:
          _trimStart = (_trimStart + delta).clamp(0.0, _trimEnd - minGap);
          _playhead = _trimStart;
        case TrimHandle.right:
          _trimEnd = (_trimEnd + delta).clamp(_trimStart + minGap, 1.0);
          _playhead = _trimEnd;
        case TrimHandle.none:
          break;
      }
    });
  }

  void _onPanEnd(DragEndDetails details) {
    _activeHandle = TrimHandle.none;
    _commitTrim();
  }

  void _commitTrim() {
    final Duration total = _totalDuration;
    widget.controller.setTrimStart(total * _trimStart);
    widget.controller.setTrimEnd(total * _trimEnd);
  }

  // ─────────────────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────────────────

  String _formatDuration(Duration d) {
    final int minutes = d.inMinutes.remainder(60);
    final int seconds = d.inSeconds.remainder(60);
    final int tenths = (d.inMilliseconds.remainder(1000) / 100).floor();
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}.$tenths';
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
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: widget.onCancel,
                    child: Text(
                      'Cancel',
                      style: TextStyle(color: theme.subTextColor, fontSize: 15),
                    ),
                  ),
                  Text(
                    'Trim',
                    style: TextStyle(
                      color: theme.textColor,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      _commitTrim();
                      widget.onConfirm();
                    },
                    child: Text(
                      'Done',
                      style: TextStyle(
                        color: theme.primaryColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Video preview placeholder ─────────────────────
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.play_circle_outline_rounded,
                    color: Colors.white24,
                    size: 72,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Video Preview',
                    style: TextStyle(
                      color: theme.subTextColor,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Duration readout ──────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDuration(_trimStartDuration),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: theme.primaryColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _formatDuration(_selectedDuration),
                    style: TextStyle(
                      color: theme.primaryColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Text(
                  _formatDuration(_trimEndDuration),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),

          // ── Trimmer track ─────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: LayoutBuilder(
              builder: (context, constraints) {
                _trackWidth = constraints.maxWidth;
                const double trackHeight = 64;

                return GestureDetector(
                  onPanStart: _onPanStart,
                  onPanUpdate: _onPanUpdate,
                  onPanEnd: _onPanEnd,
                  child: SizedBox(
                    height: trackHeight,
                    width: _trackWidth,
                    child: Stack(
                      children: [
                        // ── Frame thumbnails ─────────────
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: FrameStrip(
                              frames: widget.frames,
                              height: trackHeight,
                            ),
                          ),
                        ),

                        // ── Trim overlay ─────────────────
                        Positioned.fill(
                          child: CustomPaint(
                            painter: TrimmerPainter(
                              frames: widget.frames,
                              trimStart: _trimStart,
                              trimEnd: _trimEnd,
                              playhead: _playhead,
                              accentColor: theme.primaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // ── Bottom safe area ──────────────────────────────
          SizedBox(height: context.bottomSafeArea + 8),
        ],
      ),
    );
  }
}
