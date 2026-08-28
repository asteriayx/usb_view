import 'event_record.dart';

abstract interface class EventRepository {
  Future<void> insert(DeviceEventRecord event);
  Future<List<DeviceEventRecord>> list(
    String deviceId, {
    DeviceEventType? type,
  });
  Future<void> clear(String deviceId);
  Future<void> clearAll();
}

final class MemoryEventRepository implements EventRepository {
  MemoryEventRepository({this.maxPerDevice = 1000});
  final int maxPerDevice;
  final Map<String, List<DeviceEventRecord>> _events = {};

  @override
  Future<void> insert(DeviceEventRecord event) async {
    final list = _events.putIfAbsent(event.deviceId, () => []);
    list.add(event);
    list.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    if (list.length > maxPerDevice) list.removeRange(maxPerDevice, list.length);
  }

  @override
  Future<List<DeviceEventRecord>> list(
    String deviceId, {
    DeviceEventType? type,
  }) async {
    final values = _events[deviceId] ?? const <DeviceEventRecord>[];
    return List.unmodifiable(
      type == null ? values : values.where((e) => e.type == type),
    );
  }

  @override
  Future<void> clear(String deviceId) async => _events.remove(deviceId);

  @override
  Future<void> clearAll() async => _events.clear();
}
