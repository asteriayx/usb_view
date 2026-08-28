import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../core/network/device_link.dart';
import '../../core/network/hybrid_device_link.dart';
import '../../core/protocol/protocol_constants.dart';
import '../../core/protocol/protocol_frame.dart';
import '../device/device_controller.dart';
import 'ota_package.dart';
import 'ota_progress.dart';

final class OtaController extends ChangeNotifier {
  OtaController(this.link, this.device);
  final DeviceLink link;
  final DeviceController device;
  OtaPackage? package;
  OtaProgress progress = const OtaProgress();
  bool _cancelRequested = false;
  bool _exclusiveMode = false;

  bool get running =>
      progress.phase == OtaTransferPhase.uploading ||
      progress.phase == OtaTransferPhase.verifying ||
      progress.phase == OtaTransferPhase.rebooting;

  void selectPackage(OtaPackage value) {
    package = value;
    progress = OtaProgress(
      phase: OtaTransferPhase.ready,
      totalBytes: value.imageSize,
    );
    notifyListeners();
  }

  Future<void> start() async {
    final selected = package;
    if (selected == null) throw StateError('请先选择签名固件');
    if (!link.connected) throw StateError('ESP32 尚未连接');
    if (link is HybridDeviceLink &&
        (link as HybridDeviceLink).activeTransport == ActiveTransport.ble) {
      throw StateError('OTA 仅支持 Wi-Fi，请先切换到局域网通信');
    }
    _cancelRequested = false;
    device.beginExclusiveOta();
    _exclusiveMode = true;
    final started = DateTime.now();
    try {
      var status = await _status();
      var offset = 0;
      if (status.phase == 2 && status.offset > 0) {
        if (!_sameDigest(status.digest, selected.digest)) {
          await _request(MessageId.otaAbort, const []);
        } else {
          offset = status.offset;
        }
      }
      if (offset == 0) {
        status = await _request(MessageId.otaBegin, _beginPayload(selected));
        offset = status.offset;
      }
      progress = OtaProgress(
        phase: OtaTransferPhase.uploading,
        confirmedBytes: offset,
        totalBytes: selected.imageSize,
      );
      notifyListeners();
      final file = await File(selected.path).open();
      try {
        while (offset < selected.imageSize) {
          if (_cancelRequested) throw const _OtaCancelled();
          await file.setPosition(offset);
          final count = (selected.imageSize - offset).clamp(
            0,
            OtaProtocol.maxChunk,
          );
          final chunk = await file.read(count);
          final payload = BytesBuilder(copy: false)
            ..add(_u32(offset))
            ..add(chunk);
          final reply = await _requestWithRetry(
            MessageId.otaChunk,
            payload.takeBytes(),
            selected,
          );
          if (reply.offset <= offset) throw StateError('设备未确认新的固件数据');
          offset = reply.offset;
          final seconds =
              DateTime.now().difference(started).inMilliseconds / 1000;
          progress = progress.copyWith(
            confirmedBytes: offset,
            bytesPerSecond: seconds <= 0 ? 0 : offset / seconds,
          );
          notifyListeners();
        }
      } finally {
        await file.close();
      }
      progress = progress.copyWith(phase: OtaTransferPhase.verifying);
      notifyListeners();
      await _request(MessageId.otaEnd, const []);
      progress = progress.copyWith(
        phase: OtaTransferPhase.rebooting,
        message: '设备正在重启并进行 30 秒健康确认',
      );
      notifyListeners();
      await device.recordOtaEvent('固件 ${selected.version} 已上传，等待设备健康确认');
      device.endExclusiveOta();
      _exclusiveMode = false;
      await Future<void>.delayed(const Duration(seconds: 35));
      if (!device.isOnline || device.firmwareVersion != selected.version) {
        throw StateError(
          device.isOnline
              ? '设备回报版本 ${device.firmwareVersion ?? '未知'}，预期 ${selected.version}，可能已自动回滚'
              : '设备未在健康确认时限内重新上线',
        );
      }
      progress = progress.copyWith(
        phase: OtaTransferPhase.success,
        message: '设备已重连，版本 ${selected.version} 健康确认通过',
      );
      await device.recordOtaEvent('固件 ${selected.version} 升级并健康确认成功');
    } on _OtaCancelled {
      try {
        await _request(MessageId.otaAbort, const []);
      } catch (_) {}
      progress = progress.copyWith(
        phase: OtaTransferPhase.cancelled,
        message: '升级已取消',
      );
      await device.recordOtaEvent('固件升级已取消', warning: true);
    } catch (error) {
      progress = progress.copyWith(
        phase: OtaTransferPhase.failed,
        message: error.toString(),
      );
      await device.recordOtaEvent(
        '固件升级失败',
        detail: error.toString(),
        warning: true,
      );
      rethrow;
    } finally {
      if (_exclusiveMode) {
        device.endExclusiveOta();
        _exclusiveMode = false;
      }
      notifyListeners();
    }
  }

