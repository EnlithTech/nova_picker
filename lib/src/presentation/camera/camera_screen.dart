import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../config/camera_options.dart';
import '../../core/constants/nova_constants.dart';
import '../../core/extensions/context_extensions.dart';
import '../../domain/entities/media_asset.dart';
import '../controllers/camera_controller.dart'
    show
        CameraController,
        CameraState,
        CameraInitial,
        CameraLoading,
        CameraPermissionDenied,
        CameraReady,
        CameraCountdown,
        CameraCaptureSuccess,
        CameraError;
import 'camera_controls.dart';
import 'capture_button.dart';
import 'focus_reticle.dart';
import 'gallery_strip.dart';
import '../../domain/usecases/fetch_media_usecase.dart';

class CameraScreen extends StatefulWidget {
  final CameraController controller;
  final CameraOptions options;
  final void Function(MediaAsset asset) onCapture;
  final VoidCallback onClose;
  final Future<List<int>?> Function({
    required MediaAsset asset,
    required int width,
    required int height,
  }) thumbnailProvider;

  final FetchMediaUseCase fetchMedia;

  const CameraScreen({
    super.key,
    required this.controller,
    required this.options,
    required this.onCapture,
    required this.onClose,
    required this.thumbnailProvider,
    required this.fetchMedia,
  });

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  /// Gallery assets pre-loaded from the device library on open.
  /// Newly captured assets are inserted at index 0 as they arrive.
  final List<MediaAsset> _stripAssets = [];
  MediaAsset? _previewAsset;
  double _baseZoom = 1.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    widget.controller.initialise();
    if (widget.options.showGalleryStrip) _loadGalleryAssets();
  }

  Future<void> _loadGalleryAssets() async {
    try {
      final List<MediaAsset> recent = await widget.fetchMedia.execute(
        FetchMediaParams(
          mediaType: widget.options.enableVideoCapture
              ? NovaMediaType.mixed
              : NovaMediaType.image,
          page: 0,
          pageSize: 10,
        ),
      );
      if (mounted) {
        setState(() {
          // Only add assets not already in the strip
          for (final MediaAsset a in recent) {
            if (!_stripAssets.any((s) => s.id == a.id)) {
              _stripAssets.add(a);
            }
          }
        });
      }
    } catch (_) {
      // Permission denied or no assets — strip stays empty
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (widget.controller.state is CameraPermissionDenied) {
        widget.controller.initialise();
      }
    }
  }

  // ─────────────────────────────────────────────────────────
  // Gesture handlers
  // ─────────────────────────────────────────────────────────

  void _onTapToFocus(TapUpDetails details, Size previewSize) {
    final double x = details.localPosition.dx / previewSize.width;
    final double y = details.localPosition.dy / previewSize.height;
    widget.controller.setFocusPoint(x: x, y: y);
  }

  void _onScaleStart(ScaleStartDetails details) {
    final CameraState state = widget.controller.state;
    if (state is CameraReady) _baseZoom = state.zoomLevel;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    final double newZoom =
        (_baseZoom * details.scale).clamp(1.0, widget.options.maxZoomLevel);
    widget.controller.setZoom(newZoom);
  }

  void _onCaptureTap() => widget.controller.capturePhoto();
  void _onStartRecording() => widget.controller.startRecording();
  void _onStopRecording() => widget.controller.stopRecording();

  // ─────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: StreamBuilder<CameraState>(
        stream: widget.controller.stream,
        initialData: widget.controller.state,
        builder: (context, snapshot) {
          final CameraState state = snapshot.data ?? const CameraInitial();

          return switch (state) {
            CameraInitial() || CameraLoading() => const _LoadingView(),
            CameraPermissionDenied(status: final status) =>
              _PermissionDeniedView(
                status: status,
                rationaleTitle: widget.options.permissionRationaleTitle,
                rationaleMessage: widget.options.permissionRationaleMessage,
                onClose: widget.onClose,
                onRequestPermission: widget.controller.initialise,
              ),
            CameraError(exception: final e) => _ErrorView(
                message: e.toString(),
                onClose: widget.onClose,
              ),
            CameraCountdown(secondsRemaining: final secs) => Stack(
                children: [
                  // Keep preview visible during countdown
                  const _BlackPreview(),
                  SelfTimerCountdownOverlay(secondsRemaining: secs),
                ],
              ),
            CameraCaptureSuccess(asset: final asset) =>
              _handleCaptureSuccess(asset, context),
            CameraReady() => _buildReadyUI(context, state),
          };
        },
      ),
    );
  }

  Widget _handleCaptureSuccess(MediaAsset asset, BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {
          if (!_stripAssets.any((a) => a.id == asset.id)) {
            _stripAssets.insert(0, asset);
          }
        });
      }
    });
    final CameraState current = widget.controller.state;
    if (current is CameraReady) return _buildReadyUI(context, current);
    return const _LoadingView();
  }

  Widget _buildReadyUI(BuildContext context, CameraReady state) {
    final Size screenSize = MediaQuery.sizeOf(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        // ── Live camera preview via Flutter Texture ───────
        GestureDetector(
          onTapUp: (details) => _onTapToFocus(details, screenSize),
          onScaleStart: _onScaleStart,
          onScaleUpdate: _onScaleUpdate,
          child: _AspectRatioCrop(
            ratio: state.aspectRatio,
            // Texture widget renders the native camera surface
            // registered by the native side via TextureRegistry.
            child: Texture(textureId: state.textureId),
          ),
        ),

        // ── Grid overlay ──────────────────────────────────
        if (state.showGrid) const _GridOverlay(),

        // ── Focus reticle ─────────────────────────────────
        if (state.isFocusing && state.focusX != null && state.focusY != null)
          FocusReticle(
            x: state.focusX!,
            y: state.focusY!,
            onExposureChanged: widget.controller.adjustExposure,
          ),

        // ── Top controls bar ──────────────────────────────
        Positioned(
          top: context.topSafeArea + 8,
          left: 0,
          right: 0,
          child: _TopControlsBar(
            state: state,
            options: widget.options,
            controller: widget.controller,
            onClose: widget.onClose,
          ),
        ),

        // ── Recording timer ───────────────────────────────
        if (state.isRecording)
          Positioned(
            top: context.topSafeArea + 8,
            left: 0,
            right: 0,
            child: Center(
              child: RecordingTimerDisplay(
                duration: state.recordingDuration,
              ),
            ),
          ),

        // ── Aspect ratio selector ─────────────────────────
        Positioned(
          bottom: context.bottomSafeArea + 160,
          left: 0,
          right: 0,
          child: AspectRatioSelector(
            selected: state.aspectRatio,
            onSelected: widget.controller.setAspectRatio,
            hapticsEnabled: widget.options.hapticsEnabled,
          ),
        ),

        // ── Bottom controls row ───────────────────────────
        Positioned(
          bottom: context.bottomSafeArea + 48,
          left: 0,
          right: 0,
          child: _BottomControlsRow(
            state: state,
            capturedAssets: _stripAssets,
            thumbnailProvider: widget.thumbnailProvider,
            options: widget.options,
            controller: widget.controller,
            onCapture: _onCaptureTap,
            onStartRecording: _onStartRecording,
            onStopRecording: _onStopRecording,
            onThumbnailTap: (asset) => setState(() => _previewAsset = asset),
            hapticsEnabled: widget.options.hapticsEnabled,
          ),
        ),
        // ── Captured asset preview overlay ────────────────
        if (_previewAsset != null)
          Positioned.fill(
            child: CapturedAssetPreview(
              asset: _previewAsset!,
              thumbnailProvider: widget.thumbnailProvider,
              onDismiss: () => setState(() => _previewAsset = null),
              onUsePhoto: () {
                widget.onCapture(_previewAsset!);
                setState(() => _previewAsset = null);
              },
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Top controls bar
// ─────────────────────────────────────────────────────────────

class _TopControlsBar extends StatelessWidget {
  final CameraReady state;
  final CameraOptions options;
  final CameraController controller;
  final VoidCallback onClose;

  const _TopControlsBar({
    required this.state,
    required this.options,
    required this.controller,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _IconCircleButton(icon: Icons.close_rounded, onTap: onClose),
          if (options.enableFlashControl)
            FlashButton(
              mode: state.flashMode,
              onTap: controller.cycleFlash,
              hapticsEnabled: options.hapticsEnabled,
            ),
          if (options.enableSelfTimer)
            SelfTimerButton(
              timer: state.selfTimer,
              onTap: controller.cycleSelfTimer,
              hapticsEnabled: options.hapticsEnabled,
            ),
          GridToggleButton(
            showGrid: state.showGrid,
            onTap: controller.toggleGrid,
            hapticsEnabled: options.hapticsEnabled,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Bottom controls row
// ─────────────────────────────────────────────────────────────

class _BottomControlsRow extends StatelessWidget {
  final CameraReady state;
  final List<MediaAsset> capturedAssets;
  final Future<List<int>?> Function({
    required MediaAsset asset,
    required int width,
    required int height,
  }) thumbnailProvider;
  final CameraOptions options;
  final CameraController controller;
  final VoidCallback onCapture;
  final VoidCallback onStartRecording;
  final VoidCallback onStopRecording;
  final void Function(MediaAsset) onThumbnailTap;
  final bool hapticsEnabled;

  const _BottomControlsRow({
    required this.state,
    required this.capturedAssets,
    required this.thumbnailProvider,
    required this.options,
    required this.controller,
    required this.onCapture,
    required this.onStartRecording,
    required this.onStopRecording,
    required this.onThumbnailTap,
    required this.hapticsEnabled,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 80,
          height: 56,
          child: capturedAssets.isEmpty
              ? const SizedBox(width: 56, height: 56)
              : GalleryStrip(
                  assets: capturedAssets.take(5).toList(),
                  thumbnailProvider: thumbnailProvider,
                  onThumbnailTap: onThumbnailTap,
                  hapticsEnabled: hapticsEnabled,
                ),
        ),
        CaptureButton(
          isRecording: state.isRecording,
          recordingDuration: state.recordingDuration,
          maxDuration: options.maxVideoDuration,
          onCapture: onCapture,
          onStartRecording: onStartRecording,
          onStopRecording: onStopRecording,
          enabled: true,
        ),
        SizedBox(
          width: 80,
          child: Center(
            child: LensFlipButton(
              currentLens: state.lens,
              onFlip: controller.flipLens,
              hapticsEnabled: hapticsEnabled,
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Aspect ratio crop wrapper
// ─────────────────────────────────────────────────────────────

class _AspectRatioCrop extends StatelessWidget {
  final NovaAspectRatio ratio;
  final Widget child;

  const _AspectRatioCrop({required this.ratio, required this.child});

  @override
  Widget build(BuildContext context) {
    final double? r = ratio.ratio;
    if (r == null) return child;
    return Center(child: AspectRatio(aspectRatio: r, child: child));
  }
}

// ─────────────────────────────────────────────────────────────
// Grid overlay
// ─────────────────────────────────────────────────────────────

class _GridOverlay extends StatelessWidget {
  const _GridOverlay();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _GridPainter(), size: Size.infinite);
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.3)
      ..strokeWidth = 0.5;
    for (int i = 1; i <= 2; i++) {
      final double x = size.width * i / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (int i = 1; i <= 2; i++) {
      final double y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ─────────────────────────────────────────────────────────────
// Black preview (used during countdown — no placeholder icon)
// ─────────────────────────────────────────────────────────────

class _BlackPreview extends StatelessWidget {
  const _BlackPreview();

  @override
  Widget build(BuildContext context) => const ColoredBox(color: Colors.black);
}

// ─────────────────────────────────────────────────────────────
// Icon circle button
// ─────────────────────────────────────────────────────────────

class _IconCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _IconCircleButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          color: Colors.black38,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Loading / error / permission views
// ─────────────────────────────────────────────────────────────

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) => const Center(
        child: CircularProgressIndicator(color: Colors.white54, strokeWidth: 2),
      );
}

class _PermissionDeniedView extends StatelessWidget {
  final NovaPermissionStatus status;
  final String rationaleTitle;
  final String rationaleMessage;
  final VoidCallback onClose;
  final VoidCallback onRequestPermission;

  const _PermissionDeniedView({
    required this.status,
    required this.rationaleTitle,
    required this.rationaleMessage,
    required this.onClose,
    required this.onRequestPermission,
  });

  @override
  Widget build(BuildContext context) {
    final bool isPermanent = status == NovaPermissionStatus.permanentlyDenied;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.camera_alt_outlined,
                color: Colors.white54, size: 56),
            const SizedBox(height: 16),
            Text(
              rationaleTitle,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              isPermanent
                  ? 'Please enable camera access in Settings to continue.'
                  : rationaleMessage,
              style: const TextStyle(
                  color: Colors.white54, fontSize: 14, height: 1.5),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: onClose,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 11),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white24),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text('Close',
                        style: TextStyle(color: Colors.white70, fontSize: 15)),
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: isPermanent
                      ? () async {
                          const MethodChannel settingsChannel =
                              MethodChannel('com.novapicker/settings');
                          try {
                            await settingsChannel
                                .invokeMethod<void>('openAppSettings');
                          } catch (_) {}
                        }
                      : onRequestPermission,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 11),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      isPermanent ? 'Open Settings' : 'Grant Access',
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onClose;

  const _ErrorView({required this.message, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded,
                color: Colors.redAccent, size: 48),
            const SizedBox(height: 12),
            const Text('Camera Error',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(message,
                style: const TextStyle(color: Colors.white54, fontSize: 12),
                textAlign: TextAlign.center),
            const SizedBox(height: 24),
            TextButton(
              onPressed: onClose,
              child: const Text('Close', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}
