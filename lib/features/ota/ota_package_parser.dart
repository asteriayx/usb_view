import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../../core/protocol/protocol_constants.dart';
import 'ota_package.dart';

abstract final class OtaPackageParser {
  static const footerSize = 16;

  static Future<OtaPackage> parse(String path) async {
    final file = File(path);
    final length = await file.length();
    if (length <= footerSize) throw const FormatException('不是有效的签名固件');
    final handle = await file.open();
    try {
      await handle.setPosition(length - footerSize);
      final footer = await handle.read(footerSize);
      if (footer.length != footerSize ||
          ascii.decode(footer.sublist(0, 9), allowInvalid: true) !=
              OtaProtocol.packageMagic ||
          footer[9] != OtaProtocol.packageVersion) {
        throw const FormatException('固件未签名或格式版本不支持');
      }
      final data = ByteData.sublistView(Uint8List.fromList(footer));
      final manifestLength = data.getUint32(10, Endian.little);
      final signatureLength = data.getUint16(14, Endian.little);
      final imageSize = length - footerSize - manifestLength - signatureLength;
      if (imageSize <= 0 || manifestLength <= 0 || signatureLength < 4) {
        throw const FormatException('固件长度字段无效');
      }
      await handle.setPosition(imageSize);
      final canonical = Uint8List.fromList(await handle.read(manifestLength));
      final signature = Uint8List.fromList(await handle.read(signatureLength));
      if (canonical.length != manifestLength ||
          signature.length != signatureLength ||
          signature.first != 0x30) {
        throw const FormatException('签名元数据不完整');
      }
      final dynamic decoded;
      try {
        decoded = jsonDecode(utf8.decode(canonical));
      } catch (_) {
        throw const FormatException('固件清单 JSON 无效');
      }
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('固件清单无效');
      }
      final model = decoded['model'];
      final version = decoded['version'];
      final manifestImageSize = decoded['image_size'];
      final hashHex = decoded['sha256'];
      final protocol = decoded['protocol'];
      if (decoded['format'] != OtaProtocol.packageVersion ||
          model != OtaProtocol.targetModel ||
          manifestImageSize != imageSize ||
          protocol is! int ||
          hashHex is! String ||
          version is! String ||
          !RegExp(
            r'^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?$',
          ).hasMatch(version)) {
        throw const FormatException('固件型号、版本或长度不匹配');
      }
      final digest = await _hashImage(handle, imageSize);
      if (digest.toString().toLowerCase() != hashHex.toLowerCase()) {
        throw const FormatException('固件 SHA-256 校验失败');
      }
      return OtaPackage(
        path: path,
        imageSize: imageSize,
        model: model as String,
        version: version,
        protocolVersion: protocol,
        sha256Hex: hashHex,
        digest: Uint8List.fromList(digest.bytes),
        canonicalManifest: canonical,
        signature: signature,
      );
    } finally {
      await handle.close();
    }
  }

  static Future<Digest> _hashImage(
    RandomAccessFile handle,
    int imageSize,
  ) async {
    await handle.setPosition(0);
    final digestSink = _DigestSink();
    final sink = sha256.startChunkedConversion(digestSink);
    var remaining = imageSize;
    while (remaining > 0) {
      final bytes = await handle.read(
        remaining > 64 * 1024 ? 64 * 1024 : remaining,
      );
      if (bytes.isEmpty) throw const FormatException('固件镜像被截断');
      sink.add(bytes);
      remaining -= bytes.length;
    }
    sink.close();
    final result = digestSink.value;
    if (result == null) throw const FormatException('无法计算固件摘要');
    return result;
  }
}

final class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}
