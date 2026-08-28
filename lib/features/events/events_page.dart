import 'package:flutter/material.dart';
import '../device/device_controller.dart';
import 'event_record.dart';

class EventsPage extends StatefulWidget {
  const EventsPage({super.key, required this.controller});
  final DeviceController controller;
  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  DeviceEventType? filter;
  bool clearing = false;
  Future<void> _setFilter(DeviceEventType? value) async {
    setState(() => filter = value);
    await widget.controller.refreshEvents(type: value);
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('清空全部事件？'),
        content: const Text('将清除本机保存的所有 ESP32 事件记录，且无法恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('确认清空'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => clearing = true);
    try {
      await widget.controller.clearAllEvents();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('全部事件记录已清除')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('清除失败：$error')));
    } finally {
      if (mounted) setState(() => clearing = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.controller,
    builder: (_, __) {
      final events = widget.controller.events;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 110),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '事件记录',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              IconButton.filledTonal(
                tooltip: '清空全部事件',
                onPressed: clearing || events.isEmpty ? null : _confirmClearAll,
                icon: clearing
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete_sweep_outlined),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('全部'),
                selected: filter == null,
                onSelected: (_) => _setFilter(null),
              ),
              ChoiceChip(
                label: const Text('告警'),
                selected: filter == DeviceEventType.alert,
                onSelected: (_) => _setFilter(DeviceEventType.alert),
              ),
              ChoiceChip(
                label: const Text('控制'),
                selected: filter == DeviceEventType.control,
                onSelected: (_) => _setFilter(DeviceEventType.control),
              ),
              ChoiceChip(
                label: const Text('连接'),
                selected: filter == DeviceEventType.connection,
                onSelected: (_) => _setFilter(DeviceEventType.connection),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (events.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: Text('暂无事件')),
              ),
            ),
          ...events.map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  leading: CircleAvatar(child: Icon(_icon(e))),
                  title: Text(e.title),
                  subtitle: e.detail == null ? null : Text(e.detail!),
                  trailing: Text(
                    _time(e.occurredAt),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
  IconData _icon(DeviceEventRecord e) => switch (e.type) {
    DeviceEventType.alert => Icons.warning_amber_rounded,
    DeviceEventType.control => Icons.power_settings_new_rounded,
    DeviceEventType.connection => Icons.wifi_rounded,
    DeviceEventType.sensor => Icons.sensors_off_rounded,
    DeviceEventType.protection => Icons.shield_outlined,
  };
  String _time(DateTime t) =>
      '${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}
