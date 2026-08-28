import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/usb_topology/usb_connection.dart';
import 'package:vl822_usb_monitor/features/usb_topology/usb_port_mapper.dart';

UsbHubSnapshot hub({
  required String id,
  required int vendorId,
  required int productId,
  int portCount = 4,
}) => UsbHubSnapshot(
  id: id,
  name: 'USB Hub',
  vendorId: vendorId,
  productId: productId,
  ports: List.generate(
    portCount,
    (index) => UsbPortConnection(
      hubId: id,
      hubPortNumber: index + 1,
      speed: index == 0 ? UsbLinkSpeed.high : UsbLinkSpeed.disconnected,
      connected: index == 0,
    ),
  ),
);

void main() {
  test('prefers an exact VL822 VID and PID candidate', () {
    final fallback = hub(id: 'via', vendorId: 0x2109, productId: 0x2817);
    final vl822 = hub(id: 'vl822', vendorId: 0x2109, productId: 0x0822);
    expect(UsbPortMapper.selectVl822([fallback, vl822])?.id, 'vl822');
  });

  test(
    'maps hub ports one through four to logical ports zero through three',
    () {
      final selected = hub(id: 'vl822', vendorId: 0x2109, productId: 0x0822);
      final mapped = UsbPortMapper.mapLogicalPorts(selected);
      expect(mapped, hasLength(4));
      expect(mapped[0]?.hubPortNumber, 1);
      expect(mapped[3]?.hubPortNumber, 4);
    },
  );

  test('honors a saved logical-to-physical port calibration', () {
    final selected = hub(id: 'vl822', vendorId: 0x2109, productId: 0x0822);
    final mapped = UsbPortMapper.mapLogicalPorts(
      selected,
      logicalToHubPort: const [4, 3, 2, 1],
    );
    expect(mapped[0]?.hubPortNumber, 4);
    expect(mapped[3]?.hubPortNumber, 1);
  });
}
