import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/core/network/hybrid_device_link.dart';
import 'package:vl822_usb_monitor/core/network/transport_mode_switch_policy.dart';
import 'package:vl822_usb_monitor/features/provisioning/transport_bootstrap_policy.dart';

void main() {
  test('BLE only never starts Wi-Fi recovery', () {
    final plan = transportBootstrapPlan(TransportPreference.bleOnly);
    expect(plan.tryBle, isTrue);
    expect(plan.tryWifiAfterBleFailure, isFalse);
  });

  test('BLE preferred tries saved BLE before Wi-Fi fallback', () {
    final plan = transportBootstrapPlan(TransportPreference.blePreferred);
    expect(plan.tryBle, isTrue);
    expect(plan.tryWifiAfterBleFailure, isTrue);
  });

  test('Wi-Fi only never attempts BLE', () {
    final plan = transportBootstrapPlan(TransportPreference.wifiOnly);
    expect(plan.tryBle, isFalse);
    expect(plan.tryWifiAfterBleFailure, isTrue);
  });

  test('BLE only disconnects Wi-Fi until BLE is ready', () {
    final plan = transportModeSwitchPlan(
      preference: TransportPreference.bleOnly,
      bleReady: false,
      wifiConnected: true,
    );
    expect(plan.action, TransportModeSwitchAction.disconnectWifiAndWaitForBle);
    expect(plan.allowWifiRecovery, isFalse);
  });

  test('BLE preferred switches to BLE immediately when ready', () {
    final plan = transportModeSwitchPlan(
      preference: TransportPreference.blePreferred,
      bleReady: true,
      wifiConnected: true,
    );
    expect(plan.action, TransportModeSwitchAction.activateBle);
    expect(plan.allowWifiRecovery, isTrue);
  });

  test('Wi-Fi modes keep Wi-Fi active when already connected', () {
    final preferred = transportModeSwitchPlan(
      preference: TransportPreference.wifiPreferred,
      bleReady: true,
      wifiConnected: true,
    );
    final only = transportModeSwitchPlan(
      preference: TransportPreference.wifiOnly,
      bleReady: true,
      wifiConnected: true,
    );
    expect(preferred.action, TransportModeSwitchAction.activateWifi);
    expect(only.action, TransportModeSwitchAction.activateWifi);
  });
}
