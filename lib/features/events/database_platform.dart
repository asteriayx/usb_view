import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void initializeDatabaseForPlatform(TargetPlatform platform) {
  if (platform != TargetPlatform.windows && platform != TargetPlatform.linux) {
    return;
  }
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
}
