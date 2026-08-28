import 'dart:math' as math;

import 'trend_buffer.dart';

enum TrendMetric {
  voltage('V', '电压'),
  current('A', '电流'),
  power('W', '功率');

  const TrendMetric(this.unit, this.label);

  final String unit;
  final String label;

  double valueOf(TrendSample sample) => switch (this) {
    TrendMetric.voltage => sample.voltageV,
    TrendMetric.current => sample.currentA,
    TrendMetric.power => sample.powerW,
  };
}

final class TrendStats {
  const TrendStats({
    required this.current,
    required this.minimum,
    required this.maximum,
  });

  factory TrendStats.from(List<TrendSample> samples, TrendMetric metric) {
    if (samples.isEmpty) {
      return const TrendStats(current: 0, minimum: 0, maximum: 0);
    }
    final values = samples.map(metric.valueOf);
    return TrendStats(
      current: metric.valueOf(samples.last),
      minimum: values.reduce(math.min),
      maximum: values.reduce(math.max),
    );
  }

  final double current;
  final double minimum;
  final double maximum;
}
