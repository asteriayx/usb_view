import 'dart:typed_data';

final class PortSnapshot {
  const PortSnapshot({
    required this.enabled,
    required this.loaded,
    required this.sensorOnline,
    required this.protection,
    required this.fault,
    required this.voltage,
    required this.current,
    required this.power,
  });
  final bool enabled, loaded, sensorOnline;
  final int protection, fault;
  final double voltage, current, power;
  bool get isOverCurrent => fault == 1;
}

final class DeviceSnapshot {
  const DeviceSnapshot(
    this.uptimeSeconds,
    this.ports, {
    this.wifiConnected = false,
    this.rssiDbm = -127,
    this.sensorOnlineMask = 0,
  });
  final int uptimeSeconds;
  final List<PortSnapshot> ports;
  final bool wifiConnected;
  final int rssiDbm;
  final int sensorOnlineMask;
  int get uptimeMilliseconds => uptimeSeconds;
}

final class PayloadCodec {
  static DeviceSnapshot decodeSnapshot(List<int> payload) {
    if (payload.length < 68) {
      throw const FormatException('Snapshot payload must contain 68 bytes');
    }
    final data = ByteData.sublistView(Uint8List.fromList(payload));
    final ports = List.generate(4, (index) {
      final o = 4 + index * 16, flags = data.getUint8(o);
      return PortSnapshot(
        enabled: flags & 1 != 0,
        loaded: flags & 2 != 0,
        sensorOnline: flags & 4 != 0,
        protection: data.getUint8(o + 1),
        fault: data.getUint8(o + 2),
        voltage: data.getInt32(o + 4, Endian.little) / 100,
        current: data.getInt32(o + 8, Endian.little) / 100,
        power: data.getInt32(o + 12, Endian.little) / 100,
      );
    });
    return DeviceSnapshot(data.getUint32(0, Endian.little), ports);
  }

  static DeviceSnapshot decodeTelemetry(List<int> payload) {
    if (payload.length != 72) {
      throw const FormatException('Telemetry payload must contain 72 bytes');
    }
    final data = ByteData.sublistView(Uint8List.fromList(payload));
    final ports = List.generate(4, (index) {
      final o = 8 + index * 16;
      final flags = data.getUint8(o);
      return PortSnapshot(
        enabled: flags & 1 != 0,
        loaded: flags & 2 != 0,
        sensorOnline: flags & 4 != 0,
        protection: data.getUint8(o + 1),
        fault: data.getUint8(o + 2),
        voltage: data.getInt32(o + 4, Endian.little) / 100,
        current: data.getInt32(o + 8, Endian.little) / 100,
        power: data.getInt32(o + 12, Endian.little) / 100,
      );
    });
    return DeviceSnapshot(
      data.getUint32(0, Endian.little),
      ports,
      wifiConnected: data.getUint8(4) != 0,
      rssiDbm: data.getInt8(5),
      sensorOnlineMask: data.getUint8(6),
    );
  }
}
