import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/events/event_database_path.dart';

void main() {
  test('Windows stores the event database in per-user application support', () {
    expect(
      resolveEventDatabasePath(
        platform: TargetPlatform.windows,
        mobileDatabasesPath: r'C:\program\.dart_tool\databases',
        applicationSupportPath: r'C:\Users\tester\AppData\Roaming\USBMonitor',
      ),
      r'C:\Users\tester\AppData\Roaming\USBMonitor\usb_monitor_events.db',
    );
  });

  test('Android retains the platform database directory', () {
    expect(
      resolveEventDatabasePath(
        platform: TargetPlatform.android,
        mobileDatabasesPath: '/data/user/0/app/databases',
        applicationSupportPath: '/unused',
      ),
      '/data/user/0/app/databases/usb_monitor_events.db',
    );
  });
}
