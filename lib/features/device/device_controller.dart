import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show ChangeNotifier;
import '../../core/network/device_link.dart';
import '../../core/network/hybrid_device_link.dart';
import '../../core/network/transport_mode_switch_policy.dart';
import '../../core/protocol/payload_codec.dart';
import '../../core/protocol/protocol_constants.dart';
import '../../core/protocol/protocol_frame.dart';
import '../events/event_record.dart';
import '../events/event_repository.dart';
import '../trends/trend_buffer.dart';
import 'led_config.dart';
import 'link_health.dart';
import 'port_control_overlay.dart';
import 'port_control_command.dart';
import 'reconnect_policy.dart';
import 'saved_device.dart';
import 'saved_device_store.dart';
import 'transport_online_policy.dart';
import 'operation_busy_state.dart';

enum DeviceConnectionPhase {
  idle,
  discovering,
  connecting,
  online,
  waitingRetry,
}

final class DeviceController extends ChangeNotifier {
  DeviceController(this.link, this.eventRepository, this.savedDeviceStore) {
    _sub = link.events.listen(_onFrame);
    _linkStateSub = link.connectionStates.listen(_onLinkState);
    if (link is HybridDeviceLink) {
      _transportSub = (link as HybridDeviceLink).activeTransportChanges.listen(
        (_) => _resyncAfterTransportChange(),
      );
    }
  }
  final DeviceLink link;
  final EventRepository eventRepository;
  final SavedDeviceStore savedDeviceStore;
  final ReconnectPolicy reconnectPolicy = const ReconnectPolicy();
  final trends = List.generate(4, (_) => TrendBuffer(capacity: 180));
  StreamSubscription<ProtocolFrame>? _sub;
  StreamSubscription<DeviceLinkState>? _linkStateSub;
  StreamSubscription<ActiveTransport>? _transportSub;
  Timer? _staleTimer, _heartbeatTimer, _retryTimer;
  int _retryAttempt = 0, _operationGeneration = 0;
  bool _autoBusy = false;
  DeviceSnapshot? snapshot;
  List<DeviceEventRecord> events = const [];
  String? host, error, firmwareVersion, ssid;
  String? _lastWifiHost;
  int? rssiDbm, latencyMs;
  bool busy = false, stale = true;
  bool controlInProgress = false;
  bool otaInProgress = false;
  final LinkHealth linkHealth = LinkHealth();
  final PortControlOverlay portControls = PortControlOverlay(portCount: 4);
  final OperationBusyState operations = OperationBusyState();
  bool ledDisplayEnabled = true, ledConfigLoaded = false;
  int protectionMode = 0;
  DeviceConnectionPhase connectionPhase = DeviceConnectionPhase.idle;
  List<int> _protectionPayload = const [];

  String get deviceId => host ?? 'unconnected';
  bool get isOnline =>
      link.connected && connectionPhase == DeviceConnectionPhase.online;
  bool get telemetryStale => linkHealth.telemetryStale;
  ActiveTransport? get activeTransport => link is HybridDeviceLink
      ? (link as HybridDeviceLink).activeTransport
      : null;
  String get activeTransportLabel => switch (activeTransport) {
    ActiveTransport.ble => 'BLE通信',
    ActiveTransport.wifi => 'Wi-Fi通信',
    null => '未连接',
  };
  Future<List<DiscoveredDevice>> discover() => link.discover();

  String get connectionStatus => switch (connectionPhase) {
    DeviceConnectionPhase.discovering => '正在自动发现设备',
    DeviceConnectionPhase.connecting => '正在连接 ESP32',
    DeviceConnectionPhase.online =>
      telemetryStale
          ? '$activeTransportLabel · 数据延迟'
          : '设备在线 · $activeTransportLabel',
    DeviceConnectionPhase.waitingRetry => '连接中断，等待重试',
    DeviceConnectionPhase.idle => '尚未配置设备',
  };

  Future<void> connect(String address) => connectManually(address);

  void setTransportPreference(TransportPreference preference) {
    final hybrid = link;
    if (hybrid is HybridDeviceLink) {
      hybrid.setPreference(preference);
      notifyListeners();
    }
  }

