import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/core/protocol/payload_codec.dart';

void main() {
  test('decodes four port records and hundredth SI units', () {
    final data = ByteData(68)..setUint32(0, 1234, Endian.little);
    for (var i = 0; i < 4; i++) {
      final o = 4 + i * 16;
      data
        ..setUint8(o, 7)
        ..setUint8(o + 1, i == 2 ? 2 : 0)
        ..setUint8(o + 2, i == 2 ? 1 : 0)
        ..setInt32(o + 4, 508, Endian.little)
        ..setInt32(o + 8, 42 + i, Endian.little)
        ..setInt32(o + 12, 213 + i, Endian.little);
    }
    final snapshot = PayloadCodec.decodeSnapshot(data.buffer.asUint8List());
    expect(snapshot.uptimeSeconds, 1234);
    expect(snapshot.ports, hasLength(4));
    expect(snapshot.ports.first.voltage, 5.08);
    expect(snapshot.ports.first.current, 0.42);
    expect(snapshot.ports.first.power, 2.13);
    expect(snapshot.ports[2].isOverCurrent, isTrue);
  });

  test('decodes extended telemetry with wifi and sensor state', () {
    final data = ByteData(72)
      ..setUint32(0, 9876, Endian.little)
      ..setUint8(4, 1)
      ..setInt8(5, -54)
      ..setUint8(6, 0x0f);
    for (var i = 0; i < 4; i++) {
      final o = 8 + i * 16;
      data
        ..setUint8(o, 7)
        ..setInt32(o + 4, 508, Endian.little)
        ..setInt32(o + 8, 124, Endian.little)
        ..setInt32(o + 12, 630, Endian.little);
    }

    final snapshot = PayloadCodec.decodeTelemetry(data.buffer.asUint8List());
    expect(snapshot.uptimeMilliseconds, 9876);
    expect(snapshot.wifiConnected, isTrue);
    expect(snapshot.rssiDbm, -54);
    expect(snapshot.sensorOnlineMask, 0x0f);
    expect(snapshot.ports.first.voltage, 5.08);
    expect(snapshot.ports.first.current, 1.24);
    expect(snapshot.ports.first.power, 6.30);
  });

  test('rejects truncated extended telemetry', () {
    expect(
      () => PayloadCodec.decodeTelemetry(const [1, 2, 3]),
      throwsFormatException,
    );
  });
}
