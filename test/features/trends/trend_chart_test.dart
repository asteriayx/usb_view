import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/trends/trend_buffer.dart';
import 'package:vl822_usb_monitor/features/trends/trend_chart.dart';
import 'package:vl822_usb_monitor/features/trends/trend_metric.dart';

Widget host(Widget child) => MaterialApp(
  theme: ThemeData.dark(useMaterial3: true),
  home: Scaffold(body: SizedBox(width: 360, height: 320, child: child)),
);

void main() {
  testWidgets('shows voltage unit and waiting state without samples', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(const TrendChart(samples: [], metric: TrendMetric.voltage)),
    );
    expect(find.text('V'), findsOneWidget);
    expect(find.text('等待实时数据'), findsOneWidget);
  });

  testWidgets('renders realtime chart when at least two samples exist', (
    tester,
  ) async {
    final samples = [
      TrendSample(
        timestamp: DateTime(2026, 1, 1),
        voltageV: 5.01,
        currentA: .1,
        powerW: .5,
      ),
      TrendSample(
        timestamp: DateTime(2026, 1, 1, 0, 0, 1),
        voltageV: 4.98,
        currentA: .2,
        powerW: 1,
      ),
    ];
    await tester.pumpWidget(
      host(TrendChart(samples: samples, metric: TrendMetric.voltage)),
    );
    expect(find.text('等待实时数据'), findsNothing);
    expect(find.byType(CustomPaint), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