  Future<void> applyTransportPreference(
    TransportPreference preference, {
    bool reconnectWifiIfNeeded = false,
  }) async {
    final hybrid = link;
    if (hybrid is! HybridDeviceLink) return;
    hybrid.setPreference(preference);
    final plan = transportModeSwitchPlan(
      preference: preference,
      bleReady: hybrid.bleReady,
      wifiConnected: hybrid.wifiConnected,
    );
    switch (plan.action) {
      case TransportModeSwitchAction.activateBle:
        if (activeTransport != ActiveTransport.ble || !isOnline) {
          await activateBleTransport();
        }
      case TransportModeSwitchAction.activateWifi:
        if (hybrid.restoreWifiIfConnected()) _restoreOnlineFromWifi();
      case TransportModeSwitchAction.reconnectWifi:
        if (reconnectWifiIfNeeded) {
          await startAutoReconnect();
        } else if (preference == TransportPreference.wifiOnly &&
            !hybrid.wifiConnected) {
          host = _lastWifiHost;
          connectionPhase = DeviceConnectionPhase.idle;
          notifyListeners();
        }
      case TransportModeSwitchAction.disconnectWifiAndWaitForBle:
        await hybrid.disconnectWifi();
        host = null;
        connectionPhase = DeviceConnectionPhase.idle;
        notifyListeners();
    }
  }

  TransportPreference get transportPreference => link is HybridDeviceLink
      ? (link as HybridDeviceLink).preference
      : TransportPreference.wifiOnly;

