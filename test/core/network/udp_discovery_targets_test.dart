import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/core/network/udp_discovery_targets.dart';

void main() {
  test('includes global and per-interface directed broadcasts', () {
    final targets = udpDiscoveryTargets([
      const Ipv4InterfaceAddress(
        address: '10.199.255.53',
        netmask: '255.255.255.0',
      ),
      const Ipv4InterfaceAddress(
        address: '192.168.88.28',
        netmask: '255.255.255.0',
      ),
    ]).map((target) => target.address).toList();

    expect(targets, contains('255.255.255.255'));
    expect(targets, contains('10.199.255.255'));
    expect(targets, contains('192.168.88.255'));
  });

  test('ignores loopback and link-local interfaces', () {
    final targets = udpDiscoveryTargets([
      const Ipv4InterfaceAddress(address: '127.0.0.1', netmask: '255.0.0.0'),
      const Ipv4InterfaceAddress(
        address: '169.254.1.20',
        netmask: '255.255.0.0',
      ),
    ]).map((target) => target.address);

    expect(targets, ['255.255.255.255']);
  });
}
