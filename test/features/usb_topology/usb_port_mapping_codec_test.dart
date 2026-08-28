import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/usb_topology/usb_port_mapping_codec.dart';

void main() {
  test('round trips a calibrated four-port mapping', () {
    const mapping = [4, 2, 1, 3];
    expect(
      UsbPortMappingCodec.decode(UsbPortMappingCodec.encode(mapping)),
      mapping,
    );
  });

  test('rejects missing, duplicate and out-of-range mappings', () {
    expect(UsbPortMappingCodec.decode(null), isNull);
    expect(UsbPortMappingCodec.decode('1,2,2,4'), isNull);
    expect(UsbPortMappingCodec.decode('1,2,3,5'), isNull);
  });
}
