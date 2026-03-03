import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'nova_picker_method_channel.dart';

abstract class NovaPickerPlatform extends PlatformInterface {
  /// Constructs a NovaPickerPlatform.
  NovaPickerPlatform() : super(token: _token);

  static final Object _token = Object();

  static NovaPickerPlatform _instance = MethodChannelNovaPicker();

  /// The default instance of [NovaPickerPlatform] to use.
  ///
  /// Defaults to [MethodChannelNovaPicker].
  static NovaPickerPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [NovaPickerPlatform] when
  /// they register themselves.
  static set instance(NovaPickerPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
