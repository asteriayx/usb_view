import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/network/ble_fragment_codec.dart';
import '../../core/protocol/frame_codec.dart';
import '../../core/protocol/protocol_constants.dart';
import '../../core/protocol/protocol_frame.dart';
import 'wifi_credentials.dart';
import 'ble_connection_error.dart';
import 'ble_gatt_cache_policy.dart';

const bleServiceUuid = '7d610001-6d9f-4fc0-9f35-3b34f347b700';
String _charUuid(int suffix) =>
    '7d6100${suffix.toString().padLeft(2, '0')}-6d9f-4fc0-9f35-3b34f347b700';

final class BleProvisioner {
  BluetoothDevice? _device;
  BluetoothCharacteristic? _credentials, _status, _clear, _commandRx, _dataTx;
  StreamSubscription<List<int>>? _statusSub;
  StreamSubscription<List<int>>? _dataSub;
  StreamSubscription<BluetoothConnectionState>? _connectionSub;
  Timer? _statusPoll;
  bool _readingStatus = false;
  final _wifiStates = StreamController<int>.broadcast();
  final _dataEvents = StreamController<ProtocolFrame>.broadcast();
  final _dataConnectionStates = StreamController<bool>.broadcast();
  final _frameDecoder = FrameDecoder();
  final _fragmentDecoder = BleFragmentDecoder();
  final Map<int, Completer<ProtocolFrame>> _pending = {};
  int _sequence = 1, _transferId = 1;
  Stream<int> get wifiStates => _wifiStates.stream;
  Stream<ProtocolFrame> get dataEvents => _dataEvents.stream;
  Stream<bool> get dataConnectionStates => _dataConnectionStates.stream;
  bool get dataReady => _commandRx != null && _dataTx != null;

  Future<Stream<List<ScanResult>>> scan() async {
    final permissions = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
    final bluetoothDenied =
        permissions[Permission.bluetoothScan]?.isGranted != true ||
        permissions[Permission.bluetoothConnect]?.isGranted != true;
    if (bluetoothDenied) {
      throw StateError('蓝牙扫描权限被拒绝，请在系统设置中允许“附近的设备”权限');
    }
    await FlutterBluePlus.stopScan();
    await FlutterBluePlus.startScan(timeout: const Duration(seconds: 8));
    return FlutterBluePlus.scanResults.map(
      (items) => items.where((r) {
        final name = r.advertisementData.advName.isNotEmpty
            ? r.advertisementData.advName
            : r.device.platformName;
        final hasService = r.advertisementData.serviceUuids.any(
          (uuid) => uuid.str.toLowerCase() == bleServiceUuid,
        );
        return hasService || name.startsWith('USBMON-ESP32S3');
      }).toList(),
    );
  }

