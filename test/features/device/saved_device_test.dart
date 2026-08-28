import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/device/saved_device.dart';
import 'package:vl822_usb_monitor/features/device/saved_device_store.dart';

void main() {
  group('SavedDevice', () {
    test('round trips a complete device identity and normalizes MAC', () {
      final device = SavedDevice(
        mac: 'aa:bb:cc:dd:ee:ff',
        host: '192.168.1.20',
        port: 8015,
      );

      final restored = SavedDevice.fromJson(device.toJson());

      expect(restored, isNotNull);
      expect(restored!.mac, 'AA:BB:CC:DD:EE:FF');
      expect(restored.host, '192.168.1.20');
      expect(restored.port, 8015);
    });

    test('supports an IP-only identity', () {
      final device = SavedDevice(host: '192.168.1.21', port: 8015);

      expect(device.mac, isNull);
      expect(SavedDevice.fromJson(device.toJson())?.host, '192.168.1.21');
    });

    test('rejects malformed or incomplete JSON', () {
      expect(SavedDevice.fromJson('{broken'), isNull);
      expect(SavedDevice.fromJson('{"host":"","port":8015}'), isNull);
      expect(SavedDevice.fromJson('{"host":"192.168.1.20","port":0}'), isNull);
    });
  });

  test('memory store saves, loads, and clears the last device', () async {
    final store = MemorySavedDeviceStore();
    final device = SavedDevice(host: '192.168.1.20', port: 8015);

    await store.save(device);
    expect((await store.load())?.host, device.host);

    await store.clear();
    expect(await store.load(), isNull);
  });
}
