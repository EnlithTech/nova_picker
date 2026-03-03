import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'nova_picker_platform_interface.dart';

/// An implementation of [NovaPickerPlatform] that uses method channels.
class MethodChannelNovaPicker extends NovaPickerPlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel('nova_picker');

  @override
  Future<String?> getPlatformVersion() async {
    final version = await methodChannel.invokeMethod<String>('getPlatformVersion');
    return version;
  }
}
