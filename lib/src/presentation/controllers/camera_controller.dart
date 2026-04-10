import 'dart:async';
import '../../config/camera_options.dart';
import '../../core/constants/nova_constants.dart';
import '../../core/errors/nova_exceptions.dart';
import '../../domain/entities/media_asset.dart';
import '../../domain/repositories/camera_repository.dart';

// ─────────────────────────────────────────────────────────────
// State
// ─────────────────────────────────────────────────────────────

sealed class CameraState {
  const CameraState();
}

final class CameraInitial extends CameraState {
  const CameraInitial();
}

final class CameraLoading extends CameraState {
  const CameraLoading();
}

final class CameraPermissionDenied extends CameraState {
  final NovaPermissionStatus status;
  const CameraPermissionDenied(this.status);
}

final class CameraReady extends CameraState {
  /// The Flutter texture ID returned by the native camera session.
  /// Pass directly to [Texture(textureId: textureId)].
  final int textureId;

  final NovaCameraLens lens;
  final NovaFlashMode flashMode;
  final NovaAspectRatio aspectRatio;
  final double zoomLevel;
  final double maxZoomLevel;
  final NovaSelfTimer selfTimer;
  final bool isRecording;
  final Duration recordingDuration;
  final bool showGrid;
  final bool isFocusing;
  final double? focusX;
  final double? focusY;

  const CameraReady({
    required this.textureId,
    required this.lens,
    required this.flashMode,
    required this.aspectRatio,
    required this.zoomLevel,
    required this.maxZoomLevel,
    required this.selfTimer,
    required this.isRecording,
    required this.recordingDuration,
    required this.showGrid,
    required this.isFocusing,
    this.focusX,
    this.focusY,
  });

  CameraReady copyWith({
    int? textureId,
    NovaCameraLens? lens,
    NovaFlashMode? flashMode,
    NovaAspectRatio? aspectRatio,
    double? zoomLevel,
    double? maxZoomLevel,
    NovaSelfTimer? selfTimer,
    bool? isRecording,
    Duration? recordingDuration,
    bool? showGrid,
    bool? isFocusing,
    double? focusX,
    double? focusY,
  }) {
    return CameraReady(
      textureId: textureId ?? this.textureId,
      lens: lens ?? this.lens,
      flashMode: flashMode ?? this.flashMode,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      zoomLevel: zoomLevel ?? this.zoomLevel,
      maxZoomLevel: maxZoomLevel ?? this.maxZoomLevel,
      selfTimer: selfTimer ?? this.selfTimer,
      isRecording: isRecording ?? this.isRecording,
      recordingDuration: recordingDuration ?? this.recordingDuration,
      showGrid: showGrid ?? this.showGrid,
      isFocusing: isFocusing ?? this.isFocusing,
      focusX: focusX ?? this.focusX,
      focusY: focusY ?? this.focusY,
    );
  }
}

final class CameraCountdown extends CameraState {
  final int secondsRemaining;
  const CameraCountdown(this.secondsRemaining);
}

final class CameraCaptureSuccess extends CameraState {
  final MediaAsset asset;
  const CameraCaptureSuccess(this.asset);
}

final class CameraError extends CameraState {
  final NovaException exception;
  const CameraError(this.exception);
}

// ─────────────────────────────────────────────────────────────
// Controller
// ─────────────────────────────────────────────────────────────

class CameraController {
  final CameraRepository _repository;
  final CameraOptions _options;

  final StreamController<CameraState> _stateController =
      StreamController<CameraState>.broadcast();

  CameraState _state = const CameraInitial();

  Timer? _selfTimerCountdown;
  StreamSubscription<Duration>? _durationSubscription;

  CameraController({
    required CameraRepository repository,
    required CameraOptions options,
  })  : _repository = repository,
        _options = options;

  // ─────────────────────────────────────────────────────────
  // Stream
  // ─────────────────────────────────────────────────────────

  Stream<CameraState> get stream => _stateController.stream;
  CameraState get state => _state;

  // ─────────────────────────────────────────────────────────
  // Initialise
  // ─────────────────────────────────────────────────────────

