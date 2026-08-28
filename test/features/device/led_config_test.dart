import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/device/led_config.dart';

void main() {
  test('decodes enabled and disabled LED configuration', () {
    expect(LedConfigCodec.decode(const [1]), isTrue);
    expect(LedConfigCodec.decode(const [0]), isFalse);
  });

  test('rejects malformed LED configuration', () {
    expect(() => LedConfigCodec.decode(const []), throwsFormatException);
    expect(() => LedConfigCodec.decode(const [2]), throwsFormatException);
    expect(() => LedConfigCodec.decode(const [1, 0]), throwsFormatException);
  });
}
