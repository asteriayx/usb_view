import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/ports/usb_protocol_badge.dart';
import 'package:vl822_usb_monitor/features/usb_topology/usb_connection.dart';

void main() {
  testWidgets('shows actual protocol, negotiated rate and device identity', (
    tester,
  ) async {
    const port = UsbPortConnection(
      hubId: 'vl822',
      hubPortNumber: 1,
      speed: UsbLinkSpeed.high,
      connected: true,
      deviceName: 'USB Storage',
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: UsbProtocolBadge(port: port)),
      ),
    );
    expect(find.text('USB 2.0'), findsOneWidget);
    expect(find.textContaining('480 Mb/s'), findsOneWidget);
    expect(find.textContaining('USB Storage'), findsOneWidget);
  });

  testWidgets('shows a disconnected physical USB port truthfully', (
    tester,
  ) async {
    const port = UsbPortConnection(
      hubId: 'vl822',
      hubPortNumber: 2,
      speed: UsbLinkSpeed.disconnected,
      connected: false,
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: UsbProtocolBadge(port: port)),
      ),
    );
    expect(find.text('未连接'), findsOneWidget);
  });
}
