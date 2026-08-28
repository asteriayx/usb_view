import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/core/network/hybrid_device_link.dart';
import 'package:vl822_usb_monitor/features/device/transport_online_policy.dart';

void main() {
  test('usable active BLE restores online state and suppresses recovery', () {
    expect(
      hasUsableBleTransport(
        activeTransport: ActiveTransport.ble,
        linkConnected: true,
      ),
      isTrue,
    );
  });

  test('disconnected BLE and Wi-Fi do not use BLE reconciliation', () {
    expect(
      hasUsableBleTransport(
        activeTransport: ActiveTransport.ble,
        linkConnected: false,
      ),
      isFalse,
    );
    expect(
      hasUsableBleTransport(
        activeTransport: ActiveTransport.wifi,
        linkConnected: true,
      ),
      isFalse,
    );
  });
}
