import 'dart:typed_data';
import 'crc16.dart';
import 'protocol_frame.dart';

final class FrameCodec {
  static const headerLength = 12;
  static Uint8List encode(ProtocolFrame frame) {
    if (frame.payload.length > 1024) {
      throw const FormatException('Payload exceeds 1024 bytes');
    }
    final data = ByteData(headerLength + frame.payload.length + 2);
    data
      ..setUint8(0, 0x55)
      ..setUint8(1, 0xAA)
      ..setUint8(2, 1)
      ..setUint8(3, frame.flags)
      ..setUint16(4, frame.messageId, Endian.little)
      ..setUint32(6, frame.sequence, Endian.little)
      ..setUint16(10, frame.payload.length, Endian.little);
    data.buffer.asUint8List().setRange(
      headerLength,
      headerLength + frame.payload.length,
      frame.payload,
    );
    data.setUint16(
      headerLength + frame.payload.length,
      Crc16.ccittFalse(
        data.buffer.asUint8List(0, headerLength + frame.payload.length),
      ),
      Endian.little,
    );
    return data.buffer.asUint8List();
  }
}

final class FrameDecoder {
  final List<int> _buffer = [];
  final List<ProtocolFrame> _frames = [];
  void add(List<int> bytes) {
    _buffer.addAll(bytes);
    _parse();
  }

  List<ProtocolFrame> takeFrames() {
    final result = List<ProtocolFrame>.of(_frames);
    _frames.clear();
    return result;
  }

  void _parse() {
    while (true) {
      while (_buffer.length >= 2 &&
          !(_buffer[0] == 0x55 && _buffer[1] == 0xAA)) {
        _buffer.removeAt(0);
      }
      if (_buffer.length < FrameCodec.headerLength) {
        return;
      }
      if (_buffer[2] != 1) {
        _buffer.removeAt(0);
        continue;
      }
      final header = ByteData.sublistView(
        Uint8List.fromList(_buffer.sublist(0, FrameCodec.headerLength)),
      );
      final length = header.getUint16(10, Endian.little);
      if (length > 1024) {
        _buffer.removeAt(0);
        continue;
      }
      final total = FrameCodec.headerLength + length + 2;
      if (_buffer.length < total) {
        return;
      }
      final candidate = Uint8List.fromList(_buffer.sublist(0, total));
      final actual = ByteData.sublistView(
        candidate,
      ).getUint16(total - 2, Endian.little);
      if (Crc16.ccittFalse(candidate.sublist(0, total - 2)) != actual) {
        _buffer.removeAt(0);
        continue;
      }
      _frames.add(
        ProtocolFrame(
          flags: candidate[3],
          messageId: header.getUint16(4, Endian.little),
          sequence: header.getUint32(6, Endian.little),
          payload: candidate.sublist(12, 12 + length),
        ),
      );
      _buffer.removeRange(0, total);
    }
  }
}