  Future<void> connect(BluetoothDevice device) async {
    await _statusSub?.cancel();
    await _dataSub?.cancel();
    if (_device != null && _device != device) await _device?.disconnect();
    _device = device;
    if (!device.isConnected) {
      Object? lastError;
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          await device.connect(
            license: License.nonprofit,
            timeout: const Duration(seconds: 12),
          );
          lastError = null;
          break;
        } catch (error) {
          lastError = error;
          if (!isRetryableBleConnectionError(error) || attempt == 2) rethrow;
          try {
            await device.disconnect();
          } catch (_) {}
          await Future<void>.delayed(
            Duration(milliseconds: 800 * (attempt + 1)),
          );
        }
      }
      if (lastError != null) throw lastError;
    }
    var services = await device.discoverServices();
    var service = services.firstWhere(
      (s) => s.uuid.str.toLowerCase() == bleServiceUuid,
    );
    bool contains(int suffix) => service.characteristics.any(
          (item) => item.uuid.str.toLowerCase() == _charUuid(suffix),
        );
    if (shouldRefreshBleGattCache(
      isAndroid: Platform.isAndroid,
      hasCommandRx: contains(7),
      hasDataTx: contains(8),
    )) {
      await device.clearGattCache();
      await Future<void>.delayed(const Duration(milliseconds: 700));
      services = await device.discoverServices();
      service = services.firstWhere(
        (s) => s.uuid.str.toLowerCase() == bleServiceUuid,
      );
    }
    BluetoothCharacteristic find(int suffix) => service.characteristics
        .firstWhere((c) => c.uuid.str.toLowerCase() == _charUuid(suffix));
    _credentials = find(2);
    _status = find(3);
    _clear = find(4);
    final hasCommand = contains(7);
    final hasData = contains(8);
    if (!hasCommand || !hasData) {
      throw StateError('已刷新蓝牙服务，但仍缺少 BLE 数据特征；请重启 ESP32 后重新连接');
    }
    _commandRx = find(7);
    _dataTx = find(8);
    await _dataTx!.setNotifyValue(true);
    _dataSub = _dataTx!.onValueReceived.listen(_onDataFragment);
    try {
      await device.requestMtu(247);
    } catch (_) {}
    _dataConnectionStates.add(true);
    await _connectionSub?.cancel();
    _connectionSub = device.connectionState.listen((state) {
      if (state == BluetoothConnectionState.disconnected) {
        _commandRx = _dataTx = null;
        if (!_dataConnectionStates.isClosed) _dataConnectionStates.add(false);
        for (final pending in _pending.values) {
          if (!pending.isCompleted) {
            pending.completeError(StateError('BLE 已断开'));
          }
        }
        _pending.clear();
      }
    });
    await _status!.setNotifyValue(true);
    _statusSub = _status!.onValueReceived.listen((value) {
      _publishWifiState(value);
    });
    await _readWifiState();
    _statusPoll?.cancel();
    _statusPoll = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _readWifiState(),
    );
  }

  void _onDataFragment(List<int> fragment) {
    final bytes = _fragmentDecoder.add(
      fragment,
      nowMilliseconds: DateTime.now().millisecondsSinceEpoch,
    );
    if (bytes == null) return;
    _frameDecoder.add(bytes);
    for (final frame in _frameDecoder.takeFrames()) {
      final waiter = _pending.remove(frame.sequence);
      if (waiter != null) {
        waiter.complete(frame);
      } else if (!_dataEvents.isClosed) {
        _dataEvents.add(frame);
      }
    }
  }

  Future<ProtocolFrame> requestData(int messageId, List<int> payload) async {
    final command = _commandRx;
    if (command == null) throw StateError('BLE 数据通道尚未连接');
    final sequence = _sequence++;
    final completer = Completer<ProtocolFrame>();
    _pending[sequence] = completer;
    final bytes = FrameCodec.encode(
      ProtocolFrame(
        flags: FrameFlag.request,
        messageId: messageId,
        sequence: sequence,
        payload: payload,
      ),
    );
    try {
      for (final fragment in encodeBleFragments(
        bytes,
        transferId: _transferId++,
        mtuPayload: 180,
      )) {
        await command.write(fragment, withoutResponse: false);
      }
      return await completer.future.timeout(const Duration(seconds: 5));
    } finally {
      _pending.remove(sequence);
    }
  }

  void _publishWifiState(List<int> value) {
    if (value.isNotEmpty && !_wifiStates.isClosed) {
      _wifiStates.add(value.first);
    }
  }

  Future<void> _readWifiState() async {
    final characteristic = _status;
    if (characteristic == null || _readingStatus) return;
    _readingStatus = true;
    try {
      _publishWifiState(await characteristic.read());
    } catch (_) {
      // Notifications remain the primary path; polling recovers missed updates.
    } finally {
      _readingStatus = false;
    }
  }

  Future<void> sendCredentials(String ssid, String password) async {
    final s = utf8.encode(ssid), p = utf8.encode(password);
    final validationError = validateWifiCredentials(ssid, password);
    if (validationError != null) throw FormatException(validationError);
    final characteristic = _credentials;
    if (characteristic == null) {
      throw StateError('请先连接 ESP32 蓝牙');
    }
    await characteristic.write([
      s.length,
      ...s,
      p.length,
      ...p,
    ], withoutResponse: false);
    await _readWifiState();
  }

  Future<void> clearCredentials() async {
    final c = _clear;
    if (c == null) {
      throw StateError('请先连接 ESP32 蓝牙');
    }
    await c.write([1]);
  }

  Future<void> dispose() async {
    _statusPoll?.cancel();
    await _statusSub?.cancel();
    await _dataSub?.cancel();
    await _connectionSub?.cancel();
    await _device?.disconnect();
    await _wifiStates.close();
    await _dataEvents.close();
    await _dataConnectionStates.close();
  }
}
