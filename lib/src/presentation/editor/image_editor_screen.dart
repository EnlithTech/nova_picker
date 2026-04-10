import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../config/edit_options.dart';
import '../../core/extensions/context_extensions.dart';
import '../../domain/entities/media_asset.dart';
import '../controllers/editor_controller.dart';
import '../theme/nova_picker_theme.dart';
import 'adjustment_slider.dart';
import 'draw_painter.dart';
import 'filter_strip.dart';
import 'image_cropper_screen.dart';
import 'text_overlay_widget.dart';

// ─────────────────────────────────────────────────────────────
// Editor tabs
// ─────────────────────────────────────────────────────────────

enum _EditorTab { filters, adjust, draw, text, crop }

/// The full image editor screen.
class ImageEditorScreen extends StatefulWidget {
  final MediaAsset asset;
  final List<int> imageBytes;
  final EditorController controller;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final EditOptions options;

  const ImageEditorScreen({
    super.key,
    required this.asset,
    required this.imageBytes,
    required this.controller,
    required this.onConfirm,
    required this.onCancel,
    this.options = const EditOptions(),
  });

  @override
  State<ImageEditorScreen> createState() => _ImageEditorScreenState();
}

class _ImageEditorScreenState extends State<ImageEditorScreen> {
  _EditorTab _activeTab = _EditorTab.filters;
  String? _selectedOverlayId;

  // ── Draw tool state ───────────────────────────────────
  Color _drawColor = Colors.white;
  double _drawStrokeWidth = 4.0;
  bool _isEraser = false;

