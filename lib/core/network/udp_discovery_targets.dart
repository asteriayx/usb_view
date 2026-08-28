import 'dart:io';

final class Ipv4InterfaceAddress {
  const Ipv4InterfaceAddress({required this.address, required this.netmask});

  final String address;
  final String netmask;
}

Future<List<Ipv4InterfaceAddress>> localIpv4DiscoveryInterfaces() async {
  final interfaces = await NetworkInterface.list(
    type: InternetAddressType.IPv4,
    includeLoopback: false,
    includeLinkLocal: false,
  );
  return [
    for (final interface in interfaces)
      for (final address in interface.addresses)
        if (address.type == InternetAddressType.IPv4)
          Ipv4InterfaceAddress(
            address: address.address,
            netmask: _defaultNetmask(address.address),
          ),
  ];
}

List<InternetAddress> udpDiscoveryTargets(
  Iterable<Ipv4InterfaceAddress> interfaces,
) {
  final targets = <String>{'255.255.255.255'};
  for (final interface in interfaces) {
    final address = _parseIpv4(interface.address);
    final netmask = _parseIpv4(interface.netmask);
    if (address == null || netmask == null) continue;
    if (_isLoopback(address) || _isLinkLocal(address) || _isZeroMask(netmask)) {
      continue;
    }
    final broadcast = address | (~netmask & 0xFFFFFFFF);
    targets.add(_formatIpv4(broadcast));
  }
  return targets.map(InternetAddress.new).toList(growable: false);
}

int? _parseIpv4(String value) {
  final parts = value.split('.');
  if (parts.length != 4) return null;
  var result = 0;
  for (final part in parts) {
    final byte = int.tryParse(part);
    if (byte == null || byte < 0 || byte > 255) return null;
    result = (result << 8) | byte;
  }
  return result;
}

String _formatIpv4(int value) => [
  (value >> 24) & 0xFF,
  (value >> 16) & 0xFF,
  (value >> 8) & 0xFF,
  value & 0xFF,
].join('.');

bool _isLoopback(int address) => (address & 0xFF000000) == 0x7F000000;

bool _isLinkLocal(int address) => (address & 0xFFFF0000) == 0xA9FE0000;

bool _isZeroMask(int netmask) => netmask == 0;

String _defaultNetmask(String address) {
  final parsed = _parseIpv4(address);
  if (parsed == null) return '0.0.0.0';
  // 当前 App 用于普通局域网设备发现，Windows/Dart 不直接暴露 IPv4 掩码；
  // 使用 /24 可以覆盖手机热点、家用路由器和当前现场的两个网段。
  return '255.255.255.0';
}
