import '../../core/network/hybrid_device_link.dart';

bool hasUsableBleTransport({
  required ActiveTransport? activeTransport,
  required bool linkConnected,
}) =>
    activeTransport == ActiveTransport.ble && linkConnected;
