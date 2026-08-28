import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/trends/trend_buffer.dart';

void main() {
  test('keeps only newest samples at configured capacity', () {
    final buffer = TrendBuffer(capacity: 3);
    for (var i = 0; i < 5; i++) {
      buffer.add(
        TrendSample(
          timestamp: DateTime(2026, 1, 1, 0, 0, i),
          voltageV: 5 + i / 100,
          currentA: i / 10,
          powerW: i / 2,
        ),
      );
    }
    expect(buffer.samples.map((e) => e.voltageV), [5.02, 5.03, 5.04]);
    expect(buffer.samples.map((e) => e.currentA), [0.2, 0.3, 0.4]);
    expect(buffer.samples.last.powerW, 2.0);
  });
}
