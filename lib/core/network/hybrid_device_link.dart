import 'dart:async';
import '../protocol/protocol_frame.dart';
import '../../features/provisioning/ble_provisioner.dart';
import 'device_link.dart';
import 'hybrid_transport_state_policy.dart';

enum TransportPreference { wifiPreferred, blePreferred, wifiOnly, bleOnly }

enum ActiveTransport { wifi, ble }

final class HybridDeviceLink extends DeviceLink {
  HybridDeviceLink(this.ble) {
    _wifiEventSub = _wifi.events.listen((frame) {
      if (_active == ActiveTransport.wifi) _events.add(frame);
    });
    _bleEventSub = ble.dataEvents.listen((frame) {
      if (_active == ActiveTransport.ble) _events.add(frame);
    });
    _wifiStateSub = _wifi.connectionStates.listen((state) {
      if (state == DeviceLinkState.disconnected &&
          _active == ActiveTransport.wifi) {
        final fallback = selectFallbackTransport(
          wifiAvailable: false,
          bleAvailable: ble.dataReady,
          allowWifi: preference != TransportPreference.bleOnly,
          allowBle: preference != TransportPreference.wifiOnly,
        );
        switch (fallback) {
          case FallbackTransport.ble:
            _activate(ActiveTransport.ble);
          case FallbackTransport.wifi:
            _activate(ActiveTransport.wifi);
          case FallbackTransport.none:
            _states.add(DeviceLinkState.disconnected);
        }
      }
    });
    _bleStateSub = ble.dataConnectionStates.listen((isConnected) {
      if (!isConnected && _active == ActiveTransport.ble) {
        final fallback = selectFallbackTransport(
          wifiAvailable: _wifi.connected,
          bleAvailable: false,
          allowWifi: preference != TransportPreference.bleOnly,
          allowBle: preference != TransportPreference.wifiOnly,
        );
        switch (fallback) {
          case FallbackTransport.ble:
            _activate(ActiveTransport.ble);
          case FallbackTransport.wifi:
            _activate(ActiveTransport.wifi);
          case FallbackTransport.none:
            _states.add(DeviceLinkState.disconnected);
        }
      }
    });
  }

  final BleProvisioner ble;
  final DeviceLink _wifi = DeviceLink();
  final _events = StreamController<ProtocolFrame>.broadcast();
  final _states = StreamController<DeviceLinkState>.broadcast();
  final _activeChanges = StreamController<ActiveTransport>.broadcast();
  StreamSubscription? _wifiEventSub, _bleEventSub, _wifiStateSub, _bleStateSub;
  ActiveTransport? _active;
  TransportPreference preference = TransportPreference.wifiPreferred;

  ActiveTransport? get activeTransport => _active;
  Stream<ActiveTransport> get activeTransportChanges => _activeChanges.stream;
  bool get wifiConnected => _wifi.connected;
  bool get bleReady => ble.dataReady;
  bool get allowsWifiRecovery => preference != TransportPreference.bleOnly;
  @override
  Stream<ProtocolFrame> get events => _events.stream;
  @override
  Stream<DeviceLinkState> get connectionStates => _states.stream;
  @override
  bool get connected => switch (_active) {
    ActiveTransport.wifi => _wifi.connected,
    ActiveTransport.ble => ble.dataReady,
    null => false,
  };

  void setPreference(TransportPreference value) {
    preference = value;
    if (value == TransportPreference.bleOnly) {
      if (ble.dataReady) {
        _activate(ActiveTransport.ble);
      } else if (_active == ActiveTransport.wifi) {
        _active = null;
        _states.add(DeviceLinkState.disconnected);
      }
      unawaited(_wifi.disconnect());
      return;
    }
    if (value == TransportPreference.blePreferred && ble.dataReady) {
      _activate(ActiveTransport.ble);
      return;
    }
    if (value == TransportPreference.wifiOnly &&
        _active == ActiveTransport.ble) {
      if (_wifi.connected) {
        _activate(ActiveTransport.wifi);
      } else {
        _active = null;
        _states.add(DeviceLinkState.disconnected);
      }
    }
  }

  void _activate(ActiveTransport transport) {
    _active = transport;
    _activeChanges.add(transport);
    _states.add(DeviceLinkState.connected);
  }

  Future<void> activateBle() async {
    if (!ble.dataReady) throw StateError('请先连接 ESP32 蓝牙');
    _activate(ActiveTransport.ble);
  }

  bool restoreWifiIfConnected() {
    if (!_wifi.connected) return false;
    _activate(ActiveTransport.wifi);
    return true;
  }

  Future<void> disconnectWifi() => _wifi.disconnect();

  @override
  Future<void> connect(String host, {int port = 8015}) async {
    await _wifi.connect(host, port: port);
    _activate(ActiveTransport.wifi);
  }

  @override
  Future<List<DiscoveredDevice>> discover({
    Duration timeout = const Duration(seconds: 3),
  }) => _wifi.discover(timeout: timeout);

  @override
  Future<ProtocolFrame> request(int messageId, List<int> payload) =>
      _active == ActiveTransport.ble
      ? ble.requestData(messageId, payload)
      : _wifi.request(messageId, payload);

  @override
  Future<void> disconnect() async {
    await _wifi.disconnect();
    _active = null;
    _states.add(DeviceLinkState.disconnected);
  }

  @override
  Future<void> dispose() async {
    await _wifiEventSub?.cancel();
    await _bleEventSub?.cancel();
    await _wifiStateSub?.cancel();
    await _bleStateSub?.cancel();
    await _wifi.dispose();
    await _events.close();
    await _states.close();
    await _activeChanges.close();
    await super.dispose();
  }
}
