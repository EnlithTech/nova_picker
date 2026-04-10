import 'package:flutter/material.dart';
import '../../core/constants/nova_constants.dart';
import '../../core/extensions/context_extensions.dart';
import '../../domain/entities/media_asset.dart';
import '../controllers/editor_controller.dart';
import '../theme/nova_picker_theme.dart';
import 'draw_painter.dart';
import 'text_overlay_widget.dart';
import 'trimmer_painter.dart';
import '../../config/edit_options.dart';

// ─────────────────────────────────────────────────────────────
// Video editor tabs
// ─────────────────────────────────────────────────────────────

enum _VideoEditorTab { trim, text, draw, audio, speed }

/// The full video editor screen.
class VideoEditorScreen extends StatefulWidget {
  final MediaAsset asset;
  final EditorController controller;

  /// Pre-fetched video frame thumbnails for the trimmer.
  final List<List<int>> frames;

  /// Called when the user confirms and export succeeds.
  final void Function(MediaAsset exportedAsset) onConfirm;

  /// Called when the user cancels.
  final VoidCallback onCancel;
  final EditOptions options;

  const VideoEditorScreen({
    super.key,
    required this.asset,
    required this.controller,
    required this.frames,
    required this.onConfirm,
    required this.onCancel,
    this.options = const EditOptions(),
  });

  @override
  State<VideoEditorScreen> createState() => _VideoEditorScreenState();
}

class _VideoEditorScreenState extends State<VideoEditorScreen> {
  _VideoEditorTab _activeTab = _VideoEditorTab.trim;
  String? _selectedOverlayId;

  @override
  void initState() {
    super.initState();
    widget.controller.initialise(widget.asset);
  }

  // ─────────────────────────────────────────────────────────
  // Export
  // ─────────────────────────────────────────────────────────

