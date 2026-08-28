import 'package:flutter/material.dart';
import '../device/device_controller.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.controller});
  final DeviceController controller;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (_, __) {
      final ports = controller.snapshot?.ports;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 112),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('当前设备', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 10),
                  _InfoRow('连接状态', controller.isOnline ? '在线' : '离线'),
                  _InfoRow('局域网地址', controller.host ?? '未连接'),
                  _InfoRow('Wi-Fi', controller.ssid ?? '--'),
                  _InfoRow(
                    '信号强度',
                    controller.rssiDbm == null
                        ? '--'
                        : '${controller.rssiDbm} dBm',
                  ),
                  _InfoRow(
                    'TCP 延迟',
                    controller.latencyMs == null
                        ? '--'
                        : '${controller.latencyMs} ms',
                  ),
                  _InfoRow('固件版本', controller.firmwareVersion ?? '--'),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: controller.isOnline &&
                              !controller.operations.restart &&
                              !controller.otaInProgress
                          ? () => controller.restartDevice().catchError((_) {})
                          : null,
                      icon: const Icon(Icons.restart_alt_rounded),
                      label: Text(
                        controller.operations.restart ? '正在重启' : '重启 ESP32',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.lightbulb_outline_rounded),
              title: const Text('端口指示灯'),
              subtitle: const Text('关闭后四个硬件指示灯保持熄灭，不影响 USB 供电与保护'),
              value: controller.ledDisplayEnabled,
              onChanged:
                  controller.operations.led ||
                      controller.otaInProgress ||
                      !controller.isOnline ||
                      !controller.ledConfigLoaded
                  ? null
                  : (value) => controller
                        .setLedDisplayEnabled(value)
                        .catchError((_) {}),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('端口输出控制', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  ...List.generate(
                    4,
                    (index) => SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('端口 ${index + 1}'),
                      subtitle: Text(
                        ports?[index].fault != 0
                            ? '故障锁定，需先恢复'
                            : '低电平开启 · 高电平关闭',
                      ),
                      value: ports?[index].enabled ?? true,
                      onChanged: controller.operations.port(index) ||
                              controller.otaInProgress
                          ? null
                          : (value) => controller
                                .setPort(index, value)
                                .catchError((_) {}),
                    ),
                  ),
                  const Divider(),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: controller.operations.anyPort ||
                                  controller.otaInProgress
                              ? null
                              : () =>
                                    controller.setAll(false).catchError((_) {}),
                          icon: const Icon(Icons.power_off),
                          label: const Text('全部关闭'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: controller.operations.anyPort ||
                                  controller.otaInProgress
                              ? null
                              : () =>
                                    controller.setAll(true).catchError((_) {}),
                          icon: const Icon(Icons.power),
                          label: const Text('全部开启'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('过流保护', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 14),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(
                        value: 0,
                        icon: Icon(Icons.lock_clock_outlined),
                        label: Text('锁定等待恢复'),
                      ),
                      ButtonSegment(
                        value: 1,
                        icon: Icon(Icons.restart_alt),
                        label: Text('自动恢复'),
                      ),
                    ],
                    selected: {controller.protectionMode},
                    onSelectionChanged: controller.operations.protection ||
                            controller.otaInProgress
                        ? null
                        : (value) => controller
                              .setProtectionMode(value.first)
                              .catchError((_) {}),
                  ),
                  const SizedBox(height: 18),
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.electric_bolt),
                    title: Text('硬件限流阈值'),
                    subtitle: Text('过流后立即关闭对应 OUTx_EN'),
                    trailing: Text('1.00 A'),
                  ),
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.update),
                    title: Text('遥测刷新周期'),
                    trailing: Text('1 秒'),
                  ),
                ],
              ),
            ),
          ),
          if (controller.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                controller.error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      );
    },
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(
          flex: 4,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(
          flex: 6,
          child: Text(value),
        ),
      ],
    ),
  );
}
