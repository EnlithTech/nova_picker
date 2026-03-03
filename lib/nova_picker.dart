
import 'nova_picker_platform_interface.dart';

class NovaPicker {
  Future<String?> getPlatformVersion() {
    return NovaPickerPlatform.instance.getPlatformVersion();
  }
}
