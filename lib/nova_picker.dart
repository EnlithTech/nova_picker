/// Nova Picker — a zero-dependency Flutter media picker plugin.
///
/// Import this single file to access all public Nova Picker APIs:
/// ```dart
/// import 'package:nova_picker/nova_picker.dart';
/// ```
library nova_picker;

// ─────────────────────────────────────────────────────────────
// Entry points
// ─────────────────────────────────────────────────────────────

export 'src/presentation/nova_picker.dart';
export 'src/presentation/nova_picker_widget.dart';

// ─────────────────────────────────────────────────────────────
// Configuration
// ─────────────────────────────────────────────────────────────

export 'src/config/picker_options.dart';
export 'src/config/camera_options.dart';
export 'src/config/edit_options.dart';

// ─────────────────────────────────────────────────────────────
// Domain entities
// ─────────────────────────────────────────────────────────────

export 'src/domain/entities/media_asset.dart';
export 'src/domain/entities/media_folder.dart';
export 'src/domain/entities/media_result.dart';

// ─────────────────────────────────────────────────────────────
// Constants / enums
// ─────────────────────────────────────────────────────────────

export 'src/core/constants/nova_constants.dart';

// ─────────────────────────────────────────────────────────────
// Theming
// ─────────────────────────────────────────────────────────────

export 'src/presentation/theme/nova_picker_theme.dart';

// ─────────────────────────────────────────────────────────────
// Errors
// ─────────────────────────────────────────────────────────────

export 'src/core/errors/nova_exceptions.dart';

// ─────────────────────────────────────────────────────────────
// Context extensions (opt-in)
// ─────────────────────────────────────────────────────────────

export 'src/core/extensions/context_extensions.dart';