  Future<void> _onConfirm() async {
    await widget.controller.exportVideo();
    final EditorState state = widget.controller.state;
    if (state is EditorExportSuccess && mounted) {
      widget.onConfirm(state.exportedAsset);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Text overlay
  // ─────────────────────────────────────────────────────────

  Future<void> _onAddText(BuildContext context) async {
    final TextOverlayConfig? config = await showTextOverlayDialog(
      context: context,
    );
    if (config == null) return;
    final String id = 'text_${DateTime.now().millisecondsSinceEpoch}';
    widget.controller.addTextOverlay(
      TextOverlay(
        id: id,
        text: config.text,
        color: config.color,
        fontSize: config.fontSize,
        position: const Offset(0.5, 0.3),
        hasShadow: config.hasShadow,
      ),
    );
    setState(() => _selectedOverlayId = id);
  }

  // ─────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final NovaPickerTheme theme = context.novaTheme;

    return Scaffold(
      backgroundColor: Colors.black,
      body: StreamBuilder<EditorState>(
        stream: widget.controller.stream,
        initialData: widget.controller.state,
        builder: (context, snapshot) {
          final EditorState state = snapshot.data ?? const EditorInitial();

          // ── Export loading overlay ──────────────────
          if (state is EditorReady && state.isExporting) {
            return _ExportingView(theme: theme);
          }

          if (state is! EditorReady) {
            return Center(
              child: CircularProgressIndicator(
                color: theme.primaryColor,
                strokeWidth: 2,
              ),
            );
          }

          return Column(
            children: [
              // ── Top bar ───────────────────────────
              _TopBar(
                state: state,
                theme: theme,
                onCancel: widget.onCancel,
                onUndo: widget.controller.undo,
                onRedo: widget.controller.redo,
                onConfirm: _onConfirm,
              ),

              // ── Video preview + overlays ──────────
              Expanded(
                child: _VideoPreviewLayer(
                  state: state,
                  activeTab: _activeTab,
                  selectedOverlayId: _selectedOverlayId,
                  controller: widget.controller,
                  onOverlaySelected: (id) =>
                      setState(() => _selectedOverlayId = id),
                  onOverlayUpdated: widget.controller.updateTextOverlay,
                  onOverlayDeleted: (id) {
                    widget.controller.removeTextOverlay(id);
                    setState(() => _selectedOverlayId = null);
                  },
                ),
              ),

              // ── Tab panel ─────────────────────────
              _TabPanel(
                state: state,
                activeTab: _activeTab,
                asset: widget.asset,
                frames: widget.frames,
                theme: theme,
                controller: widget.controller,
                options: widget.options,
                onTabChanged: (tab) => setState(() => _activeTab = tab),
                onAddText: () => _onAddText(context),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Top bar
// ─────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  final EditorReady state;
  final NovaPickerTheme theme;
  final VoidCallback onCancel;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onConfirm;

  const _TopBar({
    required this.state,
    required this.theme,
    required this.onCancel,
    required this.onUndo,
    required this.onRedo,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            TextButton(
              onPressed: onCancel,
              child: Text('Cancel',
                  style: TextStyle(color: theme.subTextColor, fontSize: 15)),
            ),
            const Spacer(),
            IconButton(
              onPressed: state.canUndo ? onUndo : null,
              icon: Icon(
                Icons.undo_rounded,
                color: state.canUndo
                    ? theme.iconColor
                    : theme.iconColor.withValues(alpha: 0.3),
              ),
            ),
            IconButton(
              onPressed: state.canRedo ? onRedo : null,
              icon: Icon(
                Icons.redo_rounded,
                color: state.canRedo
                    ? theme.iconColor
                    : theme.iconColor.withValues(alpha: 0.3),
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: onConfirm,
              child: Text(
                'Export',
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
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Video preview layer
// ─────────────────────────────────────────────────────────────

class _VideoPreviewLayer extends StatelessWidget {
  final EditorReady state;
  final _VideoEditorTab activeTab;
  final String? selectedOverlayId;
  final EditorController controller;
  final void Function(String id) onOverlaySelected;
  final void Function(TextOverlay overlay) onOverlayUpdated;
  final void Function(String id) onOverlayDeleted;

  const _VideoPreviewLayer({
    required this.state,
    required this.activeTab,
    required this.selectedOverlayId,
    required this.controller,
    required this.onOverlaySelected,
    required this.onOverlayUpdated,
    required this.onOverlayDeleted,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final Size canvasSize =
            Size(constraints.maxWidth, constraints.maxHeight);

        return Stack(
          children: [
            // ── Video preview placeholder ─────────────
            const Positioned.fill(
              child: _VideoPlaceholder(),
            ),

            // ── Draw canvas ───────────────────────────
            if (activeTab == _VideoEditorTab.draw)
              Positioned.fill(
                child: DrawCanvas(
                  strokes: state.snapshot.drawStrokes,
                  activePoints: controller.activeStrokePoints,
                  color: Colors.white,
                  strokeWidth: 4.0,
                  isEraser: false,
                  onStrokeStart: controller.beginStroke,
                  onStrokeUpdate: controller.continueStroke,
                  onStrokeEnd: controller.endStroke,
                ),
              ),

            // ── Text overlays ─────────────────────────
            if (state.snapshot.textOverlays.isNotEmpty)
              Positioned.fill(
                child: TextOverlayLayer(
                  overlays: state.snapshot.textOverlays,
                  canvasSize: canvasSize,
                  selectedOverlayId: selectedOverlayId,
                  onOverlayUpdated: onOverlayUpdated,
                  onOverlaySelected: onOverlaySelected,
                  onOverlayDeleted: onOverlayDeleted,
                ),
              ),

            // ── Mute indicator ────────────────────────
            if (state.snapshot.isMuted)
              const Positioned(
                top: 12,
                right: 12,
                child: Icon(Icons.volume_off_rounded,
                    color: Colors.white70, size: 22),
              ),
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Tab panel
// ─────────────────────────────────────────────────────────────

class _TabPanel extends StatelessWidget {
  final EditorReady state;
  final _VideoEditorTab activeTab;
  final MediaAsset asset;
  final List<List<int>> frames;
  final NovaPickerTheme theme;
  final EditorController controller;
  final EditOptions options;
  final void Function(_VideoEditorTab) onTabChanged;
  final VoidCallback onAddText;

  const _TabPanel({
    required this.state,
    required this.activeTab,
    required this.asset,
    required this.frames,
    required this.theme,
    required this.controller,
    required this.options,
    required this.onTabChanged,
    required this.onAddText,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        color: theme.surfaceColor,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Tab content ──────────────────────────
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: _buildTabContent(context),
            ),

            // ── Tab bar ──────────────────────────────
            _VideoTabBar(
              activeTab: activeTab,
              theme: theme,
              options: options,
              onTabChanged: onTabChanged,
              onAddText: onAddText,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabContent(BuildContext context) {
    switch (activeTab) {
      case _VideoEditorTab.trim:
        return _TrimPanel(
          key: const ValueKey('trim'),
          state: state,
          asset: asset,
          frames: frames,
          theme: theme,
          controller: controller,
        );

      case _VideoEditorTab.audio:
        return _AudioPanel(
          key: const ValueKey('audio'),
          isMuted: state.snapshot.isMuted,
          volume: state.snapshot.volume,
          theme: theme,
          onMuteToggle: controller.toggleMute,
          onVolumeChanged: controller.setVolume,
        );

      case _VideoEditorTab.speed:
        return _SpeedPanel(
          key: const ValueKey('speed'),
          selected: state.snapshot.playbackSpeed,
          theme: theme,
          onSpeedSelected: controller.setPlaybackSpeed,
        );

      case _VideoEditorTab.draw:
        return DrawToolbar(
          key: const ValueKey('draw'),
          selectedColor: Colors.white,
          strokeWidth: 4.0,
          isEraser: false,
          onColorChanged: controller.setDrawColor,
          onStrokeWidthChanged: controller.setDrawStrokeWidth,
          onToolChanged: controller.setEraser,
          onUndo: controller.undo,
          canUndo: state.canUndo,
        );

      case _VideoEditorTab.text:
        return const SizedBox.shrink();
    }
  }
}

// ─────────────────────────────────────────────────────────────
// Trim panel — draggable handles
// ─────────────────────────────────────────────────────────────

class _TrimPanel extends StatefulWidget {
  final EditorReady state;
  final MediaAsset asset;
  final List<List<int>> frames;
  final NovaPickerTheme theme;
  final EditorController controller;

  const _TrimPanel({
    super.key,
    required this.state,
    required this.asset,
    required this.frames,
    required this.theme,
    required this.controller,
  });

  @override
  State<_TrimPanel> createState() => _TrimPanelState();
}

class _TrimPanelState extends State<_TrimPanel> {
  TrimHandle _activeHandle = TrimHandle.none;
  double _trackWidth = 0;

  Duration get _totalDuration =>
      widget.asset.duration ?? const Duration(seconds: 1);

  @override
  Widget build(BuildContext context) {
    final EditorSnapshot snap = widget.state.snapshot;
    final double trimStart =
        snap.trimStart.inMilliseconds / _totalDuration.inMilliseconds;
    final double trimEnd =
        snap.trimEnd.inMilliseconds / _totalDuration.inMilliseconds;

    return SizedBox(
      height: 120,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            _trackWidth = constraints.maxWidth;
            return GestureDetector(
              onHorizontalDragStart: (details) {
                _activeHandle = hitTestTrimHandle(
                  localX: details.localPosition.dx,
                  trimStart: trimStart,
                  trimEnd: trimEnd,
                  trackWidth: _trackWidth,
                );
              },
              onHorizontalDragUpdate: (details) {
                if (_activeHandle == TrimHandle.none) return;
                final double fraction =
                    (details.localPosition.dx / _trackWidth).clamp(0.0, 1.0);
                final Duration position = Duration(
                  milliseconds:
                      (fraction * _totalDuration.inMilliseconds).round(),
                );
                if (_activeHandle == TrimHandle.left) {
                  // Don't allow start >= end − 1 second
                  if (position < snap.trimEnd - const Duration(seconds: 1)) {
                    widget.controller.setTrimStart(position);
                  }
                } else {
                  // Don't allow end <= start + 1 second
                  if (position > snap.trimStart + const Duration(seconds: 1)) {
                    widget.controller.setTrimEnd(position);
                  }
                }
              },
              onHorizontalDragEnd: (_) {
                _activeHandle = TrimHandle.none;
              },
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: FrameStrip(
                      frames: widget.frames,
                      height: 64,
                    ),
                  ),
                  CustomPaint(
                    size: Size(_trackWidth, 64),
                    painter: TrimmerPainter(
                      frames: widget.frames,
                      trimStart: trimStart,
                      trimEnd: trimEnd,
                      playhead: trimStart,
                      accentColor: widget.theme.primaryColor,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Audio panel
// ─────────────────────────────────────────────────────────────

class _AudioPanel extends StatelessWidget {
  final bool isMuted;
  final double volume;
  final NovaPickerTheme theme;
  final VoidCallback onMuteToggle;
  final void Function(double) onVolumeChanged;

  const _AudioPanel({
    super.key,
    required this.isMuted,
    required this.volume,
    required this.theme,
    required this.onMuteToggle,
    required this.onVolumeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: onMuteToggle,
            child: Icon(
              isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              color: isMuted ? theme.errorColor : theme.iconColor,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Slider(
              value: isMuted ? 0.0 : volume,
              min: 0.0,
              max: 1.0,
              onChanged: isMuted ? null : onVolumeChanged,
              activeColor: theme.primaryColor,
              inactiveColor: theme.dividerColor,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            isMuted ? 'Muted' : '${(volume * 100).toInt()}%',
            style: TextStyle(
              color: theme.subTextColor,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Speed panel
// ─────────────────────────────────────────────────────────────

class _SpeedPanel extends StatelessWidget {
  final NovaPlaybackSpeed selected;
  final NovaPickerTheme theme;
  final void Function(NovaPlaybackSpeed) onSpeedSelected;

  const _SpeedPanel({
    super.key,
    required this.selected,
    required this.theme,
    required this.onSpeedSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: NovaPlaybackSpeed.values.map((speed) {
          final bool isActive = speed == selected;
          return GestureDetector(
            onTap: () => onSpeedSelected(speed),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isActive ? theme.primaryColor : theme.surfaceColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isActive ? theme.primaryColor : theme.dividerColor,
                ),
              ),
              child: Text(
                speed.label,
                style: TextStyle(
                  color: isActive ? theme.onPrimaryColor : theme.subTextColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Video tab bar
// ─────────────────────────────────────────────────────────────

class _VideoTabBar extends StatelessWidget {
  final _VideoEditorTab activeTab;
  final NovaPickerTheme theme;
  final EditOptions options;
  final void Function(_VideoEditorTab) onTabChanged;
  final VoidCallback onAddText;

  const _VideoTabBar({
    required this.activeTab,
    required this.theme,
    required this.options,
    required this.onTabChanged,
    required this.onAddText,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        // Trim always shown
        _TabItem(
          icon: Icons.content_cut_rounded,
          label: 'Trim',
          isActive: activeTab == _VideoEditorTab.trim,
          theme: theme,
          onTap: () => onTabChanged(_VideoEditorTab.trim),
        ),
        if (options.enableVideoTextOverlay)
          _TabItem(
            icon: Icons.text_fields_rounded,
            label: 'Text',
            isActive: activeTab == _VideoEditorTab.text,
            theme: theme,
            onTap: onAddText,
          ),
        if (options.enableVideoDrawing)
          _TabItem(
            icon: Icons.draw_outlined,
            label: 'Draw',
            isActive: activeTab == _VideoEditorTab.draw,
            theme: theme,
            onTap: () => onTabChanged(_VideoEditorTab.draw),
          ),
        if (options.enableVolumeControl)
          _TabItem(
            icon: Icons.volume_up_rounded,
            label: 'Audio',
            isActive: activeTab == _VideoEditorTab.audio,
            theme: theme,
            onTap: () => onTabChanged(_VideoEditorTab.audio),
          ),
        if (options.enableSpeedControl)
          _TabItem(
            icon: Icons.speed_rounded,
            label: 'Speed',
            isActive: activeTab == _VideoEditorTab.speed,
            theme: theme,
            onTap: () => onTabChanged(_VideoEditorTab.speed),
          ),
      ],
    );
  }
}

class _TabItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final NovaPickerTheme theme;
  final VoidCallback onTap;

  const _TabItem({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isActive ? theme.primaryColor : theme.subTextColor,
              size: 22,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: isActive ? theme.primaryColor : theme.subTextColor,
                fontSize: 10,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Supporting widgets
// ─────────────────────────────────────────────────────────────

class _VideoPlaceholder extends StatelessWidget {
  const _VideoPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      child: const Center(
        child: Icon(
          Icons.videocam_outlined,
          color: Colors.white12,
          size: 64,
        ),
      ),
    );
  }
}

class _ExportingView extends StatelessWidget {
  final NovaPickerTheme theme;
  const _ExportingView({required this.theme});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(
            color: theme.primaryColor,
            strokeWidth: 2,
          ),
          const SizedBox(height: 16),
          Text(
            'Exporting…',
            style: TextStyle(
              color: theme.subTextColor,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}
