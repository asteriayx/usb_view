import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/provisioning/ble_gatt_cache_policy.dart';

void main() {
  test('refreshes Android cache when either data characteristic is missing', () {
    expect(
      shouldRefreshBleGattCache(
        isAndroid: true,
        hasCommandRx: false,
        hasDataTx: true,
      ),
      isTrue,
    );
  });

  test('does not refresh a complete service or a non-Android device', () {
    expect(
      shouldRefreshBleGattCache(
        isAndroid: true,
        hasCommandRx: true,
        hasDataTx: true,
      ),
      isFalse,
    );
    expect(
      shouldRefreshBleGattCache(
        isAndroid: false,
        hasCommandRx: false,
        hasDataTx: false,
      ),
      isFalse,
    );
  });
}
