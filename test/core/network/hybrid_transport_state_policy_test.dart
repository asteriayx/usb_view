import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/core/network/hybrid_transport_state_policy.dart';

void main() {
  test('Wi-Fi loss falls back to permitted available BLE', () {
    expect(
      selectFallbackTransport(
        wifiAvailable: false,
        bleAvailable: true,
        allowWifi: true,
        allowBle: true,
      ),
      FallbackTransport.ble,
    );
  });

  test('BLE loss falls back to permitted available Wi-Fi', () {
    expect(
      selectFallbackTransport(
        wifiAvailable: true,
        bleAvailable: false,
        allowWifi: true,
        allowBle: true,
      ),
      FallbackTransport.wifi,
    );
  });

  test('no available transport reports disconnected', () {
    expect(
      selectFallbackTransport(
        wifiAvailable: false,
        bleAvailable: false,
        allowWifi: true,
        allowBle: true,
      ),
      FallbackTransport.none,
    );
  });
}
