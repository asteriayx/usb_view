import '../../core/network/hybrid_device_link.dart';

final class TransportBootstrapPlan {
  const TransportBootstrapPlan({
    required this.tryBle,
    required this.tryWifiAfterBleFailure,
  });

  final bool tryBle;
  final bool tryWifiAfterBleFailure;
}

TransportBootstrapPlan transportBootstrapPlan(TransportPreference preference) =>
    switch (preference) {
      TransportPreference.bleOnly => const TransportBootstrapPlan(
        tryBle: true,
        tryWifiAfterBleFailure: false,
      ),
      TransportPreference.blePreferred => const TransportBootstrapPlan(
        tryBle: true,
        tryWifiAfterBleFailure: true,
      ),
      TransportPreference.wifiOnly || TransportPreference.wifiPreferred =>
        const TransportBootstrapPlan(
          tryBle: false,
          tryWifiAfterBleFailure: true,
        ),
    };

const transportPreferenceStorageKey = 'transport_preference';
const lastBleDeviceStorageKey = 'last_ble_remote_id';