  Future<void> initialise() async {
    _emit(const CameraLoading());

    try {
      // ── Permission ──────────────────────────────────────
      NovaPermissionStatus status = await _repository.checkPermission();

      if (status == NovaPermissionStatus.undetermined ||
          status == NovaPermissionStatus.denied) {
        status = await _repository.requestPermission(
          includeAudio: _options.enableVideoCapture,
        );
      }

      if (status == NovaPermissionStatus.denied ||
          status == NovaPermissionStatus.permanentlyDenied) {
        _emit(CameraPermissionDenied(status));
        return;
      }

      // ── Hardware init — returns texture ID ──────────────
      final int textureId = await _repository.initialise(
        lens: _options.initialLens,
        videoQuality: _options.videoQuality,
      );

      // ── Subscribe to recording duration ─────────────────
      await _durationSubscription?.cancel();
      _durationSubscription =
          _repository.recordingDurationStream.listen((duration) {
        final CameraState current = _state;
        if (current is CameraReady && current.isRecording) {
          _emit(current.copyWith(recordingDuration: duration));
        }
      });

      _emit(CameraReady(
        textureId: textureId,
        lens: _options.initialLens,
        flashMode: _options.initialFlashMode,
        aspectRatio: _options.initialAspectRatio,
        zoomLevel: 1.0,
        maxZoomLevel: _options.maxZoomLevel,
        selfTimer: _options.initialSelfTimer,
        isRecording: false,
        recordingDuration: Duration.zero,
        showGrid: _options.showGridOverlay,
        isFocusing: false,
      ));
    } on NovaException catch (e) {
      _emit(CameraError(e));
    }
  }

  // ─────────────────────────────────────────────────────────
  // Capture — Photo
  // ─────────────────────────────────────────────────────────

