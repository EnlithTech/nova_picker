import 'dart:async';
import 'dart:ui';
import '../../config/edit_options.dart';
import '../../core/constants/nova_constants.dart';
import '../../core/errors/nova_exceptions.dart';
import '../../domain/entities/media_asset.dart';
import '../../domain/usecases/trim_video_usecase.dart';

// ─────────────────────────────────────────────────────────────
// Supporting types
// ─────────────────────────────────────────────────────────────

/// A single adjustable parameter for the image editor.
class ImageAdjustments {
  final double brightness; // −1.0 to +1.0, default 0.0
  final double contrast; // −1.0 to +1.0, default 0.0
  final double saturation; // −1.0 to +1.0, default 0.0
  final double sharpness; // 0.0 to +1.0, default 0.0

  const ImageAdjustments({
    this.brightness = 0.0,
    this.contrast = 0.0,
    this.saturation = 0.0,
    this.sharpness = 0.0,
  });

  ImageAdjustments copyWith({
    double? brightness,
    double? contrast,
    double? saturation,
    double? sharpness,
  }) {
    return ImageAdjustments(
      brightness: brightness ?? this.brightness,
      contrast: contrast ?? this.contrast,
      saturation: saturation ?? this.saturation,
      sharpness: sharpness ?? this.sharpness,
    );
  }

  bool get isDefault =>
      brightness == 0.0 &&
      contrast == 0.0 &&
      saturation == 0.0 &&
      sharpness == 0.0;
}

/// A text overlay applied on top of an image or video frame.
class TextOverlay {
  final String id;
  final String text;
  final Color color;
  final double fontSize;
  final Offset position; // normalised 0.0–1.0
  final double rotation; // radians
  final bool hasShadow;

  const TextOverlay({
    required this.id,
    required this.text,
    required this.color,
    required this.fontSize,
    required this.position,
    this.rotation = 0.0,
    this.hasShadow = false,
  });

  TextOverlay copyWith({
    String? text,
    Color? color,
    double? fontSize,
    Offset? position,
    double? rotation,
    bool? hasShadow,
  }) {
    return TextOverlay(
      id: id,
      text: text ?? this.text,
      color: color ?? this.color,
      fontSize: fontSize ?? this.fontSize,
      position: position ?? this.position,
      rotation: rotation ?? this.rotation,
      hasShadow: hasShadow ?? this.hasShadow,
    );
  }
}

/// A single drawing stroke.
class DrawStroke {
  final List<Offset> points;
  final Color color;
  final double strokeWidth;
  final bool isEraser;

  const DrawStroke({
    required this.points,
    required this.color,
    required this.strokeWidth,
    this.isEraser = false,
  });
}

/// The current crop rectangle in normalised coordinates (0.0–1.0).
class CropRect {
  final double left;
  final double top;
  final double right;
  final double bottom;

