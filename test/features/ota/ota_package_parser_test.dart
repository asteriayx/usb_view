import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/ota/ota_package_parser.dart';

Future<File> packageFile({String model = 'VL822-USBMON-ESP32S3'}) async {
  final image = Uint8List.fromList(List<int>.generate(1000, (i) => i & 0xff));
  final manifest = utf8.encode(
    jsonEncode({
      'format': 1,
      'image_size': image.length,
      'model': model,
      'protocol': 1,
      'sha256': sha256.convert(image).toString(),
      'version': '1.1.0',
    }),
  );
  final signature = <int>[0x30, 0x02, 0x01, 0x00];
  final footer = ByteData(16)
    ..buffer.asUint8List(0, 9).setAll(0, ascii.encode('USBMONOTA'))
    ..setUint8(9, 1)
    ..setUint32(10, manifest.length, Endian.little)
    ..setUint16(14, signature.length, Endian.little);
  final dir = await Directory.systemTemp.createTemp('usbmon_ota_test');
  final file = File('${dir.path}/firmware-signed.bin');
  await file.writeAsBytes([
    ...image,
    ...manifest,
    ...signature,
    ...footer.buffer.asUint8List(),
  ]);
  return file;
}

void main() {
  test('parses and hashes a valid signed container', () async {
    final file = await packageFile();
    final package = await OtaPackageParser.parse(file.path);
    expect(package.version, '1.1.0');
    expect(package.imageSize, 1000);
    expect(package.model, 'VL822-USBMON-ESP32S3');
    expect(package.signature, isNotEmpty);
  });

  test('rejects wrong target model', () async {
    final file = await packageFile(model: 'WRONG');
    expect(() => OtaPackageParser.parse(file.path), throwsFormatException);
  });

  test('rejects an ordinary unsigned bin', () async {
    final dir = await Directory.systemTemp.createTemp('usbmon_unsigned');
    final file = File('${dir.path}/firmware.bin');
    await file.writeAsBytes(List<int>.filled(128, 0xAA));
    expect(() => OtaPackageParser.parse(file.path), throwsFormatException);
  });
}
