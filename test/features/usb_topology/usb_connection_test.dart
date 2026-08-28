import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/usb_topology/usb_connection.dart';

void main() {
  test(
    'converts Windows negotiated speed to a truthful USB protocol label',
    () {
      expect(UsbLinkSpeed.low.protocolLabel, 'USB 1.x');
      expect(UsbLinkSpeed.full.protocolLabel, 'USB 1.x');
      expect(UsbLinkSpeed.high.protocolLabel, 'USB 2.0');
      expect(UsbLinkSpeed.superSpeed.protocolLabel, 'USB 3.x');
      expect(UsbLinkSpeed.superSpeedPlus.protocolLabel, 'USB 3.2');
      expect(UsbLinkSpeed.disconnected.protocolLabel, '未连接');
      expect(UsbLinkSpeed.unknown.protocolLabel, '未知协议');
    },
  );

  test(
    'exposes the negotiated link rate separately from protocol generation',
    () {
      expect(UsbLinkSpeed.high.rateLabel, '480 Mb/s');
      expect(UsbLinkSpeed.superSpeed.rateLabel, '5 Gb/s');
      expect(UsbLinkSpeed.superSpeedPlus.rateLabel, '10 Gb/s 以上');
    },
  );
}
