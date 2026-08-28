import 'dart:collection';

final class TrendSample {
  const TrendSample({
    required this.timestamp,
    required this.voltageV,
    required this.currentA,
    required this.powerW,
  });
  final DateTime timestamp;
  final double voltageV;
  final double currentA;
  final double powerW;
}

final class TrendBuffer {
  TrendBuffer({this.capacity = 120}) : assert(capacity > 0);
  final int capacity;
  final ListQueue<TrendSample> _samples = ListQueue<TrendSample>();
  List<TrendSample> get samples => List.unmodifiable(_samples);

  void add(TrendSample sample) {
    _samples.addLast(sample);
    while (_samples.length > capacity) {
      _samples.removeFirst();
    }
  }

  void clear() => _samples.clear();
}
