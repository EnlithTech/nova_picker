import 'dart:async';
import 'package:flutter/widgets.dart';
import '../../core/constants/nova_constants.dart';
import '../../core/errors/nova_exceptions.dart';
import '../../domain/entities/media_asset.dart';
import '../../domain/repositories/camera_repository.dart';
import '../datasources/camera_channel.dart';

/// Concrete implementation of [CameraRepository].
class CameraRepositoryImpl implements CameraRepository {
  final CameraChannel _channel;

  bool _isInitialised = false;
  bool _isRecording = false;
  int? _textureId;

  NovaCameraLens _currentLens = NovaCameraLens.rear;
  NovaFlashMode _currentFlashMode = NovaFlashMode.off;
  NovaAspectRatio _currentAspectRatio = NovaAspectRatio.full;
  double _currentZoomLevel = 1.0;
  final double _maxZoomLevel = 8.0;

  Timer? _recordingTimer;
  Duration _recordingDuration = Duration.zero;
  final StreamController<Duration> _durationController =
      StreamController<Duration>.broadcast();

  CameraRepositoryImpl({required CameraChannel channel}) : _channel = channel;

  // ─────────────────────────────────────────────────────────
  // Permission
  // ─────────────────────────────────────────────────────────

  @override
  Future<NovaPermissionStatus> requestPermission({
    bool includeAudio = true,
  }) =>
      _channel.requestPermission();

  @override
  Future<NovaPermissionStatus> checkPermission() => _channel.checkPermission();

  // ─────────────────────────────────────────────────────────
  // Lifecycle
  // ─────────────────────────────────────────────────────────

  /// Initialises the native camera session and returns the
  /// texture ID to be passed to [Texture(textureId:)].
  @override
  Future<int> initialise({
    required NovaCameraLens lens,
    required NovaVideoQuality videoQuality,
  }) async {
    final int textureId = await _channel.initialise(
      lens: lens,
      videoQuality: videoQuality,
    );
    _textureId = textureId;
    _currentLens = lens;
    _isInitialised = true;
    return textureId;
  }

  @override
  Future<void> dispose() async {
    _stopRecordingTimer();
    await _channel.dispose();
    _isInitialised = false;
    _isRecording = false;
    _textureId = null;
    await _durationController.close();
  }

  @override
  bool get isInitialised => _isInitialised;

  // ─────────────────────────────────────────────────────────
  // Preview
  // ─────────────────────────────────────────────────────────

  /// Returns a [Texture] widget bound to the native camera surface.
  ///
  /// Returns [SizedBox.shrink] if [initialise] has not been called yet.
  @override
  Widget buildPreviewWidget() {
    final int? id = _textureId;
    if (id == null) return const SizedBox.shrink();
    return Texture(textureId: id);
  }

  @override
  int get previewWidth => 0;

  @override
  int get previewHeight => 0;

  // ─────────────────────────────────────────────────────────
  // Capture
  // ─────────────────────────────────────────────────────────

  @override
  Future<MediaAsset> capturePhoto({NovaFlashMode? flashMode}) async {
    _assertInitialised();
    return _channel.capturePhoto(flashMode: flashMode);
  }

  @override
  Future<void> startVideoRecording({Duration? maxDuration}) async {
    _assertInitialised();
    if (_isRecording) throw const NovaAlreadyRecordingException();
    await _channel.startVideoRecording(maxDuration: maxDuration);
    _isRecording = true;
    _startRecordingTimer();
  }

  @override
  Future<MediaAsset> stopVideoRecording() async {
    _assertInitialised();
    if (!_isRecording) throw const NovaNotRecordingException();
    _stopRecordingTimer();
    final MediaAsset asset = await _channel.stopVideoRecording();
    _isRecording = false;
    return asset;
  }

  @override
  bool get isRecording => _isRecording;

  @override
  Stream<Duration> get recordingDurationStream => _durationController.stream;

  // ─────────────────────────────────────────────────────────
  // Controls
  // ─────────────────────────────────────────────────────────

  @override
  Future<void> flipLens() async {
    _assertInitialised();
    await _channel.flipLens();
    _currentLens = _currentLens == NovaCameraLens.rear
        ? NovaCameraLens.front
        : NovaCameraLens.rear;
    _currentZoomLevel = 1.0;
  }

  @override
  NovaCameraLens get currentLens => _currentLens;

  @override
  Future<void> setFlashMode(NovaFlashMode mode) async {
    _assertInitialised();
    await _channel.setFlashMode(mode);
    _currentFlashMode = mode;
  }

  @override
  NovaFlashMode get currentFlashMode => _currentFlashMode;

  @override
  Future<void> setZoomLevel(double level) async {
    _assertInitialised();
    final double clamped = level.clamp(1.0, _maxZoomLevel);
    await _channel.setZoomLevel(clamped);
    _currentZoomLevel = clamped;
  }

  @override
  double get currentZoomLevel => _currentZoomLevel;

  @override
  double get maxZoomLevel => _maxZoomLevel;

  @override
  Future<void> setFocusPoint({required double x, required double y}) async {
    _assertInitialised();
    await _channel.setFocusPoint(x: x, y: y);
  }

  @override
  Future<void> adjustExposure(double delta) async {
    _assertInitialised();
    await _channel.adjustExposure(delta);
  }

  @override
  Future<void> setAspectRatio(NovaAspectRatio ratio) async {
    _assertInitialised();
    await _channel.setAspectRatio(ratio);
    _currentAspectRatio = ratio;
  }

  @override
  NovaAspectRatio get currentAspectRatio => _currentAspectRatio;

  @override
  Future<void> resetToAutoFocus() async {
    _assertInitialised();
    await _channel.resetToAutoFocus();
    _currentZoomLevel = 1.0;
  }

  // ─────────────────────────────────────────────────────────
  // Recording timer
  // ─────────────────────────────────────────────────────────

  void _startRecordingTimer() {
    _recordingDuration = Duration.zero;
    _durationController.add(_recordingDuration);
    _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _recordingDuration += const Duration(seconds: 1);
      if (!_durationController.isClosed) {
        _durationController.add(_recordingDuration);
      }
    });
  }

  void _stopRecordingTimer() {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    _recordingDuration = Duration.zero;
    if (!_durationController.isClosed) {
      _durationController.add(Duration.zero);
    }
  }

  // ─────────────────────────────────────────────────────────
  // Guards
  // ─────────────────────────────────────────────────────────

  void _assertInitialised() {
    if (!_isInitialised) throw const NovaCameraNotInitialisedException();
  }
}
