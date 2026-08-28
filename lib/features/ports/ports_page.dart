import 'package:flutter/material.dart';
import '../../core/protocol/payload_codec.dart';
import '../device/device_controller.dart';
import '../device/global_port_state.dart';
import 'uptime_format.dart';
import 'port_layout.dart';
import 'usb_protocol_badge.dart';
import '../usb_topology/usb_topology_controller.dart';
import '../usb_topology/usb_connection.dart';

class PortsPage extends StatelessWidget {
  const PortsPage({super.key, required this.controller, this.usbTopology});
  final DeviceController controller;
  final UsbTopologyController? usbTopology;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([
      controller,
      if (usbTopology != null) usbTopology!,
    ]),
    builder: (_, __) {
      final ports =
          controller.snapshot?.ports ??
          List.generate(
            4,
            (_) => const PortSnapshot(
              enabled: true,
              loaded: false,
              sensorOnline: false,
              protection: 0,
              fault: 0,
              voltage: 0,
              current: 0,
              power: 0,
            ),
          );
      final totalCurrent = ports.fold<double>(
        0,
        (sum, p) => sum + (p.sensorOnline ? p.current : 0),
      );
      final totalPower = ports.fold<double>(
        0,
        (sum, p) => sum + (p.sensorOnline ? p.power : 0),
      );
      final active = ports.where((p) => p.enabled && p.loaded).length;
      return LayoutBuilder(
        builder: (_, box) => CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
              sliver: SliverToBoxAdapter(
                child: _Summary(
                  current: totalCurrent,
                  power: totalPower,
                  active: active,
                  uptimeMs: controller.snapshot?.uptimeMilliseconds ?? 0,
                  online: controller.isOnline,
                  globalState: classifyGlobalPortState(
                    List.generate(
                      4,
                      (i) => controller.portControls.effectiveEnabled(
                        i,
                        ports[i].enabled,
                      ),
                    ),
                  ),
                  pending: List.generate(
                    4,
                    controller.portControls.isPending,
                  ).any((value) => value),
                  onAll: controller.setAll,
                ),
              ),
            ),
            if (usbTopology != null)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                sliver: SliverToBoxAdapter(
                  child: _UsbTopologyHeader(controller: usbTopology!),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 112),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: PortLayout.columnCount(box.maxWidth),
                  mainAxisExtent: PortLayout.cardExtent(box.maxWidth),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                delegate: SliverChildBuilderDelegate(
                  (_, i) => _PortCard(
                    index: i,
                    port: ports[i],
                    effectiveEnabled: controller.portControls.effectiveEnabled(
                      i,
                      ports[i].enabled,
                    ),
                    pending: controller.portControls.isPending(i),
                    stale: controller.stale,
                    controlsEnabled:
                        controller.isOnline && !controller.otaInProgress,
                    onToggle: (v) =>
                        controller.setPort(i, v).catchError((_) {}),
                    onClear: () => controller.clearFault(i).catchError((_) {}),
                    usbPort: usbTopology?.logicalPorts[i],
                  ),
                  childCount: 4,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.current,
    required this.power,
    required this.active,
    required this.uptimeMs,
    required this.online,
    required this.globalState,
    required this.pending,
    required this.onAll,
  });
  final double current, power;
  final int active, uptimeMs;
  final bool online, pending;
  final GlobalPortState globalState;
  final Future<void> Function(bool) onAll;
  @override
  Widget build(BuildContext context) {
    final uptime = formatUptime(uptimeMs);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: .08),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: scheme.onSurface),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(online ? '设备实时总输出' : '设备离线'),
                const Spacer(),
                Text('运行 $uptime'),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${power.toStringAsFixed(2)} W',
              style: TextStyle(
                color: scheme.primary,
                fontSize: 34,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: Text('总电流\n${current.toStringAsFixed(2)} A')),
                Expanded(child: Text('负载端口\n$active / 4')),
                FilledButton.tonalIcon(
                  onPressed: pending || !online
                      ? null
                      : () => onAll(
                          globalState == GlobalPortState.allDisabled,
                        ).catchError((_) {}),
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: Icon(
                      globalState == GlobalPortState.allEnabled
                          ? Icons.power_off_rounded
                          : Icons.play_arrow_rounded,
                      key: ValueKey(globalState),
                    ),
                  ),
                  label: Text(
                    pending
                        ? '切换中'
                        : switch (globalState) {
                            GlobalPortState.allEnabled => '全部关闭',
                            GlobalPortState.mixed => '关闭全部',
                            GlobalPortState.allDisabled => '全部开启',
                          },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PortCard extends StatelessWidget {
  const _PortCard({
    required this.index,
    required this.port,
    required this.effectiveEnabled,
    required this.pending,
    required this.stale,
    required this.controlsEnabled,
    required this.onToggle,
    required this.onClear,
    this.usbPort,
  });
  final int index;
  final PortSnapshot port;
  final bool effectiveEnabled, pending, stale, controlsEnabled;
  final ValueChanged<bool> onToggle;
  final VoidCallback onClear;
  final UsbPortConnection? usbPort;
  @override
  Widget build(BuildContext context) {
    final fault = port.fault != 0;
    final scheme = Theme.of(context).colorScheme;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final color = fault
        ? scheme.error
        : pending
        ? scheme.primary
        : port.loaded
        ? const Color(0xFF16835D)
        : scheme.onSurfaceVariant;
    final status = fault
        ? (port.fault == 1 ? '过流断电' : '传感器离线')
        : !port.sensorOnline
        ? '等待数据'
        : port.loaded
        ? '负载运行中'
        : '空闲';
    return AnimatedContainer(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: fault
            ? scheme.errorContainer.withValues(alpha: .42)
            : pending
            ? scheme.primaryContainer.withValues(alpha: .38)
            : port.loaded
            ? const Color(0xFF16835D).withValues(alpha: .08)
            : scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: color.withValues(
            alpha: fault || pending || port.loaded ? .55 : .16,
          ),
          width: fault || pending || port.loaded ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withValues(alpha: .07),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AnimatedContainer(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 500),
                curve: Curves.easeOutBack,
                width: fault || pending || port.loaded ? 6 : 4,
                height: fault || pending || port.loaded ? 36 : 30,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: fault || pending || port.loaded
                      ? [
                          BoxShadow(
                            color: color.withValues(alpha: .32),
                            blurRadius: 10,
                          ),
                        ]
                      : null,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '端口 ${index + 1}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    PortStatusTransition(settledStatus: status, color: color),
                  ],
                ),
              ),
              Switch(
                value: effectiveEnabled,
                onChanged: controlsEnabled && !pending ? onToggle : null,
              ),
            ],
          ),
          const Spacer(),
          if (usbPort != null) ...[
            UsbProtocolBadge(port: usbPort),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(child: _Metric('电压', port.voltage, 'V')),
              const SizedBox(width: 12),
              Expanded(child: _Metric('电流', port.current, 'A')),
              const SizedBox(width: 12),
              Expanded(child: _Metric('功率', port.power, 'W')),
            ],
          ),
          const Spacer(),
          Row(
            children: [
              Icon(
                stale ? Icons.schedule_rounded : Icons.sensors_rounded,
                size: 17,
              ),
              const SizedBox(width: 7),
              Text(
                stale ? '数据已过期' : '实时数据',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Spacer(),
              if (fault)
                TextButton.icon(
                  onPressed: controlsEnabled && !pending ? onClear : null,
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('清除故障并恢复'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UsbTopologyHeader extends StatelessWidget {
  const _UsbTopologyHeader({required this.controller});
  final UsbTopologyController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hub = controller.selectedHub;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            hub == null ? Icons.usb_off_rounded : Icons.hub_rounded,
            color: hub == null ? scheme.error : scheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hub?.name ?? '选择 Windows USB Hub',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  controller.error ?? '已读取下行端口实际协商速率',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (controller.availableHubs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: PopupMenuButton<String>(
                tooltip: '选择 USB Hub',
                onSelected: (id) => controller.selectHub(id).catchError((_) {}),
                itemBuilder: (_) => [
                  for (final candidate in controller.availableHubs)
                    PopupMenuItem(
                      value: candidate.id,
                      child: SizedBox(
                        width: 340,
                        child: Row(
                          children: [
                            Icon(
                              candidate.id == hub?.id
                                  ? Icons.check_circle_rounded
                                  : Icons.hub_outlined,
                              color: candidate.id == hub?.id
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: Text(_hubLabel(candidate))),
                          ],
                        ),
                      ),
                    ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer.withValues(alpha: .38),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        hub == null ? '选择 Hub' : '切换 Hub',
                        style: TextStyle(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.expand_more_rounded,
                        color: scheme.primary,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          IconButton(
            onPressed: controller.refresh,
            tooltip: '刷新 USB 协议',
            icon: const Icon(Icons.refresh_rounded),
          ),
          if (hub != null)
            IconButton(
              onPressed: () => _showMappingDialog(context),
              tooltip: '校准端口映射',
              icon: const Icon(Icons.swap_horiz_rounded),
            ),
        ],
      ),
    );
  }

  String _hubLabel(UsbHubSnapshot hub) {
    final vid = hub.vendorId.toRadixString(16).padLeft(4, '0').toUpperCase();
    final pid = hub.productId.toRadixString(16).padLeft(4, '0').toUpperCase();
    return '${hub.name} · VID $vid PID $pid · ${hub.ports.length} 口';
  }

  Future<void> _showMappingDialog(BuildContext context) async {
    final draft = List<int>.from(controller.logicalToHubPort);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setState) => AlertDialog(
          title: const Text('校准端口映射'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(
                4,
                (index) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(child: Text('监测端口 ${index + 1}')),
                      DropdownButton<int>(
                        value: draft[index],
                        items: List.generate(
                          4,
                          (port) => DropdownMenuItem(
                            value: port + 1,
                            child: Text('VL822 物理口 ${port + 1}'),
                          ),
                        ),
                        onChanged: (value) =>
                            setState(() => draft[index] = value!),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: draft.toSet().length != 4
                  ? null
                  : () {
                      controller.setLogicalMapping(draft);
                      Navigator.pop(dialogContext);
                    },
              child: const Text('保存映射'),
            ),
          ],
        ),
      ),
    );
  }
}

class PortStatusTransition extends StatelessWidget {
  const PortStatusTransition({
    super.key,
    required this.settledStatus,
    required this.color,
  });

  final String settledStatus;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      settledStatus,
      style: TextStyle(color: color, fontWeight: FontWeight.w600),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.unit);
  final String label, unit;
  final double value;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: value),
    duration: const Duration(milliseconds: 420),
    curve: Curves.easeOut,
    builder: (_, v, __) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            '${v.toStringAsFixed(2)} $unit',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    ),
  );
}
