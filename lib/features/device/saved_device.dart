import 'dart:convert';

final class SavedDevice {
  SavedDevice({String? mac, required this.host, required this.port})
    : mac = normalizeMac(mac);

  final String? mac;
  final String host;
  final int port;

  static String? normalizeMac(String? value) {
    final normalized = value?.trim().toUpperCase();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }

  String toJson() => jsonEncode({'mac': mac, 'host': host, 'port': port});

  static SavedDevice? fromJson(String source) {
    try {
      final value = jsonDecode(source);
      if (value is! Map<String, dynamic>) return null;
      final host = value['host'];
      final port = value['port'];
      if (host is! String || host.trim().isEmpty || port is! int) return null;
      if (port < 1 || port > 65535) return null;
      final mac = value['mac'];
      if (mac != null && mac is! String) return null;
      return SavedDevice(mac: mac as String?, host: host.trim(), port: port);
    } catch (_) {
      return null;
    }
  }

  SavedDevice copyWith({String? mac, String? host, int? port}) => SavedDevice(
    mac: mac ?? this.mac,
    host: host ?? this.host,
    port: port ?? this.port,
  );
}
