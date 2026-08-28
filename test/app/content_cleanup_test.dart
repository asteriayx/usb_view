import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('removes obsolete explanatory copy from production screens', () {
    final sources = [
      'lib/features/events/events_page.dart',
      'lib/features/settings/settings_page.dart',
      'lib/features/ota/ota_page.dart',
    ].map((path) => File(path).readAsStringSync()).join('\n');

    expect(sources, isNot(contains('只保存在本机')));
    expect(sources, isNot(contains("_InfoRow('VL822 协议', '不可读取')")));
    expect(sources, isNot(contains('设备端会再次校验 ECDSA 与 SHA-256')));
  });
}
