import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/provisioning/ble_connection_error.dart';

void main() {
  test('classifies Android GATT 133 as retryable', () {
    expect(isRetryableBleConnectionError('android-code: 133'), isTrue);
    expect(isRetryableBleConnectionError('ANDROID_SPECIFIC_ERROR 133'), isTrue);
  });

  test('does not retry firmware compatibility errors', () {
    expect(isRetryableBleConnectionError('缺少 BLE 数据特征'), isFalse);
  });
}
