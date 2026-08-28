import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/trends/trend_buffer.dart';
import 'package:vl822_usb_monitor/features/trends/trend_metric.dart';

void main() {
  final first = TrendSample(
    timestamp: DateTime(2026, 1, 1),
    voltageV: 5.12,
    currentA: 0.42,
    powerW: 2.15,
  );
  final second = TrendSample(
    timestamp: DateTime(2026, 1, 1, 0, 0, 1),
    voltageV: 4.96,
    currentA: 0.18,
    powerW: 0.89,
  );

  test('maps V A W metrics to telemetry values and units', () {
    expect(TrendMetric.voltage.unit, 'V');
    expect(TrendMetric.voltage.valueOf(first), 5.12);
    expect(TrendMetric.current.unit, 'A');
    expect(TrendMetric.current.valueOf(first), 0.42);
    expect(TrendMetric.power.unit, 'W');
    expect(TrendMetric.power.valueOf(first), 2.15);
  });

  test('computes current minimum and maximum for selected metric', () {
    final stats = TrendStats.from([first, second], TrendMetric.voltage);
    expect(stats.current, 4.96);
    expect(stats.minimum, 4.96);
    expect(stats.maximum, 5.12);
  });

  test('returns zero statistics when no samples are available', () {
    final stats = TrendStats.from(const [], TrendMetric.power);
    expect(stats.current, 0);
    expect(stats.minimum, 0);
    expect(stats.maximum, 0);
  });
}
