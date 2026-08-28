import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/usb_topology/usb_connection.dart';
import 'package:vl822_usb_monitor/features/usb_topology/windows_usb_topology_service.dart';

void main() {
  test('decodes the native Windows hub snapshot without guessing speed', () {
    final hubs = WindowsUsbTopologyService.decodeHubs([
      {
        'id': r'USB\\VID_2109&PID_0822\\1',
        'name': 'VIA Labs VL822 USB Hub',
        'vendorId': 0x2109,
        'productId': 0x0822,
        'ports': [
          {
            'port': 1,
            'connected': true,
            'speed': 'superSpeed',
            'vendorId': 0x1234,
            'productId': 0x5678,
            'deviceName': 'USB Storage',
          },
          {'port': 2, 'connected': false, 'speed': 'disconnected'},
        ],
      },
    ]);
    expect(hubs, hasLength(1));
    expect(hubs.single.isVl822, isTrue);
    expect(hubs.single.ports.first.speed, UsbLinkSpeed.superSpeed);
    expect(hubs.single.ports.first.deviceName, 'USB Storage');
    expect(hubs.single.ports.last.speed, UsbLinkSpeed.disconnected);
  });

  test('unknown native speed remains unknown', () {
    final hubs = WindowsUsbTopologyService.decodeHubs([
      {
        'id': 'hub',
        'name': 'hub',
        'vendorId': 0,
        'productId': 0,
        'ports': [
          {'port': 1, 'connected': true, 'speed': 'futureSpeed'},
        ],
      },
    ]);
    expect(hubs.single.ports.single.speed, UsbLinkSpeed.unknown);
  });
}
