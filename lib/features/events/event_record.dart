enum DeviceEventType { alert, control, connection, sensor, protection }

enum EventSeverity { info, warning, critical }

final class DeviceEventRecord {
  const DeviceEventRecord({
    this.id,
    required this.deviceId,
    this.port,
    required this.type,
    required this.severity,
    required this.title,
    this.detail,
    required this.occurredAt,
  });

  final int? id;
  final String deviceId;
  final int? port;
  final DeviceEventType type;
  final EventSeverity severity;
  final String title;
  final String? detail;
  final DateTime occurredAt;

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'device_id': deviceId,
    'port': port,
    'type': type.name,
    'severity': severity.name,
    'title': title,
    'detail': detail,
    'created_at': occurredAt.millisecondsSinceEpoch,
  };

  factory DeviceEventRecord.fromMap(Map<String, Object?> map) =>
      DeviceEventRecord(
        id: map['id'] as int?,
        deviceId: map['device_id'] as String,
        port: map['port'] as int?,
        type: DeviceEventType.values.byName(map['type'] as String),
        severity: EventSeverity.values.byName(map['severity'] as String),
        title: map['title'] as String,
        detail: map['detail'] as String?,
        occurredAt: DateTime.fromMillisecondsSinceEpoch(
          map['created_at'] as int,
        ),
      );
}
