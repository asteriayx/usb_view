import 'dart:convert';

String? validateWifiCredentials(String ssid, String password) {
  final ssidBytes = utf8.encode(ssid.trim());
  final passwordBytes = utf8.encode(password);
  if (ssidBytes.isEmpty) return '请输入 Wi-Fi 名称（SSID）';
  if (ssidBytes.length > 32) return 'Wi-Fi 名称不能超过 32 个字节';
  if (passwordBytes.length > 63) return 'Wi-Fi 密码不能超过 63 个字节';
  return null;
}
