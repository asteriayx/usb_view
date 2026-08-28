import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/events/database_platform.dart';

void main() {
  test('Windows initializes a desktop SQLite database factory', () {
    expect(
      () => initializeDatabaseForPlatform(TargetPlatform.windows),
      returnsNormally,
    );
  });

  test('Android keeps the mobile SQLite database factory untouched', () {
    expect(
      () => initializeDatabaseForPlatform(TargetPlatform.android),
      returnsNormally,
    );
  });
}