  Future<void> activateBleTransport() async {
    final hybrid = link;
    if (hybrid is! HybridDeviceLink) throw StateError('当前版本不支持 BLE 数据通信');
    if (hybrid.preference == TransportPreference.wifiOnly) {
      throw StateError('当前设置为仅 Wi-Fi，请先修改通信方式');
    }
    final previousPhase = connectionPhase;
    final previousHost = host;
    connectionPhase = DeviceConnectionPhase.connecting;
    notifyListeners();
    try {
      await hybrid.activateBle();
      host = 'BLE';
      await _initializeConnectedDevice();
      connectionPhase = DeviceConnectionPhase.online;
      notifyListeners();
    } catch (_) {
      final restored =
          hybrid.preference != TransportPreference.bleOnly &&
          hybrid.restoreWifiIfConnected();
      host = restored ? (_lastWifiHost ?? previousHost) : previousHost;
      connectionPhase = restored ? DeviceConnectionPhase.online : previousPhase;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> connectManually(String address, {int port = 8015}) async {
    final generation = _beginManualOperation();
    try {
      await _connect(address, port: port, generation: generation, manual: true);
      if (generation == _operationGeneration) {
        await savedDeviceStore.save(SavedDevice(host: address, port: port));
      }
    } catch (_) {
      if (generation == _operationGeneration) {
        connectionPhase = DeviceConnectionPhase.idle;
        notifyListeners();
      }
      rethrow;
    }
  }

  Future<void> connectDiscoveredManually(DiscoveredDevice device) async {
    final generation = _beginManualOperation();
    try {
      await _connect(
        device.address.address,
        port: device.port,
        generation: generation,
        manual: true,
      );
      if (generation == _operationGeneration) await _saveDiscovered(device);
    } catch (_) {
      if (generation == _operationGeneration) {
        connectionPhase = DeviceConnectionPhase.idle;
        notifyListeners();
      }
      rethrow;
    }
  }

  int _beginManualOperation() {
    _retryTimer?.cancel();
    _autoBusy = false;
    return ++_operationGeneration;
  }

  Future<void> _connect(
    String address, {
    required int port,
    required int generation,
    required bool manual,
  }) async {
    connectionPhase = DeviceConnectionPhase.connecting;
    notifyListeners();
    Future<void> action() async {
      await link.connect(address, port: port);
      if (generation != _operationGeneration) return;
      _lastWifiHost = address;
      host = address;
      await _initializeConnectedDevice();
      _retryAttempt = 0;
      connectionPhase = DeviceConnectionPhase.online;
      notifyListeners();
    }

    if (manual) {
      await _run(action);
    } else {
      await action();
    }
  }

  Future<void> _initializeConnectedDevice() async {
    await _loadDeviceInfo();
    await refresh();
    await refreshRuntime();
    await refreshProtection();
    await refreshLedConfig();
    await refreshEvents();
    await subscribe();
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => heartbeat(),
    );
    await _record(
      DeviceEventType.connection,
      EventSeverity.info,
      '设备已连接',
      detail: host,
    );
  }

  Future<void> startAutoReconnect() => _recoverAutomatically(immediate: true);

  Future<void> resumeAutoReconnect() async {
    if (!isOnline) await _recoverAutomatically(immediate: true);
  }

  Future<void> _recoverAutomatically({required bool immediate}) async {
    final hybrid = link is HybridDeviceLink ? link as HybridDeviceLink : null;
    if (hybrid != null && !hybrid.allowsWifiRecovery) {
      connectionPhase = DeviceConnectionPhase.idle;
      notifyListeners();
      return;
    }
    if (_usableBleTransport) {
      _restoreOnlineFromBle();
      return;
    }
    if (_autoBusy || isOnline) return;
    _retryTimer?.cancel();
    _autoBusy = true;
    final generation = ++_operationGeneration;
    try {
      final saved = await savedDeviceStore.load();
      if (generation != _operationGeneration) return;
      connectionPhase = DeviceConnectionPhase.discovering;
      notifyListeners();
      List<DiscoveredDevice> devices = const [];
      try {
        devices = await discover();
      } catch (_) {}
      if (generation != _operationGeneration) return;
      final selected = reconnectPolicy.selectDiscovered(saved, devices);
      if (selected != null) {
        await _connect(
          selected.address.address,
          port: selected.port,
          generation: generation,
          manual: false,
        );
        if (generation == _operationGeneration) await _saveDiscovered(selected);
        return;
      }
      final fallback = reconnectPolicy.fallbackEndpoint(saved);
      if (fallback != null) {
        await _connect(
          fallback.$1,
          port: fallback.$2,
          generation: generation,
          manual: false,
        );
        return;
      }
      connectionPhase = DeviceConnectionPhase.idle;
      notifyListeners();
    } catch (_) {
      if (generation == _operationGeneration) _scheduleRetry();
    } finally {
      if (generation == _operationGeneration) _autoBusy = false;
    }
  }

  Future<void> _saveDiscovered(DiscoveredDevice device) =>
      savedDeviceStore.save(
        SavedDevice(
          mac: device.mac,
          host: device.address.address,
          port: device.port,
        ),
      );

  void _scheduleRetry() {
    final hybrid = link is HybridDeviceLink ? link as HybridDeviceLink : null;
    if (hybrid != null && !hybrid.allowsWifiRecovery) {
      connectionPhase = DeviceConnectionPhase.idle;
      notifyListeners();
      return;
    }
    if (_usableBleTransport) {
      _restoreOnlineFromBle();
      return;
    }
    connectionPhase = DeviceConnectionPhase.waitingRetry;
    final delay = reconnectPolicy.retryDelay(_retryAttempt++);
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () => _recoverAutomatically(immediate: false));
    notifyListeners();
  }

  Future<void> _loadDeviceInfo() async {
    final p = await _checkedRequest(MessageId.getDeviceInfo, const []);
    if (p.length >= 2) firmwareVersion = String.fromCharCodes(p.sublist(2));
  }

  Future<void> refresh() async {
    final p = await _checkedRequest(MessageId.getPortStatus, const []);
    _acceptSnapshot(PayloadCodec.decodeSnapshot(p));
  }

  Future<void> refreshRuntime() async {
    final p = await _checkedRequest(MessageId.getRuntimeStatus, const []);
    if (p.length < 7) throw const FormatException('设备运行状态长度无效');
    rssiDbm = ByteData.sublistView(Uint8List.fromList(p)).getInt8(1);
    final nameLength = p[6];
    if (p.length < 7 + nameLength) throw const FormatException('SSID 长度无效');
    ssid = String.fromCharCodes(p.sublist(7, 7 + nameLength));
    notifyListeners();
  }

