import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/core/network/device_link.dart';
import 'package:vl822_usb_monitor/features/device/reconnect_policy.dart';
import 'package:vl822_usb_monitor/features/device/saved_device.dart';

void main() {
  const policy = ReconnectPolicy();

  test('retry delay is capped at thirty seconds', () {
    expect(List.generate(6, policy.retryDelay), const [
      Duration(seconds: 2),
      Duration(seconds: 5),
      Duration(seconds: 10),
      Duration(seconds: 30),
      Duration(seconds: 30),
      Duration(seconds: 30),
    ]);
  });

  test('selects the saved MAC case-insensitively after an IP change', () {
    final saved = SavedDevice(
      mac: 'aa:bb:cc:dd:ee:ff',
      host: '192.168.1.20',
      port: 8015,
    );
    final moved = DiscoveredDevice(
      InternetAddress('192.168.1.88'),
      8015,
      'AA:BB:CC:DD:EE:FF',
    );

    expect(policy.selectDiscovered(saved, [moved]), same(moved));
  });

  test('selects the only device when there is no history', () {
    final only = DiscoveredDevice(
      InternetAddress('192.168.1.20'),
      8015,
      'AA:BB:CC:DD:EE:FF',
    );

    expect(policy.selectDiscovered(null, [only]), same(only));
  });

  test('does not guess when multiple devices exist without history', () {
    final devices = [
      DiscoveredDevice(
        InternetAddress('192.168.1.20'),
        8015,
        'AA:BB:CC:DD:EE:01',
      ),
      DiscoveredDevice(
        InternetAddress('192.168.1.21'),
        8015,
        'AA:BB:CC:DD:EE:02',
      ),
    ];

    expect(policy.selectDiscovered(null, devices), isNull);
  });

  test('falls back to the saved endpoint when discovery misses', () {
    final saved = SavedDevice(host: '192.168.1.20', port: 8015);

    expect(policy.fallbackEndpoint(saved), ('192.168.1.20', 8015));
  });
}
