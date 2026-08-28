import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'app/app.dart';
import 'features/events/event_database.dart';
import 'features/events/event_repository.dart';
import 'features/events/database_platform.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  initializeDatabaseForPlatform(defaultTargetPlatform);
  late final EventRepository events;
  try {
    events = await SqliteEventRepository.open();
  } catch (_) {
    events = MemoryEventRepository(maxPerDevice: 1000);
  }
  runApp(UsbEnergyApp(eventRepository: events));
}
