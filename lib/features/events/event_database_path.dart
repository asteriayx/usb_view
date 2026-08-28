import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

String resolveEventDatabasePath({
  required TargetPlatform platform,
  required String mobileDatabasesPath,
  required String applicationSupportPath,
}) {
  final directory =
      platform == TargetPlatform.windows || platform == TargetPlatform.linux
      ? applicationSupportPath
      : mobileDatabasesPath;
  return platform == TargetPlatform.windows
      ? p.windows.join(directory, 'usb_monitor_events.db')
      : p.posix.join(directory, 'usb_monitor_events.db');
}
