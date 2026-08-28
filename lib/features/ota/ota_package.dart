import 'dart:typed_data';

final class OtaPackage {
  const OtaPackage({
    required this.path,
    required this.imageSize,
    required this.model,
    required this.version,
    required this.protocolVersion,
    required this.sha256Hex,
    required this.digest,
    required this.canonicalManifest,
    required this.signature,
  });

  final String path;
  final int imageSize;
  final String model;
  final String version;
  final int protocolVersion;
  final String sha256Hex;
  final Uint8List digest;
  final Uint8List canonicalManifest;
  final Uint8List signature;
}
