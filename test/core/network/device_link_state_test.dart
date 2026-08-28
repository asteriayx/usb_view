import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/core/network/device_link.dart';

void main() {
  test('publishes connected then disconnected when peer closes', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final link = DeviceLink();
    final states = <DeviceLinkState>[];
    final subscription = link.connectionStates.listen(states.add);
    server.listen((client) => client.close());

    await link.connect('127.0.0.1', port: server.port);
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(
      states,
      containsAllInOrder([
        DeviceLinkState.connected,
        DeviceLinkState.disconnected,
      ]),
    );
    await subscription.cancel();
    await link.dispose();
    await server.close();
  });
}
