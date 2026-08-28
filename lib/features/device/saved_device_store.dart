import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'saved_device.dart';

abstract interface class SavedDeviceStore {
  Future<SavedDevice?> load();
  Future<void> save(SavedDevice device);
  Future<void> clear();
}

final class SecureSavedDeviceStore implements SavedDeviceStore {
  const SecureSavedDeviceStore(this.storage);

  static const _key = 'last_esp32_device';
  final FlutterSecureStorage storage;

  @override
  Future<SavedDevice?> load() async {
    final value = await storage.read(key: _key);
    return value == null ? null : SavedDevice.fromJson(value);
  }

  @override
  Future<void> save(SavedDevice device) =>
      storage.write(key: _key, value: device.toJson());

  @override
  Future<void> clear() => storage.delete(key: _key);
}

final class MemorySavedDeviceStore implements SavedDeviceStore {
  SavedDevice? _device;

  @override
  Future<SavedDevice?> load() async => _device;

  @override
  Future<void> save(SavedDevice device) async => _device = device;

  @override
  Future<void> clear() async => _device = null;
}
