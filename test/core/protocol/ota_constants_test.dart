import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/core/protocol/protocol_constants.dart';

void main() {
  test('OTA wire constants are frozen', () {
    expect(MessageId.otaGetInfo, 0x0501);
    expect(MessageId.otaBegin, 0x0502);
    expect(MessageId.otaChunk, 0x0503);
    expect(MessageId.otaEnd, 0x0504);
    expect(MessageId.otaAbort, 0x0505);
    expect(MessageId.otaStatus, 0x0506);
    expect(OtaProtocol.maxChunk, 768);
    expect(OtaProtocol.targetModel, 'VL822-USBMON-ESP32S3');
    expect(OtaProtocol.packageMagic, 'USBMONOTA');
  });
}
