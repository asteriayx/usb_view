import 'usb_connection.dart';

abstract final class UsbPortMapper {
  /// 选择 VL822 Hub，同时合并 USB 2.0 伴生 Hub 的端口
  static UsbHubSnapshot? selectVl822(List<UsbHubSnapshot> hubs) {
    // 优先找 VL822 (VID 0x2109, PID 0x0822)
    UsbHubSnapshot? primary;
    for (final hub in hubs) {
      if (hub.isVl822 && hub.ports.length >= 4) {
        primary = hub;
        break;
      }
    }
    // 兜底：任意 Via Labs Hub
    primary ??= hubs.where((h) => h.isViaLabsHub && h.ports.length >= 4).firstOrNull;
    if (primary == null) return null;

    // 查找伴生 Hub（同 VID，不同 PID，相同端口数）
    final companions = hubs.where((h) =>
        h.isViaLabsHub &&
        h.id != primary!.id &&
        h.ports.length >= 4 &&
        !_portsOverlap(primary, h));

    if (companions.isEmpty) return primary;

    // 合并伴生 Hub 的端口：优先保留已连接设备的端口
    final mergedPorts = List<UsbPortConnection>.from(primary.ports);
    for (final companion in companions) {
      for (final cPort in companion.ports) {
        final existing = mergedPorts
            .where((p) => p.hubPortNumber == cPort.hubPortNumber)
            .firstOrNull;
        if (existing == null) {
          mergedPorts.add(cPort);
        } else if (!existing.connected && cPort.connected) {
          // 伴生 Hub 上有设备连接，替换主 Hub 的空闲端口
          mergedPorts[mergedPorts.indexOf(existing)] = cPort;
        }
      }
    }

    return UsbHubSnapshot(
      id: primary.id,
      name: primary.name,
      vendorId: primary.vendorId,
      productId: primary.productId,
      ports: mergedPorts,
    );
  }

  /// 检查两个 Hub 的端口是否有重叠的已连接设备
  static bool _portsOverlap(UsbHubSnapshot a, UsbHubSnapshot b) {
    for (final pa in a.ports) {
      if (!pa.connected) continue;
      for (final pb in b.ports) {
        if (pb.connected && pa.hubPortNumber == pb.hubPortNumber) return true;
      }
    }
    return false;
  }

  static List<UsbPortConnection?> mapLogicalPorts(
    UsbHubSnapshot hub, {
    List<int> logicalToHubPort = const [1, 2, 3, 4],
  }) {
    if (logicalToHubPort.length != 4) {
      throw const FormatException('端口映射必须包含四个端口');
    }
    return logicalToHubPort
        .map((number) {
          for (final port in hub.ports) {
            if (port.hubPortNumber == number) return port;
          }
          return null;
        })
        .toList(growable: false);
  }
}