  Future<void> capturePhoto() async {
    final CameraState current = _state;
    if (current is! CameraReady) return;
    if (current.isRecording) return;

    final int timerSeconds = _selfTimerSeconds(current.selfTimer);
    if (timerSeconds > 0) await _runSelfTimer(timerSeconds);

    try {
      final MediaAsset asset =
          await _repository.capturePhoto(flashMode: current.flashMode);
      _emit(CameraCaptureSuccess(asset));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      _emit(current);
    } on NovaException catch (e) {
      _emit(CameraError(e));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      _emit(current);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Capture — Video
  // ─────────────────────────────────────────────────────────

  Future<void> startRecording() async {
    final CameraState current = _state;
    if (current is! CameraReady) return;
    if (current.isRecording) return;

    try {
      await _repository.startVideoRecording(
          maxDuration: _options.maxVideoDuration);
      _emit(current.copyWith(
          isRecording: true, recordingDuration: Duration.zero));
    } on NovaException catch (e) {
      _emit(CameraError(e));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      _emit(current);
    }
  }

  Future<void> stopRecording() async {
    final CameraState current = _state;
    if (current is! CameraReady) return;
    if (!current.isRecording) return;

    try {
      final MediaAsset asset = await _repository.stopVideoRecording();
      _emit(CameraCaptureSuccess(asset));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      _emit(current.copyWith(
          isRecording: false, recordingDuration: Duration.zero));
    } on NovaException catch (e) {
      _emit(CameraError(e));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      _emit(current.copyWith(isRecording: false));
    }
  }

  // ─────────────────────────────────────────────────────────
  // Controls
  // ─────────────────────────────────────────────────────────

  Future<void> cycleFlash() async {
    final CameraState current = _state;
    if (current is! CameraReady) return;
    final NovaFlashMode next = _nextFlashMode(current.flashMode);
    await _repository.setFlashMode(next);
    _emit(current.copyWith(flashMode: next));
  }

  NovaFlashMode _nextFlashMode(NovaFlashMode current) => switch (current) {
        NovaFlashMode.off => NovaFlashMode.on,
        NovaFlashMode.on => NovaFlashMode.auto,
        NovaFlashMode.auto => NovaFlashMode.torch,
        NovaFlashMode.torch => NovaFlashMode.off,
      };

  Future<void> flipLens() async {
    final CameraState current = _state;
    if (current is! CameraReady) return;
    _emit(const CameraLoading());
    try {
      await _repository.flipLens();

      // Re-initialise to get new texture ID for the flipped lens
      final int textureId = await _repository.initialise(
        lens: current.lens == NovaCameraLens.rear
            ? NovaCameraLens.front
            : NovaCameraLens.rear,
        videoQuality: _options.videoQuality,
      );

      final NovaCameraLens newLens = current.lens == NovaCameraLens.rear
          ? NovaCameraLens.front
          : NovaCameraLens.rear;

      _emit(current.copyWith(
        textureId: textureId,
        lens: newLens,
        zoomLevel: 1.0,
      ));
    } on NovaException catch (e) {
      _emit(CameraError(e));
    }
  }

  Future<void> setZoom(double level) async {
    final CameraState current = _state;
    if (current is! CameraReady) return;
    await _repository.setZoomLevel(level);
    _emit(current.copyWith(zoomLevel: level.clamp(1.0, current.maxZoomLevel)));
  }

  Future<void> setFocusPoint({required double x, required double y}) async {
    final CameraState current = _state;
    if (current is! CameraReady) return;
    await _repository.setFocusPoint(x: x, y: y);
    _emit(current.copyWith(isFocusing: true, focusX: x, focusY: y));
    await Future<void>.delayed(const Duration(seconds: 2));
    final CameraState afterDelay = _state;
    if (afterDelay is CameraReady && afterDelay.isFocusing) {
      _emit(afterDelay.copyWith(isFocusing: false));
    }
  }

  Future<void> adjustExposure(double delta) async {
    if (_state is! CameraReady) return;
    await _repository.adjustExposure(delta);
  }

  Future<void> resetFocus() async {
    final CameraState current = _state;
    if (current is! CameraReady) return;
    await _repository.resetToAutoFocus();
    _emit(current.copyWith(isFocusing: false, zoomLevel: 1.0));
  }

  Future<void> setAspectRatio(NovaAspectRatio ratio) async {
    final CameraState current = _state;
    if (current is! CameraReady) return;
    await _repository.setAspectRatio(ratio);
    _emit(current.copyWith(aspectRatio: ratio));
  }

  void cycleSelfTimer() {
    final CameraState current = _state;
    if (current is! CameraReady) return;
    _emit(current.copyWith(selfTimer: _nextSelfTimer(current.selfTimer)));
  }

  NovaSelfTimer _nextSelfTimer(NovaSelfTimer current) => switch (current) {
        NovaSelfTimer.off => NovaSelfTimer.threeSeconds,
        NovaSelfTimer.threeSeconds => NovaSelfTimer.fiveSeconds,
        NovaSelfTimer.fiveSeconds => NovaSelfTimer.tenSeconds,
        NovaSelfTimer.tenSeconds => NovaSelfTimer.off,
      };

  int _selfTimerSeconds(NovaSelfTimer timer) => switch (timer) {
        NovaSelfTimer.off => 0,
        NovaSelfTimer.threeSeconds => 3,
        NovaSelfTimer.fiveSeconds => 5,
        NovaSelfTimer.tenSeconds => 10,
      };

  Future<void> _runSelfTimer(int seconds) async {
    for (int i = seconds; i > 0; i--) {
      _emit(CameraCountdown(i));
      await Future<void>.delayed(const Duration(seconds: 1));
    }
  }

  void toggleGrid() {
    final CameraState current = _state;
    if (current is! CameraReady) return;
    _emit(current.copyWith(showGrid: !current.showGrid));
  }

  // ─────────────────────────────────────────────────────────
  // Internal
  // ─────────────────────────────────────────────────────────

  void _emit(CameraState newState) {
    _state = newState;
    if (!_stateController.isClosed) _stateController.add(newState);
  }

  Future<void> dispose() async {
    _selfTimerCountdown?.cancel();
    await _durationSubscription?.cancel();
    await _repository.dispose();
    await _stateController.close();
  }
}