  Future<void> heartbeat() async {
    if (!link.connected || controlInProgress || otaInProgress) return;
    final started = DateTime.now().millisecondsSinceEpoch;
    final b = ByteData(4)..setUint32(0, started & 0xffffffff, Endian.little);
    try {
      await _checkedRequest(MessageId.heartbeat, b.buffer.asUint8List());
      linkHealth.recordHeartbeatSuccess();
      latencyMs = DateTime.now().millisecondsSinceEpoch - started;
      notifyListeners();
    } catch (_) {
      if (linkHealth.recordHeartbeatFailure() && !_autoBusy) _scheduleRetry();
      notifyListeners();
    }
  }

  Future<void> subscribe([int milliseconds = 1000]) async {
    final b = ByteData(2)
      ..setUint16(0, milliseconds.clamp(100, 5000), Endian.little);
    await _checkedRequest(MessageId.subscribeTelemetry, b.buffer.asUint8List());
  }

  Future<void> _resyncAfterTransportChange() async {
    if (connectionPhase != DeviceConnectionPhase.online || !link.connected) {
      return;
    }
    try {
      await refresh();
      await refreshRuntime();
      await subscribe();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refreshProtection() async {
    final p = await _checkedRequest(MessageId.getProtection, const []);
    if (p.length != 19) throw const FormatException('保护配置长度无效');
    _protectionPayload = List<int>.from(p);
    protectionMode = p[9];
    notifyListeners();
  }

  Future<void> refreshLedConfig() async {
    final p = await _checkedRequest(MessageId.getLedConfig, const []);
    ledDisplayEnabled = LedConfigCodec.decode(p);
    ledConfigLoaded = true;
    notifyListeners();
  }

  Future<void> setLedDisplayEnabled(bool enabled) async => _scopedOperation(
    (value) => operations.led = value,
    () => _run(() async {
      final p = await _checkedRequest(MessageId.setLedConfig, [
        enabled ? 1 : 0,
      ]);
      ledDisplayEnabled = LedConfigCodec.decode(p);
      ledConfigLoaded = true;
      await _record(
        DeviceEventType.control,
        EventSeverity.info,
        ledDisplayEnabled ? '硬件指示灯已开启' : '硬件指示灯已全部关闭',
      );
    }, control: true),
  );

  Future<void> setPort(int index, bool enabled) async => _scopedOperation(
    (value) => operations.setPort(index, value),
    () => _run(() async {
      portControls.begin(index, enabled);
      notifyListeners();
      try {
        final fault = snapshot?.ports[index].fault ?? 0;
        final command = selectPortControlCommand(
          enabled: enabled,
          fault: fault,
        );
        if (command == PortControlCommand.clearFault) {
          await _checkedRequest(MessageId.clearPortFault, [index]);
        } else {
          await _checkedRequest(MessageId.setPortEnable, [
            index,
            enabled ? 1 : 0,
          ]);
        }
        await refresh();
      } catch (_) {
        portControls.rollback(index);
        notifyListeners();
        rethrow;
      }
      unawaited(
        _record(
          DeviceEventType.control,
          EventSeverity.info,
          '端口 ${index + 1}${enabled ? '已开启' : '已关闭'}',
          port: index,
        ),
      );
    }, control: true),
  );

  Future<void> setAll(bool enabled) async => _scopedOperation(
    operations.setAllPorts,
    () => _run(() async {
      portControls.beginAll(enabled);
      notifyListeners();
      if (!enabled) {
        try {
          await _checkedRequest(MessageId.setAllPorts, [0]);
          await refresh();
        } catch (_) {
          portControls.rollbackAll();
          notifyListeners();
          rethrow;
        }
      } else {
        final failed = <int>[];
        for (var index = 0; index < 4; index++) {
          final fault = snapshot?.ports[index].fault ?? 0;
          try {
            if (fault != 0) {
              await _checkedRequest(MessageId.clearPortFault, [index]);
            } else {
              await _checkedRequest(MessageId.setPortEnable, [index, 1]);
            }
          } catch (_) {
            failed.add(index);
            portControls.rollback(index);
            notifyListeners();
          }
        }
        await refresh();
        if (failed.isNotEmpty) {
          await _record(
            DeviceEventType.protection,
            EventSeverity.warning,
            '已开启 ${4 - failed.length}/4 个端口',
            detail: '${failed.map((index) => '端口 ${index + 1}').join('、')}恢复失败',
          );
          return;
        }
      }
      unawaited(
        _record(
          DeviceEventType.control,
          EventSeverity.info,
          enabled ? '全部端口已开启' : '全部端口已关闭',
        ),
      );
    }, control: true),
  );

  Future<void> clearFault(int index) async => _scopedOperation(
    (value) => operations.setPort(index, value),
    () => _run(() async {
      portControls.begin(index, true);
      notifyListeners();
      try {
        await _checkedRequest(MessageId.clearPortFault, [index]);
        await refresh();
      } catch (_) {
        portControls.rollback(index);
        notifyListeners();
        rethrow;
      }
      unawaited(
        _record(
          DeviceEventType.protection,
          EventSeverity.info,
          '端口 ${index + 1} 已清除故障并恢复',
          port: index,
        ),
      );
    }, control: true),
  );

  Future<void> restartDevice() async => _scopedOperation(
    (value) => operations.restart = value,
    () => _run(() async {
      await _checkedRequest(MessageId.restartDevice, const []);
      await _record(DeviceEventType.control, EventSeverity.warning, '设备正在重启');
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }, control: true),
  );

  Future<void> setProtectionMode(int mode) async => _scopedOperation(
    (value) => operations.protection = value,
    () => _run(() async {
      if (_protectionPayload.length != 19) await refreshProtection();
      final next = List<int>.from(_protectionPayload)..[9] = mode;
      await _checkedRequest(MessageId.setProtection, next);
      _protectionPayload = next;
      protectionMode = mode;
      await _record(
        DeviceEventType.protection,
        EventSeverity.info,
        mode == 0 ? '保护模式改为锁定等待恢复' : '保护模式改为自动恢复',
      );
    }, control: true),
  );

  Future<List<int>> _checkedRequest(int messageId, List<int> payload) async {
    final response = await link.request(messageId, payload);
    if (response.payload.isEmpty) throw const FormatException('设备响应为空');
    final result = response.payload.first;
    if (result != 0) throw StateError(_resultMessage(result));
    return response.payload.sublist(1);
  }

  String _resultMessage(int result) => switch (result) {
    1 => '设备不支持该命令',
    2 => '命令长度错误',
    3 => '端口编号错误',
    4 => '设备正忙',
    5 => '设备拒绝操作',
    _ => '未知设备错误 $result',
  };

  void _onFrame(ProtocolFrame frame) {
    if (frame.messageId == MessageId.telemetryReport) {
      try {
        _acceptSnapshot(PayloadCodec.decodeTelemetry(frame.payload));
      } catch (_) {}
    } else if (frame.messageId == MessageId.deviceEvent) {
      _consumeDeviceEvent(frame.payload);
    }
  }

  void _acceptSnapshot(DeviceSnapshot next) {
    if (_usableBleTransport) _restoreOnlineFromBle();
    final previous = snapshot;
    portControls.confirm(next.ports.map((port) => port.enabled).toList());
    snapshot = next;
    if (next.rssiDbm != -127) rssiDbm = next.rssiDbm;
    final now = DateTime.now();
    for (var i = 0; i < next.ports.length; i++) {
      trends[i].add(
        TrendSample(
          timestamp: now,
          voltageV: next.ports[i].voltage,
          currentA: next.ports[i].current,
          powerW: next.ports[i].power,
        ),
      );
      if (previous != null &&
          previous.ports[i].sensorOnline &&
          !next.ports[i].sensorOnline) {
        _record(
          DeviceEventType.sensor,
          EventSeverity.critical,
          '端口 ${i + 1} 传感器离线',
          port: i,
        );
      }
    }
    _markFresh();
  }

  void _consumeDeviceEvent(List<int> p) {
    if (p.length != 11) return;
    final port = p[0], type = p[1], severity = p[2];
    _record(
      type == 1 ? DeviceEventType.alert : DeviceEventType.sensor,
      severity >= 2 ? EventSeverity.critical : EventSeverity.warning,
      type == 1 ? '端口 ${port + 1} 发生过流并已断电' : '端口 ${port + 1} 传感器异常',
      port: port,
    );
  }

  Future<void> _record(
    DeviceEventType type,
    EventSeverity severity,
    String title, {
    int? port,
    String? detail,
  }) async {
    await eventRepository.insert(
      DeviceEventRecord(
        deviceId: deviceId,
        port: port,
        type: type,
        severity: severity,
        title: title,
        detail: detail,
        occurredAt: DateTime.now(),
      ),
    );
    await refreshEvents();
  }

  Future<void> refreshEvents({DeviceEventType? type}) async {
    events = await eventRepository.list(deviceId, type: type);
    notifyListeners();
  }

  Future<void> clearAllEvents() async {
    await eventRepository.clearAll();
    events = const [];
    notifyListeners();
  }

  void beginExclusiveOta() {
    otaInProgress = true;
    busy = true;
    controlInProgress = true;
    notifyListeners();
  }

  void endExclusiveOta() {
    otaInProgress = false;
    busy = false;
    controlInProgress = false;
    if (!link.connected && !_autoBusy) _scheduleRetry();
    notifyListeners();
  }

  Future<void> recordOtaEvent(
    String title, {
    String? detail,
    bool warning = false,
  }) => _record(
    DeviceEventType.control,
    warning ? EventSeverity.warning : EventSeverity.info,
    title,
    detail: detail,
  );

  void _markFresh() {
    stale = false;
    linkHealth.recordHealthyTraffic();
    _staleTimer?.cancel();
    _staleTimer = Timer(const Duration(seconds: 4), () {
      stale = true;
      linkHealth.markTelemetryStale();
      _record(DeviceEventType.connection, EventSeverity.warning, '设备连接已超时');
      notifyListeners();
    });
    notifyListeners();
  }

  void _onLinkState(DeviceLinkState state) {
    if (state == DeviceLinkState.disconnected &&
        connectionPhase == DeviceConnectionPhase.online &&
        !_autoBusy &&
        !busy) {
      _scheduleRetry();
    }
  }

  bool get _usableBleTransport => hasUsableBleTransport(
    activeTransport: activeTransport,
    linkConnected: link.connected,
  );

  void _restoreOnlineFromBle() {
    _retryTimer?.cancel();
    if (_autoBusy) ++_operationGeneration;
    _autoBusy = false;
    _retryAttempt = 0;
    host = 'BLE';
    if (connectionPhase != DeviceConnectionPhase.online) {
      connectionPhase = DeviceConnectionPhase.online;
      notifyListeners();
    }
  }

  void _restoreOnlineFromWifi() {
    _retryTimer?.cancel();
    if (_autoBusy) ++_operationGeneration;
    _autoBusy = false;
    _retryAttempt = 0;
    host = _lastWifiHost ?? host;
    connectionPhase = DeviceConnectionPhase.online;
    notifyListeners();
  }

  Future<void> _run(
    Future<void> Function() action, {
    bool control = false,
  }) async {
    busy = true;
    if (control) controlInProgress = true;
    error = null;
    notifyListeners();
    try {
      await action();
    } catch (e) {
      error = e.toString();
      await _record(
        DeviceEventType.control,
        EventSeverity.warning,
        '操作失败',
        detail: error,
      );
      rethrow;
    } finally {
      if (control) controlInProgress = false;
      busy = false;
      notifyListeners();
      if (control && link.connected) unawaited(heartbeat());
    }
  }

  Future<void> _scopedOperation(
    void Function(bool value) setBusy,
    Future<void> Function() action,
  ) async {
    setBusy(true);
    notifyListeners();
    try {
      await action();
    } finally {
      setBusy(false);
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _staleTimer?.cancel();
    _heartbeatTimer?.cancel();
    _retryTimer?.cancel();
    _sub?.cancel();
    _linkStateSub?.cancel();
    _transportSub?.cancel();
    link.dispose();
    super.dispose();
  }
}
