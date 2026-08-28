import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/events/event_record.dart';
import 'package:vl822_usb_monitor/features/events/event_repository.dart';

void main() {
  test('clearAll removes events belonging to every device', () async {
    final repository = MemoryEventRepository();
    for (final deviceId in ['A', 'B']) {
      await repository.insert(
        DeviceEventRecord(
          deviceId: deviceId,
          type: DeviceEventType.connection,
          severity: EventSeverity.info,
          title: 'online',
          occurredAt: DateTime(2026),
        ),
      );
    }

    await repository.clearAll();

    expect(await repository.list('A'), isEmpty);
    expect(await repository.list('B'), isEmpty);
  });

  test('keeps newest 1000 events independently for each device', () async {
    final repository = MemoryEventRepository(maxPerDevice: 1000);
    for (var i = 0; i < 1005; i++) {
      await repository.insert(
        DeviceEventRecord(
          deviceId: 'A',
          port: i % 4,
          type: DeviceEventType.control,
          severity: EventSeverity.info,
          title: 'event $i',
          occurredAt: DateTime.fromMillisecondsSinceEpoch(i),
        ),
      );
    }
    await repository.insert(
      DeviceEventRecord(
        deviceId: 'B',
        type: DeviceEventType.connection,
        severity: EventSeverity.info,
        title: 'online',
        occurredAt: DateTime(2026),
      ),
    );
    final a = await repository.list('A');
    expect(a, hasLength(1000));
    expect(a.first.title, 'event 1004');
    expect(a.last.title, 'event 5');
    expect(await repository.list('B'), hasLength(1));
  });
}
