import '../../core/network/device_link.dart';
import 'saved_device.dart';

final class ReconnectPolicy {
  const ReconnectPolicy();

  static const _delays = [2, 5, 10, 30];

  Duration retryDelay(int attempt) =>
      Duration(seconds: _delays[attempt.clamp(0, _delays.length - 1)]);

  DiscoveredDevice? selectDiscovered(
    SavedDevice? saved,
    List<DiscoveredDevice> devices,
  ) {
    final mac = saved?.mac;
    if (mac != null) {
      for (final device in devices) {
        if (SavedDevice.normalizeMac(device.mac) == mac) return device;
      }
      return null;
    }
    return saved == null && devices.length == 1 ? devices.single : null;
  }

  (String, int)? fallbackEndpoint(SavedDevice? saved) =>
      saved == null ? null : (saved.host, saved.port);
}
