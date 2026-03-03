import 'package:flutter_test/flutter_test.dart';
import 'package:nova_picker/nova_picker.dart';
import 'package:nova_picker/nova_picker_platform_interface.dart';
import 'package:nova_picker/nova_picker_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockNovaPickerPlatform
    with MockPlatformInterfaceMixin
    implements NovaPickerPlatform {

  @override
  Future<String?> getPlatformVersion() => Future.value('42');
}

void main() {
  final NovaPickerPlatform initialPlatform = NovaPickerPlatform.instance;

  test('$MethodChannelNovaPicker is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelNovaPicker>());
  });

  test('getPlatformVersion', () async {
    NovaPicker novaPickerPlugin = NovaPicker();
    MockNovaPickerPlatform fakePlatform = MockNovaPickerPlatform();
    NovaPickerPlatform.instance = fakePlatform;

    expect(await novaPickerPlugin.getPlatformVersion(), '42');
  });
}
