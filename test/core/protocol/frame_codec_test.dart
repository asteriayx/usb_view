import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/core/protocol/frame_codec.dart';
import 'package:vl822_usb_monitor/core/protocol/protocol_frame.dart';

void main() {
  test('round trips a protocol frame', () {
    const frame = ProtocolFrame(
      flags: 1,
      messageId: 0x0102,
      sequence: 7,
      payload: [1, 2, 3],
    );
    final decoder = FrameDecoder()..add(FrameCodec.encode(frame));
    expect(decoder.takeFrames(), [frame]);
  });
  test('waits for fragmented and concatenated frames', () {
    const a = ProtocolFrame(flags: 1, messageId: 1, sequence: 1, payload: []);
    const b = ProtocolFrame(flags: 2, messageId: 2, sequence: 2, payload: [9]);
    final bytes = Uint8List.fromList([
      ...FrameCodec.encode(a),
      ...FrameCodec.encode(b),
    ]);
    final decoder = FrameDecoder()..add(bytes.sublist(0, 5));
    expect(decoder.takeFrames(), isEmpty);
    decoder.add(bytes.sublist(5));
    expect(decoder.takeFrames(), [a, b]);
  });
  test('drops corrupt data and resynchronizes', () {
    const frame = ProtocolFrame(
      flags: 4,
      messageId: 0x0302,
      sequence: 3,
      payload: [4],
    );
    final damaged = FrameCodec.encode(frame)..[8] ^= 0x20;
    final decoder = FrameDecoder()
      ..add(
        Uint8List.fromList([8, 7, ...damaged, ...FrameCodec.encode(frame)]),
      );
    expect(decoder.takeFrames(), [frame]);
  });
}
