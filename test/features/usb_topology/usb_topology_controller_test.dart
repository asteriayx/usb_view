import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/usb_topology/usb_connection.dart';
import 'package:vl822_usb_monitor/features/usb_topology/usb_topology_controller.dart';

void main() {
  test(
    'refresh selects VL822 and exposes four mapped physical ports',
    () async {
      final controller = UsbTopologyController(
        scan: () async => [
          UsbHubSnapshot(
            id: 'vl822',
            name: 'VL822',
            vendorId: 0x2109,
            productId: 0x0822,
            ports: List.generate(
              4,
              (index) => UsbPortConnection(
                hubId: 'vl822',
                hubPortNumber: index + 1,
                speed: UsbLinkSpeed.high,
                connected: true,
              ),
            ),
          ),
        ],
      );

      await controller.refresh();

      expect(controller.selectedHub?.id, 'vl822');
      expect(controller.logicalPorts.map((port) => port?.hubPortNumber), [
        1,
        2,
        3,
        4,
      ]);
      expect(controller.error, isNull);
    },
  );

  test('refresh reports a clear state when no USB hub is present', () async {
    final controller = UsbTopologyController(scan: () async => const []);

    await controller.refresh();

    expect(controller.selectedHub, isNull);
    expect(controller.logicalPorts, everyElement(isNull));
    expect(controller.error, '未发现 USB Hub');
  });

  test(
    'keeps generic hub candidates available when VL822 is not present',
    () async {
      final controller = UsbTopologyController(
        scan: () async => [
          UsbHubSnapshot(
            id: 'generic',
            name: 'Generic SuperSpeed USB Hub',
            vendorId: 0x05e3,
            productId: 0x0626,
            ports: List.generate(
              4,
              (index) => UsbPortConnection(
                hubId: 'generic',
                hubPortNumber: index + 1,
                speed: UsbLinkSpeed.disconnected,
                connected: false,
              ),
            ),
          ),
        ],
      );

      await controller.refresh();

      expect(controller.availableHubs.map((hub) => hub.id), ['generic']);
      expect(controller.selectedHub, isNull);
    },
  );

  test(
    'manual hub selection maps generic hub ports and persists the hub id',
    () async {
      String? savedHubId;
      final controller = UsbTopologyController(
        scan: () async => [
          UsbHubSnapshot(
            id: 'generic',
            name: 'Generic SuperSpeed USB Hub',
            vendorId: 0x05e3,
            productId: 0x0626,
            ports: List.generate(
              4,
              (index) => UsbPortConnection(
                hubId: 'generic',
                hubPortNumber: index + 1,
                speed: UsbLinkSpeed.high,
                connected: index == 0,
              ),
            ),
          ),
        ],
        saveHubId: (id) async => savedHubId = id,
      );

      await controller.refresh();
      await controller.selectHub('generic');

      expect(savedHubId, 'generic');
      expect(controller.selectedHub?.id, 'generic');
      expect(controller.logicalPorts.map((port) => port?.hubPortNumber), [
        1,
        2,
        3,
        4,
      ]);
      expect(controller.error, isNull);
    },
  );

  test(
    'restores a saved hub id when automatic VL822 matching is unavailable',
    () async {
      final controller = UsbTopologyController(
        scan: () async => [
          UsbHubSnapshot(
            id: 'generic',
            name: 'Generic SuperSpeed USB Hub',
            vendorId: 0x05e3,
            productId: 0x0626,
            ports: List.generate(
              4,
              (index) => UsbPortConnection(
                hubId: 'generic',
                hubPortNumber: index + 1,
                speed: UsbLinkSpeed.full,
                connected: true,
              ),
            ),
          ),
        ],
        loadHubId: () async => 'generic',
      );

      await controller.start();

      expect(controller.selectedHub?.id, 'generic');
      expect(controller.error, isNull);
    },
  );
}