  const CropRect({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  static const CropRect full = CropRect(
    left: 0.0,
    top: 0.0,
    right: 1.0,
    bottom: 1.0,
  );

  CropRect copyWith({
    double? left,
    double? top,
    double? right,
    double? bottom,
  }) {
    return CropRect(
      left: left ?? this.left,
      top: top ?? this.top,
      right: right ?? this.right,
      bottom: bottom ?? this.bottom,
    );
  }

  bool get isFull => left == 0.0 && top == 0.0 && right == 1.0 && bottom == 1.0;
}

/// A complete snapshot of the editor state for undo/redo.
class EditorSnapshot {
  final ImageAdjustments adjustments;
  final int filterIndex;
  final List<TextOverlay> textOverlays;
  final List<DrawStroke> drawStrokes;
  final CropRect cropRect;
  final NovaAspectRatio cropRatio;
  final int rotationQuarterTurns; // 0–3
  final bool isFlippedHorizontal;
  final bool isFlippedVertical;
  final Duration trimStart;
  final Duration trimEnd;
  final bool isMuted;
  final double volume;
  final NovaPlaybackSpeed playbackSpeed;

  const EditorSnapshot({
    required this.adjustments,
    required this.filterIndex,
    required this.textOverlays,
    required this.drawStrokes,
    required this.cropRect,
    required this.cropRatio,
    required this.rotationQuarterTurns,
    required this.isFlippedHorizontal,
    required this.isFlippedVertical,
    required this.trimStart,
    required this.trimEnd,
    required this.isMuted,
    required this.volume,
    required this.playbackSpeed,
  });

  EditorSnapshot copyWith({
    ImageAdjustments? adjustments,
    int? filterIndex,
    List<TextOverlay>? textOverlays,
    List<DrawStroke>? drawStrokes,
    CropRect? cropRect,
    NovaAspectRatio? cropRatio,
    int? rotationQuarterTurns,
    bool? isFlippedHorizontal,
    bool? isFlippedVertical,
    Duration? trimStart,
    Duration? trimEnd,
    bool? isMuted,
    double? volume,
    NovaPlaybackSpeed? playbackSpeed,
  }) {
    return EditorSnapshot(
      adjustments: adjustments ?? this.adjustments,
      filterIndex: filterIndex ?? this.filterIndex,
      textOverlays: textOverlays ?? this.textOverlays,
      drawStrokes: drawStrokes ?? this.drawStrokes,
      cropRect: cropRect ?? this.cropRect,
      cropRatio: cropRatio ?? this.cropRatio,
      rotationQuarterTurns: rotationQuarterTurns ?? this.rotationQuarterTurns,
      isFlippedHorizontal: isFlippedHorizontal ?? this.isFlippedHorizontal,
      isFlippedVertical: isFlippedVertical ?? this.isFlippedVertical,
      trimStart: trimStart ?? this.trimStart,
      trimEnd: trimEnd ?? this.trimEnd,
      isMuted: isMuted ?? this.isMuted,
      volume: volume ?? this.volume,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
    );
  }
}

// ─────────────────────────────────────────────────────────────
// State
// ─────────────────────────────────────────────────────────────

sealed class EditorState {
  const EditorState();
}

final class EditorInitial extends EditorState {
  const EditorInitial();
}

final class EditorReady extends EditorState {
  final MediaAsset asset;
  final EditorSnapshot snapshot;
  final bool canUndo;
  final bool canRedo;
  final bool isExporting;

  const EditorReady({
    required this.asset,
    required this.snapshot,
    required this.canUndo,
    required this.canRedo,
    required this.isExporting,
  });

  EditorReady copyWith({
    MediaAsset? asset,
    EditorSnapshot? snapshot,
    bool? canUndo,
    bool? canRedo,
    bool? isExporting,
  }) {
    return EditorReady(
      asset: asset ?? this.asset,
      snapshot: snapshot ?? this.snapshot,
      canUndo: canUndo ?? this.canUndo,
      canRedo: canRedo ?? this.canRedo,
      isExporting: isExporting ?? this.isExporting,
    );
  }
}

final class EditorExportSuccess extends EditorState {
  final MediaAsset exportedAsset;
  const EditorExportSuccess(this.exportedAsset);
}

final class EditorError extends EditorState {
  final NovaException exception;
  const EditorError(this.exception);
}

// ─────────────────────────────────────────────────────────────
// Controller
// ─────────────────────────────────────────────────────────────

class EditorController {
  final EditOptions _options;
  final TrimVideoUseCase _trimVideoUseCase;

  final StreamController<EditorState> _stateController =
      StreamController<EditorState>.broadcast();

  EditorState _state = const EditorInitial();

  // ── Undo / Redo stack ─────────────────────────────────────
  final List<EditorSnapshot> _undoStack = [];
  final List<EditorSnapshot> _redoStack = [];

  // ── Active drawing stroke ─────────────────────────────────
  List<Offset> _activeStrokePoints = [];
  Color _drawColor = const Color(0xFFFFFFFF);
  double _drawStrokeWidth = 4.0;
  bool _isEraser = false;

  EditorController({
    required EditOptions options,
    required TrimVideoUseCase trimVideoUseCase,
  })  : _options = options,
        _trimVideoUseCase = trimVideoUseCase;

  // ─────────────────────────────────────────────────────────
  // Stream
  // ─────────────────────────────────────────────────────────

  Stream<EditorState> get stream => _stateController.stream;
  EditorState get state => _state;

  // ─────────────────────────────────────────────────────────
  // Initialise
  // ─────────────────────────────────────────────────────────

  void initialise(MediaAsset asset) {
    final EditorSnapshot initial = EditorSnapshot(
      adjustments: const ImageAdjustments(),
      filterIndex: 0,
      textOverlays: const [],
      drawStrokes: const [],
      cropRect: CropRect.full,
      cropRatio: _options.defaultCropRatio,
      rotationQuarterTurns: 0,
      isFlippedHorizontal: false,
      isFlippedVertical: false,
      trimStart: Duration.zero,
      trimEnd: asset.duration ?? Duration.zero,
      isMuted: false,
      volume: 1.0,
      playbackSpeed: _options.initialPlaybackSpeed,
    );

    _undoStack.clear();
    _redoStack.clear();

    _emit(EditorReady(
      asset: asset,
      snapshot: initial,
      canUndo: false,
      canRedo: false,
      isExporting: false,
    ));
  }

  // ─────────────────────────────────────────────────────────
  // Adjustments
  // ─────────────────────────────────────────────────────────

  void setBrightness(double value) => _updateSnapshot(
        (s) => s.copyWith(
          adjustments: s.adjustments.copyWith(brightness: value),
        ),
      );

  void setContrast(double value) => _updateSnapshot(
        (s) => s.copyWith(
          adjustments: s.adjustments.copyWith(contrast: value),
        ),
      );

  void setSaturation(double value) => _updateSnapshot(
        (s) => s.copyWith(
          adjustments: s.adjustments.copyWith(saturation: value),
        ),
      );

  void setSharpness(double value) => _updateSnapshot(
        (s) => s.copyWith(
          adjustments: s.adjustments.copyWith(sharpness: value),
        ),
      );

  void setFilter(int index) =>
      _updateSnapshot((s) => s.copyWith(filterIndex: index));

  // ─────────────────────────────────────────────────────────
  // Crop & Transform
  // ─────────────────────────────────────────────────────────

  void setCropRect(CropRect rect) =>
      _updateSnapshot((s) => s.copyWith(cropRect: rect));

  void setCropRatio(NovaAspectRatio ratio) =>
      _updateSnapshot((s) => s.copyWith(cropRatio: ratio));

  void rotate90() => _updateSnapshot(
        (s) => s.copyWith(
          rotationQuarterTurns: (s.rotationQuarterTurns + 1) % 4,
        ),
      );

  void flipHorizontal() => _updateSnapshot(
        (s) => s.copyWith(
          isFlippedHorizontal: !s.isFlippedHorizontal,
        ),
      );

  void flipVertical() => _updateSnapshot(
        (s) => s.copyWith(
          isFlippedVertical: !s.isFlippedVertical,
        ),
      );

  // ─────────────────────────────────────────────────────────
  // Text overlays
  // ─────────────────────────────────────────────────────────

  void addTextOverlay(TextOverlay overlay) {
    final EditorState current = _state;
    if (current is! EditorReady) return;
    final List<TextOverlay> updated = [
      ...current.snapshot.textOverlays,
      overlay,
    ];
    _updateSnapshot((s) => s.copyWith(textOverlays: updated));
  }

  void updateTextOverlay(TextOverlay overlay) {
    final EditorState current = _state;
    if (current is! EditorReady) return;
    final List<TextOverlay> updated = current.snapshot.textOverlays
        .map((o) => o.id == overlay.id ? overlay : o)
        .toList();
    _updateSnapshot((s) => s.copyWith(textOverlays: updated));
  }

  void removeTextOverlay(String overlayId) {
    final EditorState current = _state;
    if (current is! EditorReady) return;
    final List<TextOverlay> updated =
        current.snapshot.textOverlays.where((o) => o.id != overlayId).toList();
    _updateSnapshot((s) => s.copyWith(textOverlays: updated));
  }

  // ─────────────────────────────────────────────────────────
  // Drawing
  // ─────────────────────────────────────────────────────────

  void setDrawColor(Color color) => _drawColor = color;
  void setDrawStrokeWidth(double width) => _drawStrokeWidth = width;
  void setEraser(bool isEraser) => _isEraser = isEraser;

  void beginStroke(Offset point) {
    _activeStrokePoints = [point];
  }

  void continueStroke(Offset point) {
    _activeStrokePoints.add(point);
    // Emit without pushing to undo stack mid-stroke
    final EditorState current = _state;
    if (current is EditorReady) {
      _stateController.add(current);
    }
  }

  void endStroke() {
    if (_activeStrokePoints.isEmpty) return;
    final DrawStroke stroke = DrawStroke(
      points: List.unmodifiable(_activeStrokePoints),
      color: _drawColor,
      strokeWidth: _drawStrokeWidth,
      isEraser: _isEraser,
    );
    _activeStrokePoints = [];

    final EditorState current = _state;
    if (current is! EditorReady) return;
    final List<DrawStroke> updated = [
      ...current.snapshot.drawStrokes,
      stroke,
    ];
    _updateSnapshot((s) => s.copyWith(drawStrokes: updated));
  }

  /// The points of the stroke currently being drawn (live preview).
  List<Offset> get activeStrokePoints => List.unmodifiable(_activeStrokePoints);

  // ─────────────────────────────────────────────────────────
  // Video trim
  // ─────────────────────────────────────────────────────────

  void setTrimStart(Duration start) =>
      _updateSnapshot((s) => s.copyWith(trimStart: start));

  void setTrimEnd(Duration end) =>
      _updateSnapshot((s) => s.copyWith(trimEnd: end));

  // ─────────────────────────────────────────────────────────
  // Video editor
  // ─────────────────────────────────────────────────────────

  void toggleMute() => _updateSnapshot((s) => s.copyWith(isMuted: !s.isMuted));

  void setVolume(double volume) =>
      _updateSnapshot((s) => s.copyWith(volume: volume.clamp(0.0, 1.0)));

  void setPlaybackSpeed(NovaPlaybackSpeed speed) =>
      _updateSnapshot((s) => s.copyWith(playbackSpeed: speed));

  // ─────────────────────────────────────────────────────────
  // Undo / Redo
  // ─────────────────────────────────────────────────────────

  void undo() {
    final EditorState current = _state;
    if (current is! EditorReady) return;
    if (_undoStack.isEmpty) return;

    _redoStack.add(current.snapshot);
    final EditorSnapshot previous = _undoStack.removeLast();

    _emitReady(current.copyWith(
      snapshot: previous,
      canUndo: _undoStack.isNotEmpty,
      canRedo: true,
    ));
  }

  void redo() {
    final EditorState current = _state;
    if (current is! EditorReady) return;
    if (_redoStack.isEmpty) return;

    _undoStack.add(current.snapshot);
    final EditorSnapshot next = _redoStack.removeLast();

    _emitReady(current.copyWith(
      snapshot: next,
      canUndo: true,
      canRedo: _redoStack.isNotEmpty,
    ));
  }

  void resetToOriginal() {
    final EditorState current = _state;
    if (current is! EditorReady) return;

    _undoStack.add(current.snapshot);
    _redoStack.clear();

    final EditorSnapshot reset = EditorSnapshot(
      adjustments: const ImageAdjustments(),
      filterIndex: 0,
      textOverlays: const [],
      drawStrokes: const [],
      cropRect: CropRect.full,
      cropRatio: _options.defaultCropRatio,
      rotationQuarterTurns: 0,
      isFlippedHorizontal: false,
      isFlippedVertical: false,
      trimStart: Duration.zero,
      trimEnd: current.asset.duration ?? Duration.zero,
      isMuted: false,
      volume: 1.0,
      playbackSpeed: _options.initialPlaybackSpeed,
    );

    _emitReady(current.copyWith(
      snapshot: reset,
      canUndo: true,
      canRedo: false,
    ));
  }

  // ─────────────────────────────────────────────────────────
  // Export
  // ─────────────────────────────────────────────────────────

  /// Exports the trimmed video via [TrimVideoUseCase].
  ///
  /// For image editing, export is handled in the UI layer via
  /// Flutter's canvas — no platform channel call needed.
  Future<void> exportVideo() async {
    final EditorState current = _state;
    if (current is! EditorReady) return;

    _emitReady(current.copyWith(isExporting: true));

    try {
      final MediaAsset trimmed = await _trimVideoUseCase.execute(
        TrimVideoParams(
          asset: current.asset,
          start: current.snapshot.trimStart,
          end: current.snapshot.trimEnd,
        ),
      );
      _emit(EditorExportSuccess(trimmed));
    } on NovaException catch (e) {
      _emitReady(current.copyWith(isExporting: false));
      _emit(EditorError(e));
    }
  }

  // ─────────────────────────────────────────────────────────
  // Internal helpers
  // ─────────────────────────────────────────────────────────

  void _updateSnapshot(EditorSnapshot Function(EditorSnapshot) updater) {
    final EditorState current = _state;
    if (current is! EditorReady) return;

    // Push current snapshot to undo stack
    if (_undoStack.length >= _options.maxUndoSteps) {
      _undoStack.removeAt(0);
    }
    _undoStack.add(current.snapshot);
    _redoStack.clear();

    final EditorSnapshot updated = updater(current.snapshot);
    _emitReady(current.copyWith(
      snapshot: updated,
      canUndo: true,
      canRedo: false,
    ));
  }

  void _emitReady(EditorReady state) {
    _state = state;
    if (!_stateController.isClosed) {
      _stateController.add(state);
    }
  }

  void _emit(EditorState newState) {
    _state = newState;
    if (!_stateController.isClosed) {
      _stateController.add(newState);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Lifecycle
  // ─────────────────────────────────────────────────────────

  void dispose() {
    _stateController.close();
  }
}
