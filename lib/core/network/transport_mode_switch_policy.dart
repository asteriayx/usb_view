import 'hybrid_device_link.dart';

enum TransportModeSwitchAction {
  activateBle,
  activateWifi,
  reconnectWifi,
  disconnectWifiAndWaitForBle,
}

final class TransportModeSwitchPlan {
  const TransportModeSwitchPlan({
    required this.action,
    required this.allowWifiRecovery,
  });

  final TransportModeSwitchAction action;
  final bool allowWifiRecovery;
}

TransportModeSwitchPlan transportModeSwitchPlan({
  required TransportPreference preference,
  required bool bleReady,
  required bool wifiConnected,
}) => switch (preference) {
  TransportPreference.bleOnly => TransportModeSwitchPlan(
    action: bleReady
        ? TransportModeSwitchAction.activateBle
        : TransportModeSwitchAction.disconnectWifiAndWaitForBle,
    allowWifiRecovery: false,
  ),
  TransportPreference.blePreferred => TransportModeSwitchPlan(
    action: bleReady
        ? TransportModeSwitchAction.activateBle
        : wifiConnected
        ? TransportModeSwitchAction.activateWifi
        : TransportModeSwitchAction.reconnectWifi,
    allowWifiRecovery: true,
  ),
  TransportPreference.wifiOnly ||
  TransportPreference.wifiPreferred => TransportModeSwitchPlan(
    action: wifiConnected
        ? TransportModeSwitchAction.activateWifi
        : TransportModeSwitchAction.reconnectWifi,
    allowWifiRecovery: true,
  ),
};
