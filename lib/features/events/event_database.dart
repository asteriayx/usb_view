import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'event_record.dart';
import 'event_repository.dart';
import 'event_database_path.dart';

final class SqliteEventRepository implements EventRepository {
  SqliteEventRepository._(this._database, {this.maxPerDevice = 1000});
  final Database _database;
  final int maxPerDevice;

  static Future<SqliteEventRepository> open({
    String? path,
    int maxPerDevice = 1000,
  }) async {
    final support =
        defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux
        ? (await getApplicationSupportDirectory()).path
        : '';
    final dbPath =
        path ??
        resolveEventDatabasePath(
          platform: defaultTargetPlatform,
          mobileDatabasesPath: await getDatabasesPath(),
          applicationSupportPath: support,
        );
    await Directory(p.dirname(dbPath)).create(recursive: true);
    final database = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''CREATE TABLE events(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        device_id TEXT NOT NULL,
        port INTEGER,
        type TEXT NOT NULL,
        severity TEXT NOT NULL,
        title TEXT NOT NULL,
        detail TEXT,
        created_at INTEGER NOT NULL
      )''');
        await db.execute(
          'CREATE INDEX events_device_time ON events(device_id, created_at DESC)',
        );
      },
    );
    return SqliteEventRepository._(database, maxPerDevice: maxPerDevice);
  }

  @override
  Future<void> insert(DeviceEventRecord event) async {
    await _database.transaction((txn) async {
      await txn.insert(
        'events',
        event.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.rawDelete(
        '''DELETE FROM events WHERE device_id = ? AND id NOT IN (
        SELECT id FROM events WHERE device_id = ? ORDER BY created_at DESC, id DESC LIMIT ?
      )''',
        [event.deviceId, event.deviceId, maxPerDevice],
      );
    });
  }

  @override
  Future<List<DeviceEventRecord>> list(
    String deviceId, {
    DeviceEventType? type,
  }) async {
    final rows = await _database.query(
      'events',
      where: type == null ? 'device_id = ?' : 'device_id = ? AND type = ?',
      whereArgs: type == null ? [deviceId] : [deviceId, type.name],
      orderBy: 'created_at DESC, id DESC',
    );
    return rows.map(DeviceEventRecord.fromMap).toList(growable: false);
  }

  @override
  Future<void> clear(String deviceId) =>
      _database.delete('events', where: 'device_id = ?', whereArgs: [deviceId]);

  @override
  Future<void> clearAll() => _database.delete('events');

  Future<void> close() => _database.close();
}
