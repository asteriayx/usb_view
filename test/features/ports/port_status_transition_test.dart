import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/ports/ports_page.dart';

void main() {
  testWidgets('shows only settled status while an operation is pending', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PortStatusTransition(settledStatus: '负载运行中', color: Colors.green),
      ),
    );

    expect(find.text('正在开启'), findsNothing);
    expect(find.text('负载运行中'), findsOneWidget);
    expect(find.text('负载运行中'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('does not show recovery-specific operation copy', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PortStatusTransition(settledStatus: '过流断电', color: Colors.red),
      ),
    );
    expect(find.text('正在检查并恢复'), findsNothing);
    expect(find.text('过流断电'), findsOneWidget);
  });
}