  void cancel() => _cancelRequested = true;

  Future<_OtaReply> _requestWithRetry(
    int id,
    List<int> payload,
    OtaPackage selected,
  ) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        return await _request(id, payload);
      } catch (_) {
        if (attempt == 2 || !link.connected) rethrow;
        final status = await _status();
        if (!_sameDigest(status.digest, selected.digest)) rethrow;
        if (status.offset >
            ByteData.sublistView(
              Uint8List.fromList(payload),
            ).getUint32(0, Endian.little)) {
          return status;
        }
      }
    }
    throw StateError('OTA 重试失败');
  }

  Future<_OtaReply> _status() => _request(MessageId.otaStatus, const []);

  Future<_OtaReply> _request(int id, List<int> payload) async {
    final ProtocolFrame response = await link.request(id, payload);
    if (response.payload.length < 6) throw const FormatException('OTA 响应长度无效');
    final result = response.payload[0];
    if (result != 0) throw StateError(_error(result));
    final data = ByteData.sublistView(Uint8List.fromList(response.payload));
    return _OtaReply(
      phase: response.payload[1],
      offset: data.getUint32(2, Endian.little),
      digest: response.payload.length >= 38
          ? Uint8List.fromList(response.payload.sublist(6, 38))
          : Uint8List(0),
    );
  }

  List<int> _beginPayload(OtaPackage value) {
    final version = Uint8List.fromList(value.version.codeUnits);
    final model = Uint8List.fromList(value.model.codeUnits);
    return (BytesBuilder(copy: false)
          ..add(_u32(value.imageSize))
          ..add(value.digest)
          ..addByte(version.length)
          ..add(version)
          ..addByte(model.length)
          ..add(model)
          ..add(_u16(value.canonicalManifest.length))
          ..add(value.canonicalManifest)
          ..add(_u16(value.signature.length))
          ..add(value.signature))
        .takeBytes();
  }

  Uint8List _u16(int value) =>
      Uint8List(2)..buffer.asByteData().setUint16(0, value, Endian.little);
  Uint8List _u32(int value) =>
      Uint8List(4)..buffer.asByteData().setUint32(0, value, Endian.little);
  bool _sameDigest(List<int> a, List<int> b) =>
      a.length == b.length &&
      List.generate(a.length, (i) => a[i] == b[i]).every((v) => v);
  String _error(int code) => switch (code) {
    0x21 => '固件包格式错误',
    0x22 => '固件型号不匹配',
    0x23 => '不允许降级',
    0x24 => 'OTA 分区空间不足',
    0x25 => '固件偏移不一致',
    0x26 => 'Flash 写入失败',
    0x27 => 'SHA-256 校验失败',
    0x28 => 'ECDSA 签名无效',
    0x29 => 'OTA 状态冲突',
    _ => '设备 OTA 错误 0x${code.toRadixString(16)}',
  };
}

final class _OtaReply {
  const _OtaReply({
    required this.phase,
    required this.offset,
    required this.digest,
  });
  final int phase;
  final int offset;
  final Uint8List digest;
}

final class _OtaCancelled implements Exception {
  const _OtaCancelled();
}
