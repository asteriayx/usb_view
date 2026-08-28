import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/provisioning/wifi_credentials.dart';

void main() {
  test('rejects an empty SSID with a user-facing message', () {
    expect(validateWifiCredentials('', 'password'), '请输入 Wi-Fi 名称（SSID）');
  });

  test('accepts a valid SSID and password', () {
    expect(validateWifiCredentials('Home_5G', '12345678'), isNull);
  });

  test('validates UTF-8 byte limits instead of character count', () {
    expect(validateWifiCredentials('测' * 11, ''), 'Wi-Fi 名称不能超过 32 个字节');
    expect(validateWifiCredentials('Home', '密' * 22), 'Wi-Fi 密码不能超过 63 个字节');
  });
}
