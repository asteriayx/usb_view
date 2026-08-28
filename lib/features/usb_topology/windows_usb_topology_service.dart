import 'package:flutter/services.dart';
import 'usb_connection.dart';

final class WindowsUsbTopologyService {
  const WindowsUsbTopologyService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('usb_monitor/windows_usb');

  final MethodChannel _channel;

  Future<List<UsbHubSnapshot>> scan() async {
    final raw = await _channel.invokeListMethod<Object?>('scanUsbHubs');
    return decodeHubs(raw ?? const []);
  }

  Future<List<DiskIoSnapshot>> getDiskIo() async {
    final raw = await _channel.invokeListMethod<Object?>('getDiskIo');
    return decodeDiskIo(raw ?? const []);
  }

  static List<UsbHubSnapshot> decodeHubs(List<Object?> raw) => raw
      .whereType<Map<Object?, Object?>>()
      .map((entry) {
        final id = entry['id'] as String? ?? '';
        final ports = (entry['ports'] as List<Object?>? ?? const [])
            .whereType<Map<Object?, Object?>>()
            .map(
              (port) => UsbPortConnection(
                hubId: id,
                hubPortNumber: (port['port'] as num?)?.toInt() ?? 0,
                connected: port['connected'] as bool? ?? false,
                speed: _decodeSpeed(port['speed'] as String?),
                vendorId: (port['vendorId'] as num?)?.toInt() ?? 0,
                productId: (port['productId'] as num?)?.toInt() ?? 0,
                deviceName: port['deviceName'] as String? ?? '',
              ),
            )
            .toList(growable: false);
        return UsbHubSnapshot(
          id: id,
          name: entry['name'] as String? ?? 'USB Hub',
          vendorId: (entry['vendorId'] as num?)?.toInt() ?? 0,
          productId: (entry['productId'] as num?)?.toInt() ?? 0,
          ports: ports,
        );
      })
      .toList(growable: false);

  static List<DiskIoSnapshot> decodeDiskIo(List<Object?> raw) => raw
      .whereType<Map<Object?, Object?>>()
      .map((entry) => DiskIoSnapshot(
            diskNumber: (entry['disk'] as num?)?.toInt() ?? 0,
            readBytes: (entry['readBytes'] as num?)?.toInt() ?? 0,
            writeBytes: (entry['writeBytes'] as num?)?.toInt() ?? 0,
            instanceId: entry['instanceId'] as String? ?? '',
            vidPid: entry['vidPid'] as String? ?? '',
          ))
      .toList(growable: false);

  static UsbLinkSpeed _decodeSpeed(String? value) => switch (value) {
    'disconnected' => UsbLinkSpeed.disconnected,
    'low' => UsbLinkSpeed.low,
    'full' => UsbLinkSpeed.full,
    'high' => UsbLinkSpeed.high,
    'superSpeed' => UsbLinkSpeed.superSpeed,
    'superSpeedPlus' => UsbLinkSpeed.superSpeedPlus,
    _ => UsbLinkSpeed.unknown,
  };
}
