import 'package:flutter/material.dart';
import 'package:nova_picker/nova_picker.dart';
import 'result_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  // ─────────────────────────────────────────────────────────
  // Gallery — images only, dark theme, up to 5
  // ─────────────────────────────────────────────────────────

  Future<void> _openGallery(BuildContext context) async {
    final List<MediaAsset>? assets = await NovaPicker.openSheet(
      context,
      options: const PickerOptions(
        mediaType: NovaMediaType.image,
        selectionMode: NovaSelectionMode.multiple,
        maxCount: 5,
      ),
    );
    if (assets == null || assets.isEmpty) return;
    if (!context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ResultScreen(assets: assets),
    ));
  }

  // ─────────────────────────────────────────────────────────
  // Gallery — mixed, green accent, up to 10
  // ─────────────────────────────────────────────────────────

  Future<void> _openMultiSelect(BuildContext context) async {
    final List<MediaAsset>? assets = await NovaPicker.openSheet(
      context,
      options: PickerOptions(
        mediaType: NovaMediaType.mixed,
        selectionMode: NovaSelectionMode.multiple,
        maxCount: 10,
        theme: NovaPickerTheme.defaults().copyWith(
          primaryColor: const Color(0xFF34C759),
        ),
      ),
    );
    if (assets == null || assets.isEmpty) return;
    if (!context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ResultScreen(assets: assets),
    ));
  }

  // ─────────────────────────────────────────────────────────
  // Gallery — light theme, images only, up to 3
  // ─────────────────────────────────────────────────────────

  Future<void> _openLightTheme(BuildContext context) async {
    final List<MediaAsset>? assets = await NovaPicker.openSheet(
      context,
      options: PickerOptions(
        mediaType: NovaMediaType.image,
        selectionMode: NovaSelectionMode.multiple,
        maxCount: 3,
        theme: NovaPickerTheme.light(),
      ),
    );
    if (assets == null || assets.isEmpty) return;
    if (!context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ResultScreen(assets: assets),
    ));
  }

  // ─────────────────────────────────────────────────────────
  // Gallery — single select
  // ─────────────────────────────────────────────────────────

  Future<void> _openSingleSelect(BuildContext context) async {
    final List<MediaAsset>? assets = await NovaPicker.openSheet(
      context,
      options: const PickerOptions(
        mediaType: NovaMediaType.image,
        selectionMode: NovaSelectionMode.single,
      ),
    );
    if (assets == null || assets.isEmpty) return;
    if (!context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ResultScreen(assets: assets),
    ));
  }

  // ─────────────────────────────────────────────────────────
  // Camera
  // ─────────────────────────────────────────────────────────

  Future<void> _openCamera(BuildContext context) async {
    final MediaAsset? asset = await NovaPicker.openCamera(
      context,
      options: const CameraOptions(
        initialLens: NovaCameraLens.rear,
        enableVideoCapture: true,
        maxVideoDuration: Duration(seconds: 60),
      ),
    );
    if (asset == null) return;
    if (!context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ResultScreen(assets: [asset]),
    ));
  }

  // ─────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F0F),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),

              // ── Header ──────────────────────────────
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFF6C63FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.photo_library_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nova Picker',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Flutter media picker plugin',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 40),

              // ── Gallery ──────────────────────────────
              const _SectionLabel(label: 'GALLERY'),
              const SizedBox(height: 12),

              _DemoButton(
                icon: Icons.photo_library_outlined,
                title: 'Pick Images',
                subtitle: 'Multi-select · Up to 5 · Dark theme',
                color: const Color(0xFF6C63FF),
                onTap: () => _openGallery(context),
              ),
              const SizedBox(height: 10),

              _DemoButton(
                icon: Icons.photo_library_rounded,
                title: 'Multi-Select Mixed',
                subtitle: 'Images + Videos · Up to 10 · Green accent',
                color: const Color(0xFF34C759),
                onTap: () => _openMultiSelect(context),
              ),
              const SizedBox(height: 10),

              _DemoButton(
                icon: Icons.light_mode_rounded,
                title: 'Light Theme',
                subtitle: 'Images only · Up to 3 · Light theme',
                color: const Color(0xFF007AFF),
                onTap: () => _openLightTheme(context),
              ),
              const SizedBox(height: 10),

              _DemoButton(
                icon: Icons.touch_app_rounded,
                title: 'Single Select',
                subtitle: 'One image · Single selection mode',
                color: const Color(0xFFFF9500),
                onTap: () => _openSingleSelect(context),
              ),

              const SizedBox(height: 32),

              // ── Camera ───────────────────────────────
              const _SectionLabel(label: 'CAMERA'),
              const SizedBox(height: 12),

              _DemoButton(
                icon: Icons.camera_alt_outlined,
                title: 'Open Camera',
                subtitle: 'Photo + video · Rear lens · 60s max',
                color: const Color(0xFFFF2D55),
                onTap: () => _openCamera(context),
              ),

              const Spacer(),

              // ── Footer ───────────────────────────────
              Center(
                child: Text(
                  'nova_picker • Built with Flutter',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.2),
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Section label
// ─────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        color: Colors.white38,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Demo button
// ─────────────────────────────────────────────────────────────

class _DemoButton extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _DemoButton({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C1E),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.06),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              color: Colors.white.withValues(alpha: 0.2),
              size: 14,
            ),
          ],
        ),
      ),
    );
  }
}
