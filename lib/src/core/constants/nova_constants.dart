/// Central enum definitions for the nova_picker package.
/// All enums used across domain, data, and presentation layers
/// are declared here to avoid circular dependencies.
library nova_constants;

// ─── Media type ────────────────────────────────────────────────

/// The type of media asset.
enum NovaMediaType {
  /// A still image (JPEG, PNG, HEIC, WebP, etc.)
  image,

  /// A video file (MP4, MOV, etc.)
  video,

  /// Both images and videos are included.
  mixed,
}

// ─── Picker mode ───────────────────────────────────────────────

/// How the gallery picker is presented to the user.
enum NovaPickerMode {
  /// Presented as a draggable bottom sheet.
  sheet,

  /// Embedded inline as a Flutter widget.
  widget,

  /// Attached to an existing widget (e.g. a chat input bar).
  attachTo,
}

// ─── Selection mode ────────────────────────────────────────────

/// Whether the user can select one or many media assets.
enum NovaSelectionMode {
  /// Only one asset may be selected at a time.
  single,

  /// Multiple assets may be selected up to [PickerOptions.maxCount].
  multiple,
}

// ─── Grid column count ─────────────────────────────────────────

/// The number of columns shown in the media grid.
enum NovaGridColumns {
  /// 2 columns — large tiles.
  two,

  /// 3 columns — default.
  three,

  /// 4 columns — compact tiles.
  four,
}

// ─── Camera lens direction ─────────────────────────────────────

/// Which camera lens is active.
enum NovaCameraLens {
  /// The rear-facing (world) camera.
  rear,

  /// The front-facing (selfie) camera.
  front,
}

// ─── Flash mode ────────────────────────────────────────────────

/// The flash/torch mode of the camera.
enum NovaFlashMode {
  /// Flash is disabled.
  off,

  /// Flash fires on every capture.
  on,

  /// Flash fires only when the scene is dark.
  auto,

  /// Torch (continuous light) is on.
  torch,
}

// ─── Aspect ratio ──────────────────────────────────────────────

/// The capture and crop aspect ratio.
enum NovaAspectRatio {
  /// No fixed ratio — free crop.
  free,

  /// 1:1 square.
  square,

  /// 4:3 standard.
  ratio4x3,

  /// 16:9 widescreen.
  ratio16x9,

  /// 9:16 portrait (stories/reels).
  ratio9x16,

  /// 3:4 portrait standard.
  ratio3x4,

  /// Full sensor / screen size.
  full,
}

// ─── Video quality ─────────────────────────────────────────────

/// The recording quality for video capture.
enum NovaVideoQuality {
  /// Low quality — small file size.
  low,

  /// Medium quality — balanced.
  medium,

  /// High quality — 1080p target.
  high,

  /// Maximum quality — highest resolution the device supports.
  max,
}

// ─── Self-timer ────────────────────────────────────────────────

/// The camera self-timer delay before capture.
enum NovaSelfTimer {
  /// No delay.
  off,

  /// 3-second delay.
  threeSeconds,

  /// 5-second delay.
  fiveSeconds,

  /// 10-second delay.
  tenSeconds,
}

// ─── Playback speed ────────────────────────────────────────────

/// Video playback / export speed multiplier.
enum NovaPlaybackSpeed {
  /// Half speed (0.5×).
  half,

  /// Normal speed (1×).
  normal,

  /// One-and-a-half speed (1.5×).
  onePointFive,

  /// Double speed (2×).
  double,
}

// ─── Brightness ────────────────────────────────────────────────

/// The brightness mode used when applying [NovaPickerTheme].
enum NovaBrightness {
  /// Dark theme.
  dark,

  /// Light theme.
  light,
}

// ─── Permission status ─────────────────────────────────────────

/// The result of a permission request.
enum NovaPermissionStatus {
  /// Permission was granted in full.
  granted,

  /// Permission was granted for a limited subset (iOS 14+ partial access).
  limited,

  /// Permission was denied by the user.
  denied,

  /// Permission is permanently denied — must open Settings.
  permanentlyDenied,

  /// Permission status has not been determined yet.
  undetermined,
}

// ─── Smart Recents grouping ────────────────────────────────────

/// Time-based grouping used in the Smart Recents folder.
enum NovaRecentsGroup {
  /// Assets captured today.
  today,

  /// Assets captured within the current week.
  thisWeek,

  /// Assets captured within the current month.
  thisMonth,

  /// Assets older than the current month.
  older,
}