  @override
  void initState() {
    super.initState();
    widget.controller.initialise(widget.asset);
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
              // ── Top bar ──────────────────────────────
              _TopBar(
                state: state,
                theme: theme,
                onCancel: widget.onCancel,
                onUndo: widget.controller.undo,
                onRedo: widget.controller.redo,
                onReset: widget.controller.resetToOriginal,
                onConfirm: widget.onConfirm,
              ),

              // ── Canvas ───────────────────────────────
              Expanded(
                child: _EditorCanvas(
                  imageBytes: widget.imageBytes,
                  state: state,
                  activeTab: _activeTab,
                  selectedOverlayId: _selectedOverlayId,
                  drawColor: _drawColor,
                  drawStrokeWidth: _drawStrokeWidth,
                  isEraser: _isEraser,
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

              // ── Tab panel ────────────────────────────
              // ── Tab panel ────────────────────────────
              _TabPanel(
                state: state,
                activeTab: _activeTab,
                imageBytes: widget.imageBytes,
                theme: theme,
                controller: widget.controller,
                options: widget.options,
                drawColor: _drawColor,
                drawStrokeWidth: _drawStrokeWidth,
                isEraser: _isEraser,
                onTabChanged: (tab) {
                  setState(() => _activeTab = tab);
                  if (tab == _EditorTab.crop) {
                    _openCropper(context, state);
                  }
                },
                onAddText: () => _onAddText(context),
                onDrawColorChanged: (c) => setState(() {
                  _drawColor = c;
                  widget.controller.setDrawColor(c);
                }),
                onDrawStrokeWidthChanged: (w) => setState(() {
                  _drawStrokeWidth = w;
                  widget.controller.setDrawStrokeWidth(w);
                }),
                onEraserChanged: (e) => setState(() {
                  _isEraser = e;
                  widget.controller.setEraser(e);
                }),
              ),
            ],
          );
        },
      ),
    );
  }

  // ─────────────────────────────────────────────────────────
  // Actions
  // ─────────────────────────────────────────────────────────

  Future<void> _openCropper(BuildContext context, EditorReady state) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ImageCropperScreen(
          imageBytes: widget.imageBytes,
          controller: widget.controller,
          onConfirm: () => Navigator.of(context).pop(),
          onCancel: () => Navigator.of(context).pop(),
        ),
      ),
    );
    if (mounted) setState(() => _activeTab = _EditorTab.filters);
  }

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
        position: const Offset(0.5, 0.5),
        hasShadow: config.hasShadow,
      ),
    );
    setState(() => _selectedOverlayId = id);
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
  final VoidCallback onReset;
  final VoidCallback onConfirm;

  const _TopBar({
    required this.state,
    required this.theme,
    required this.onCancel,
    required this.onUndo,
    required this.onRedo,
    required this.onReset,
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
            // Cancel
            TextButton(
              onPressed: onCancel,
              child: Text('Cancel',
                  style: TextStyle(color: theme.subTextColor, fontSize: 15)),
            ),

            const Spacer(),

            // Undo
            IconButton(
              onPressed: state.canUndo ? onUndo : null,
              icon: Icon(
                Icons.undo_rounded,
                color: state.canUndo
                    ? theme.iconColor
                    : theme.iconColor.withValues(alpha: 0.3),
              ),
            ),

            // Redo
            IconButton(
              onPressed: state.canRedo ? onRedo : null,
              icon: Icon(
                Icons.redo_rounded,
                color: state.canRedo
                    ? theme.iconColor
                    : theme.iconColor.withValues(alpha: 0.3),
              ),
            ),

            // Reset
            IconButton(
              onPressed: state.canUndo ? onReset : null,
              icon: Icon(
                Icons.refresh_rounded,
                color: state.canUndo
                    ? theme.iconColor
                    : theme.iconColor.withValues(alpha: 0.3),
              ),
            ),

            const Spacer(),

            // Done
            TextButton(
              onPressed: onConfirm,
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
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Editor canvas
// ─────────────────────────────────────────────────────────────

class _EditorCanvas extends StatelessWidget {
  final List<int> imageBytes;
  final EditorReady state;
  final _EditorTab activeTab;
  final String? selectedOverlayId;
  final Color drawColor;
  final double drawStrokeWidth;
  final bool isEraser;
  final EditorController controller;
  final void Function(String id) onOverlaySelected;
  final void Function(TextOverlay overlay) onOverlayUpdated;
  final void Function(String id) onOverlayDeleted;

  const _EditorCanvas({
    required this.imageBytes,
    required this.state,
    required this.activeTab,
    required this.selectedOverlayId,
    required this.drawColor,
    required this.drawStrokeWidth,
    required this.isEraser,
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
            // ── Image with filter + adjustments ──────
            Positioned.fill(
              child: applyNovaFilter(
                index: state.snapshot.filterIndex,
                child: ColorFiltered(
                  colorFilter: ColorFilter.matrix(
                    buildAdjustmentMatrix(
                      brightness: state.snapshot.adjustments.brightness,
                      contrast: state.snapshot.adjustments.contrast,
                      saturation: state.snapshot.adjustments.saturation,
                    ),
                  ),
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..rotateZ(
                          state.snapshot.rotationQuarterTurns * math.pi / 2)
                      ..scale(
                        state.snapshot.isFlippedHorizontal ? -1.0 : 1.0,
                        state.snapshot.isFlippedVertical ? -1.0 : 1.0,
                      ),
                    child: Image.memory(
                      Uint8List.fromList(imageBytes),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            ),

            // ── Draw canvas (draw tab only) ───────────
            if (activeTab == _EditorTab.draw)
              Positioned.fill(
                child: DrawCanvas(
                  strokes: state.snapshot.drawStrokes,
                  activePoints: controller.activeStrokePoints,
                  color: drawColor,
                  strokeWidth: drawStrokeWidth,
                  isEraser: isEraser,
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
  final _EditorTab activeTab;
  final List<int> imageBytes;
  final NovaPickerTheme theme;
  final EditorController controller;
  final EditOptions options;
  final Color drawColor;
  final double drawStrokeWidth;
  final bool isEraser;
  final void Function(_EditorTab tab) onTabChanged;
  final VoidCallback onAddText;
  final void Function(Color) onDrawColorChanged;
  final void Function(double) onDrawStrokeWidthChanged;
  final void Function(bool) onEraserChanged;

  const _TabPanel({
    required this.state,
    required this.activeTab,
    required this.imageBytes,
    required this.theme,
    required this.controller,
    required this.options,
    required this.drawColor,
    required this.drawStrokeWidth,
    required this.isEraser,
    required this.onTabChanged,
    required this.onAddText,
    required this.onDrawColorChanged,
    required this.onDrawStrokeWidthChanged,
    required this.onEraserChanged,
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
            _TabBar(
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
      case _EditorTab.filters:
        return FilterStrip(
          key: const ValueKey('filters'),
          previewImageBytes: imageBytes,
          selectedIndex: state.snapshot.filterIndex,
          onFilterSelected: controller.setFilter,
        );

      case _EditorTab.adjust:
        return AdjustmentsPanel(
          key: const ValueKey('adjust'),
          brightness: state.snapshot.adjustments.brightness,
          contrast: state.snapshot.adjustments.contrast,
          saturation: state.snapshot.adjustments.saturation,
          sharpness: state.snapshot.adjustments.sharpness,
          onBrightnessChanged: controller.setBrightness,
          onContrastChanged: controller.setContrast,
          onSaturationChanged: controller.setSaturation,
          onSharpnessChanged: controller.setSharpness,
        );

      case _EditorTab.draw:
        return DrawToolbar(
          key: const ValueKey('draw'),
          selectedColor: drawColor,
          strokeWidth: drawStrokeWidth,
          isEraser: isEraser,
          onColorChanged: onDrawColorChanged,
          onStrokeWidthChanged: onDrawStrokeWidthChanged,
          onToolChanged: onEraserChanged,
          onUndo: controller.undo,
          canUndo: state.canUndo,
        );

      case _EditorTab.text:
      case _EditorTab.crop:
        return const SizedBox.shrink();
    }
  }
}

// ─────────────────────────────────────────────────────────────
// Tab bar
// ─────────────────────────────────────────────────────────────

class _TabBar extends StatelessWidget {
  final _EditorTab activeTab;
  final NovaPickerTheme theme;
  final EditOptions options;
  final void Function(_EditorTab) onTabChanged;
  final VoidCallback onAddText;

  const _TabBar({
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
        if (options.enableFilters)
          _TabItem(
            icon: Icons.auto_awesome_outlined,
            label: 'Filters',
            isActive: activeTab == _EditorTab.filters,
            theme: theme,
            onTap: () => onTabChanged(_EditorTab.filters),
          ),
        if (options.enableAdjustments)
          _TabItem(
            icon: Icons.tune_rounded,
            label: 'Adjust',
            isActive: activeTab == _EditorTab.adjust,
            theme: theme,
            onTap: () => onTabChanged(_EditorTab.adjust),
          ),
        if (options.enableDrawing)
          _TabItem(
            icon: Icons.draw_outlined,
            label: 'Draw',
            isActive: activeTab == _EditorTab.draw,
            theme: theme,
            onTap: () => onTabChanged(_EditorTab.draw),
          ),
        if (options.enableTextOverlay)
          _TabItem(
            icon: Icons.text_fields_rounded,
            label: 'Text',
            isActive: activeTab == _EditorTab.text,
            theme: theme,
            onTap: onAddText,
          ),
        // Crop always shown
        _TabItem(
          icon: Icons.crop_rounded,
          label: 'Crop',
          isActive: activeTab == _EditorTab.crop,
          theme: theme,
          onTap: () => onTabChanged(_EditorTab.crop),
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
