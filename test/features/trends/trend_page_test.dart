import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/core/network/device_link.dart';
import 'package:vl822_usb_monitor/features/device/device_controller.dart';
import 'package:vl822_usb_monitor/features/device/saved_device_store.dart';
import 'package:vl822_usb_monitor/features/events/event_repository.dart';
import 'package:vl822_usb_monitor/features/trends/trend_page.dart';

void main() {
  testWidgets('uses concise curve copy and exposes V A W switching', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = DeviceController(
      DeviceLink(),
      MemoryEventRepository(),
      MemorySavedDeviceStore(),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: Scaffold(body: TrendPage(controller: controller)),
      ),
    );

    expect(find.text('实时曲线'), findsOneWidget);
    expect(find.text('实时趋势'), findsNothing);
    expect(find.textContaining('保存在本次 App 会话中'), findsNothing);
    expect(find.text('V'), findsWidgets);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('W'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
