import 'package:flutter/material.dart';

import '../device/device_controller.dart';
import 'trend_chart.dart';
import 'trend_metric.dart';

class TrendPage extends StatefulWidget {
  const TrendPage({super.key, required this.controller});
  final DeviceController controller;

  @override
  State<TrendPage> createState() => _TrendPageState();
}

class _TrendPageState extends State<TrendPage> {
  int port = 0;
  TrendMetric metric = TrendMetric.voltage;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.controller,
    builder: (_, __) {
      final selectedPort = widget.controller.snapshot?.ports[port];
      final samples = widget.controller.trends[port].samples;
      final stats = TrendStats.from(samples, metric);
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 110),
        children: [
          Row(
            children: [
              Text(
                '实时曲线',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.3,
                ),
              ),
              const Spacer(),
              _LiveBadge(online: widget.controller.isOnline),
            ],
          ),
          const SizedBox(height: 18),
          _PortSelector(
            selected: port,
            controller: widget.controller,
            onSelected: (value) => setState(() => port = value),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _MetricSelector(
                    selected: metric,
                    onSelected: (value) => setState(() => metric = value),
                  ),
                  const SizedBox(height: 18),
                  _MetricSummary(metric: metric, stats: stats),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 270,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      child: TrendChart(
                        key: ValueKey('$port-${metric.name}'),
                        samples: samples,
                        metric: metric,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 5,
              ),
              secondary: Icon(
                selectedPort?.enabled == true
                    ? Icons.power_rounded
                    : Icons.power_off_rounded,
              ),
              title: Text('端口 ${port + 1} 输出'),
              subtitle: Text(selectedPort?.protection == 2 ? '过流锁定' : '低电平开启'),
              value: selectedPort?.enabled ?? false,
              onChanged: widget.controller.operations.port(port) ||
                      widget.controller.otaInProgress ||
                      selectedPort == null
                  ? null
                  : (value) => widget.controller
                        .setPort(port, value)
                        .catchError((_) {}),
            ),
          ),
        ],
      );
    },
  );
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge({required this.online});
  final bool online;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = online ? scheme.primary : scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: .34)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(online ? '在线' : '离线'),
        ],
      ),
    );
  }
}

class _PortSelector extends StatelessWidget {
  const _PortSelector({
    required this.selected,
    required this.controller,
    required this.onSelected,
  });
  final int selected;
  final DeviceController controller;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: List.generate(4, (index) {
        final snapshot = controller.snapshot?.ports[index];
        final active = selected == index;
        final statusColor = snapshot?.protection == 2
            ? scheme.error
            : snapshot?.enabled == true
            ? scheme.primary
            : scheme.onSurfaceVariant;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index == 3 ? 0 : 8),
            child: Material(
              color: active
                  ? scheme.primaryContainer.withValues(alpha: .32)
                  : scheme.surfaceContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: active
                      ? scheme.primary.withValues(alpha: .7)
                      : scheme.outlineVariant,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onSelected(index),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        '${index + 1}',
                        style: TextStyle(
                          fontWeight: active
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _MetricSelector extends StatelessWidget {
  const _MetricSelector({required this.selected, required this.onSelected});
  final TrendMetric selected;
  final ValueChanged<TrendMetric> onSelected;

  @override
  Widget build(BuildContext context) => SegmentedButton<TrendMetric>(
    showSelectedIcon: false,
    expandedInsets: EdgeInsets.zero,
    segments: TrendMetric.values
        .map(
          (item) => ButtonSegment<TrendMetric>(
            value: item,
            label: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(item.unit),
            ),
          ),
        )
        .toList(growable: false),
    selected: {selected},
    onSelectionChanged: (values) => onSelected(values.first),
  );
}

class _MetricSummary extends StatelessWidget {
  const _MetricSummary({required this.metric, required this.stats});
  final TrendMetric metric;
  final TrendStats stats;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        flex: 2,
        child: _Reading(
          label: metric.label,
          value: stats.current,
          unit: metric.unit,
          prominent: true,
        ),
      ),
      Expanded(
        child: _Reading(label: '最低', value: stats.minimum, unit: metric.unit),
      ),
      Expanded(
        child: _Reading(label: '最高', value: stats.maximum, unit: metric.unit),
      ),
    ],
  );
}

class _Reading extends StatelessWidget {
  const _Reading({
    required this.label,
    required this.value,
    required this.unit,
    this.prominent = false,
  });
  final String label;
  final double value;
  final String unit;
  final bool prominent;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelMedium),
      const SizedBox(height: 5),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: value.toStringAsFixed(2)),
              TextSpan(
                text: ' $unit',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          ),
          style:
              (prominent
                      ? Theme.of(context).textTheme.headlineMedium
                      : Theme.of(context).textTheme.titleMedium)
                  ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}
