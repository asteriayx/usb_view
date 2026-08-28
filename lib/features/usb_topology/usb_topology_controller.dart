import 'dart:async';
import 'package:flutter/foundation.dart';
import 'usb_connection.dart';
import 'usb_port_mapper.dart';

typedef UsbHubScanner = Future<List<UsbHubSnapshot>> Function();
typedef DiskIoScanner = Future<List<DiskIoSnapshot>> Function();
typedef UsbMappingLoader = Future<List<int>?> Function();
typedef UsbMappingSaver = Future<void> Function(List<int> mapping);
typedef UsbHubIdLoader = Future<String?> Function();
typedef UsbHubIdSaver = Future<void> Function(String hubId);

final class UsbTopologyController extends ChangeNotifier {
  UsbTopologyController({
    required UsbHubScanner scan,
    DiskIoScanner? scanDiskIo,
    UsbMappingLoader? loadMapping,
    UsbMappingSaver? saveMapping,
    UsbHubIdLoader? loadHubId,
    UsbHubIdSaver? saveHubId,
  }) : _scan = scan,
       _scanDiskIo = scanDiskIo,
       _loadMapping = loadMapping,
       _saveMapping = saveMapping,
       _loadHubId = loadHubId,
       _saveHubId = saveHubId;

  final UsbHubScanner _scan;
  final DiskIoScanner? _scanDiskIo;
  final UsbMappingLoader? _loadMapping;
  final UsbMappingSaver? _saveMapping;
  final UsbHubIdLoader? _loadHubId;
  final UsbHubIdSaver? _saveHubId;
  Timer? _timer;
  bool _refreshing = false;
  UsbHubSnapshot? selectedHub;
  List<UsbHubSnapshot> availableHubs = const [];
  List<UsbPortConnection?> logicalPorts = List.filled(4, null);
  List<int> logicalToHubPort = const [1, 2, 3, 4];
  String? preferredHubId;
  String? error;
  DateTime? updatedAt;

  // 磁盘 I/O 速率跟踪
  Map<int, _DiskIoSample> _lastDiskIo = {};
  DateTime? _lastDiskIoTime;

