import 'package:flutter/material.dart';
import '../../core/extensions/context_extensions.dart';
import '../controllers/editor_controller.dart';
import '../theme/nova_picker_theme.dart';

/// Renders all [TextOverlay]s from [overlays] on top of a canvas
/// of [canvasSize]. Each overlay is draggable and rotatable.
class TextOverlayLayer extends StatelessWidget {
  final List<TextOverlay> overlays;
  final Size canvasSize;
  final String? selectedOverlayId;
  final void Function(TextOverlay overlay) onOverlayUpdated;
  final void Function(String overlayId) onOverlaySelected;
  final void Function(String overlayId) onOverlayDeleted;

  const TextOverlayLayer({
    super.key,
    required this.overlays,
    required this.canvasSize,
    required this.selectedOverlayId,
    required this.onOverlayUpdated,
    required this.onOverlaySelected,
    required this.onOverlayDeleted,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: overlays.map((overlay) {
        return _DraggableTextOverlay(
          key: ValueKey(overlay.id),
          overlay: overlay,
          canvasSize: canvasSize,
          isSelected: overlay.id == selectedOverlayId,
          onUpdated: onOverlayUpdated,
          onSelected: () => onOverlaySelected(overlay.id),
          onDeleted: () => onOverlayDeleted(overlay.id),
        );
      }).toList(),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Draggable text overlay
// ─────────────────────────────────────────────────────────────

class _DraggableTextOverlay extends StatefulWidget {
  final TextOverlay overlay;
  final Size canvasSize;
  final bool isSelected;
  final void Function(TextOverlay) onUpdated;
  final VoidCallback onSelected;
  final VoidCallback onDeleted;

  const _DraggableTextOverlay({
    super.key,
    required this.overlay,
    required this.canvasSize,
    required this.isSelected,
    required this.onUpdated,
    required this.onSelected,
    required this.onDeleted,
  });

  @override
  State<_DraggableTextOverlay> createState() => _DraggableTextOverlayState();
}

class _DraggableTextOverlayState extends State<_DraggableTextOverlay> {
  late Offset _position;
  late double _rotation;
  double _baseRotation = 0.0;

  @override
  void initState() {
    super.initState();
    _position = Offset(
      widget.overlay.position.dx * widget.canvasSize.width,
      widget.overlay.position.dy * widget.canvasSize.height,
    );
    _rotation = widget.overlay.rotation;
  }

  @override
  void didUpdateWidget(_DraggableTextOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.overlay.position != widget.overlay.position) {
      _position = Offset(
        widget.overlay.position.dx * widget.canvasSize.width,
        widget.overlay.position.dy * widget.canvasSize.height,
      );
    }
    if (oldWidget.overlay.rotation != widget.overlay.rotation) {
      _rotation = widget.overlay.rotation;
    }
  }

  void _onPanUpdate(DragUpdateDetails details) {
    setState(() {
      _position += details.delta;
      _position = Offset(
        _position.dx.clamp(0, widget.canvasSize.width),
        _position.dy.clamp(0, widget.canvasSize.height),
      );
    });
  }

  void _onPanEnd(DragEndDetails details) {
    widget.onUpdated(widget.overlay.copyWith(
      position: Offset(
        _position.dx / widget.canvasSize.width,
        _position.dy / widget.canvasSize.height,
      ),
    ));
  }

  void _onScaleStart(ScaleStartDetails details) {
    _baseRotation = _rotation;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (details.pointerCount < 2) return;
    setState(() {
      _rotation = _baseRotation + details.rotation;
    });
  }

  void _onScaleEnd(ScaleEndDetails details) {
    widget.onUpdated(widget.overlay.copyWith(rotation: _rotation));
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: _position.dx,
      top: _position.dy,
      child: GestureDetector(
        onTap: widget.onSelected,
        onPanUpdate: _onPanUpdate,
        onPanEnd: _onPanEnd,
        onScaleStart: _onScaleStart,
        onScaleUpdate: _onScaleUpdate,
        onScaleEnd: _onScaleEnd,
        child: Transform.rotate(
          angle: _rotation,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // ── Text ──────────────────────────────────
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: widget.isSelected
                    ? BoxDecoration(
                        border: Border.all(
                          color: Colors.white54,
                          width: 1,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      )
                    : null,
                child: Text(
                  widget.overlay.text,
                  style: TextStyle(
                    color: widget.overlay.color,
                    fontSize: widget.overlay.fontSize,
                    fontWeight: FontWeight.w700,
                    shadows: widget.overlay.hasShadow
                        ? [
                            const Shadow(
                              color: Colors.black54,
                              blurRadius: 4,
                              offset: Offset(1, 1),
                            ),
                          ]
                        : null,
                  ),
                ),
              ),

              // ── Delete button (selected only) ──────────
              if (widget.isSelected)
                Positioned(
                  top: -12,
                  right: -12,
                  child: GestureDetector(
                    onTap: widget.onDeleted,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 14,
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
// Add / edit text dialog
// ─────────────────────────────────────────────────────────────

/// Shows a bottom sheet for adding or editing a [TextOverlay].
///
/// Returns the entered text, or `null` if cancelled.
Future<TextOverlayConfig?> showTextOverlayDialog({
  required BuildContext context,
  TextOverlay? existing,
}) async {
  return showModalBottomSheet<TextOverlayConfig>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _TextOverlayDialog(existing: existing),
  );
}

/// Configuration returned from [showTextOverlayDialog].
class TextOverlayConfig {
  final String text;
  final Color color;
  final double fontSize;
  final bool hasShadow;

  const TextOverlayConfig({
    required this.text,
    required this.color,
    required this.fontSize,
    required this.hasShadow,
  });
}

class _TextOverlayDialog extends StatefulWidget {
  final TextOverlay? existing;

  const _TextOverlayDialog({this.existing});

  @override
  State<_TextOverlayDialog> createState() => _TextOverlayDialogState();
}

class _TextOverlayDialogState extends State<_TextOverlayDialog> {
  late final TextEditingController _textController;
  Color _selectedColor = Colors.white;
  double _fontSize = 28;
  bool _hasShadow = true;

  static const List<Color> _colors = [
    Colors.white,
    Colors.black,
    Color(0xFFFF3B30),
    Color(0xFFFF9500),
    Color(0xFFFFCC00),
    Color(0xFF34C759),
    Color(0xFF007AFF),
    Color(0xFF5856D6),
  ];

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(
      text: widget.existing?.text ?? '',
    );
    if (widget.existing != null) {
      _selectedColor = widget.existing!.color;
      _fontSize = widget.existing!.fontSize;
      _hasShadow = widget.existing!.hasShadow;
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final NovaPickerTheme theme = context.novaTheme;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: theme.surfaceColor,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(theme.borderRadius),
          ),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Text input ───────────────────────────────
            TextField(
              controller: _textController,
              autofocus: true,
              style: TextStyle(color: theme.textColor, fontSize: 16),
              decoration: InputDecoration(
                hintText: 'Enter text…',
                hintStyle: TextStyle(color: theme.subTextColor),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: theme.dividerColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: theme.dividerColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: theme.primaryColor),
                ),
                filled: true,
                fillColor: theme.backgroundColor,
              ),
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
            ),

            const SizedBox(height: 16),

            // ── Colour picker ────────────────────────────
            SizedBox(
              height: 32,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _colors.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final Color color = _colors[index];
                  final bool isSelected = color == _selectedColor;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedColor = color),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? theme.primaryColor
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 12),

            // ── Font size slider ─────────────────────────
            Row(
              children: [
                Text('Size',
                    style: TextStyle(color: theme.subTextColor, fontSize: 13)),
                Expanded(
                  child: Slider(
                    value: _fontSize,
                    min: 12,
                    max: 72,
                    onChanged: (v) => setState(() => _fontSize = v),
                    activeColor: theme.primaryColor,
                    inactiveColor: theme.dividerColor,
                  ),
                ),
                Text(
                  _fontSize.toInt().toString(),
                  style: TextStyle(color: theme.textColor, fontSize: 13),
                ),
              ],
            ),

            // ── Shadow toggle ────────────────────────────
            Row(
              children: [
                Text('Shadow',
                    style: TextStyle(color: theme.textColor, fontSize: 14)),
                const Spacer(),
                Switch(
                  value: _hasShadow,
                  onChanged: (v) => setState(() => _hasShadow = v),
                  activeThumbColor: theme.primaryColor,
                ),
              ],
            ),

            const SizedBox(height: 12),

            // ── Confirm button ───────────────────────────
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  final String text = _textController.text.trim();
                  if (text.isEmpty) {
                    Navigator.of(context).pop();
                    return;
                  }
                  Navigator.of(context).pop(
                    TextOverlayConfig(
                      text: text,
                      color: _selectedColor,
                      fontSize: _fontSize,
                      hasShadow: _hasShadow,
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primaryColor,
                  foregroundColor: theme.onPrimaryColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(theme.borderRadius / 2),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text(
                  'Done',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
