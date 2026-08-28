import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/core/protocol/crc16.dart';

void main() {
  test('CRC16 CCITT-FALSE matches the canonical vector', () {
    expect(Crc16.ccittFalse('123456789'.codeUnits), 0x29B1);
  });
}