  Future<void> start() async {
    preferredHubId = await _loadHubId?.call();
    final saved = await _loadMapping?.call();
    if (saved != null &&
        saved.length == 4 &&
        saved.toSet().length == 4 &&
        saved.every((port) => port >= 1 && port <= 4)) {
      logicalToHubPort = List<int>.unmodifiable(saved);
    }
    await refresh();
    _timer ??= Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(refresh()),
    );
  }

  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final hubs = await _scan();
      availableHubs = List<UsbHubSnapshot>.unmodifiable(
        hubs.where((hub) => hub.ports.isNotEmpty),
      );
      selectedHub = _selectPreferredHub(availableHubs);
      if (selectedHub == null) {
        logicalPorts = List.filled(4, null);
        error = availableHubs.isEmpty ? '未发现 USB Hub' : '请选择 USB Hub';
      } else {
        logicalPorts = UsbPortMapper.mapLogicalPorts(
          selectedHub!,
          logicalToHubPort: logicalToHubPort,
        );
        error = null;
      }
      // 查询磁盘 I/O 并计算速率
      await _updateDiskIoRates();
      updatedAt = DateTime.now();
    } catch (exception) {
      error = 'USB 协议读取失败：$exception';
    } finally {
      _refreshing = false;
      notifyListeners();
    }
  }

  Future<void> selectHub(String hubId) async {
    final hub = availableHubs.where((hub) => hub.id == hubId).firstOrNull;
    if (hub == null) {
      throw const FormatException('选择的 USB Hub 不存在');
    }
    preferredHubId = hubId;
    selectedHub = hub;
    logicalPorts = UsbPortMapper.mapLogicalPorts(
      hub,
      logicalToHubPort: logicalToHubPort,
    );
    error = null;
    final saver = _saveHubId;
    if (saver != null) await saver(hubId);
    notifyListeners();
  }

  void setLogicalMapping(List<int> mapping) {
    if (mapping.length != 4 || mapping.toSet().length != 4) {
      throw const FormatException('端口映射必须是四个不重复的物理端口');
    }
    logicalToHubPort = List<int>.unmodifiable(mapping);
    final saver = _saveMapping;
    if (saver != null) unawaited(saver(logicalToHubPort));
    final hub = selectedHub;
    if (hub != null) {
      logicalPorts = UsbPortMapper.mapLogicalPorts(
        hub,
        logicalToHubPort: logicalToHubPort,
      );
    }
    notifyListeners();
  }

  UsbHubSnapshot? _selectPreferredHub(List<UsbHubSnapshot> hubs) {
    final automatic = UsbPortMapper.selectVl822(hubs);
    if (automatic != null) return automatic;
    final id = preferredHubId;
    if (id == null || id.isEmpty) return null;
    return hubs.where((hub) => hub.id == id).firstOrNull;
  }

  Future<void> _updateDiskIoRates() async {
    final scanner = _scanDiskIo;
    if (scanner == null) return;
    try {
      final disks = await scanner();
      final now = DateTime.now();
      final prevTime = _lastDiskIoTime;
      final prevIo = _lastDiskIo;

      // 构建当前采样，记录每个磁盘的 VID/PID
      final currentIo = <int, _DiskIoSample>{};
      for (final d in disks) {
        currentIo[d.diskNumber] = _DiskIoSample(
          readBytes: d.readBytes,
          writeBytes: d.writeBytes,
          vidPid: d.vidPid.toUpperCase(),
        );
      }

      // 计算速率（需要两次采样）
      Map<int, ({int readRate, int writeRate, String vidPid})> rates = {};
      if (prevTime != null) {
        final elapsed = now.difference(prevTime).inMilliseconds;
        if (elapsed > 0) {
          for (final entry in currentIo.entries) {
            final prev = prevIo[entry.key];
            if (prev != null) {
              final readRate =
                  ((entry.value.readBytes - prev.readBytes) * 1000 ~/ elapsed)
                      .clamp(0, 999999999);
              final writeRate =
                  ((entry.value.writeBytes - prev.writeBytes) * 1000 ~/ elapsed)
                      .clamp(0, 999999999);
              rates[entry.key] = (
                readRate: readRate,
                writeRate: writeRate,
                vidPid: entry.value.vidPid,
              );
            }
          }
        }
      }

      _lastDiskIo = currentIo;
      _lastDiskIoTime = now;

      // 用 VID/PID 精确匹配磁盘 I/O 到 USB 端口
      if (rates.isNotEmpty && selectedHub != null) {
        // 构建 VID/PID → 速率 的查找表（仅 USB 磁盘）
        final vidPidToRate = <String, ({int readRate, int writeRate})>{};
        final unmatchedRates = <({int readRate, int writeRate})>[];
        for (final rate in rates.values) {
          if (rate.vidPid.isNotEmpty) {
            vidPidToRate[rate.vidPid] = (
              readRate: rate.readRate,
              writeRate: rate.writeRate,
            );
          } else {
            unmatchedRates.add((readRate: rate.readRate, writeRate: rate.writeRate));
          }
        }

        final updatedPorts = <UsbPortConnection>[];
        int fallbackIdx = 0;
        for (final port in selectedHub!.ports) {
          if (port.connected) {
            // 优先 VID/PID 精确匹配
            final portVidPid =
                'VID_${port.vendorId.toRadixString(16).padLeft(4, '0').toUpperCase()}'
                '&PID_${port.productId.toRadixString(16).padLeft(4, '0').toUpperCase()}';
            var rate = vidPidToRate[portVidPid];
            // VID/PID 匹配不上则用顺序兜底
            if (rate == null && fallbackIdx < unmatchedRates.length) {
              rate = unmatchedRates[fallbackIdx];
              fallbackIdx++;
            }
            updatedPorts.add(UsbPortConnection(
              hubId: port.hubId,
              hubPortNumber: port.hubPortNumber,
              speed: port.speed,
              connected: port.connected,
              vendorId: port.vendorId,
              productId: port.productId,
              deviceName: port.deviceName,
              readBytesPerSec: rate?.readRate ?? 0,
              writeBytesPerSec: rate?.writeRate ?? 0,
            ));
          } else {
            updatedPorts.add(port);
          }
        }
        selectedHub = UsbHubSnapshot(
          id: selectedHub!.id,
          name: selectedHub!.name,
          vendorId: selectedHub!.vendorId,
          productId: selectedHub!.productId,
          ports: updatedPorts,
        );
        logicalPorts = UsbPortMapper.mapLogicalPorts(
          selectedHub!,
          logicalToHubPort: logicalToHubPort,
        );
      }
    } catch (_) {
      // 磁盘 I/O 查询失败不影响主流程
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final class _DiskIoSample {
  const _DiskIoSample({
    required this.readBytes,
    required this.writeBytes,
    this.vidPid = '',
  });
  final int readBytes;
  final int writeBytes;
  final String vidPid;
}
