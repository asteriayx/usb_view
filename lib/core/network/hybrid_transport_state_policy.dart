enum FallbackTransport { wifi, ble, none }

FallbackTransport selectFallbackTransport({
  required bool wifiAvailable,
  required bool bleAvailable,
  required bool allowWifi,
  required bool allowBle,
}) {
  if (allowBle && bleAvailable) return FallbackTransport.ble;
  if (allowWifi && wifiAvailable) return FallbackTransport.wifi;
  return FallbackTransport.none;
}
