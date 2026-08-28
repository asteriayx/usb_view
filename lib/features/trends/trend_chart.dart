import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'trend_buffer.dart';
import 'trend_metric.dart';

class TrendChart extends StatelessWidget {
  const TrendChart({super.key, required this.samples, required this.metric});

  final List<TrendSample> samples;
  final TrendMetric metric;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: .7)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: .45),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text('LIVE', style: Theme.of(context).textTheme.labelSmall),
                const Spacer(),
                Text(
                  metric.unit,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: samples.length < 2
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.monitor_heart_outlined,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '等待实时数据',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    )
                  : CustomPaint(
                      painter: TrendChartPainter(
                        samples: samples,
                        metric: metric,
                        scheme: scheme,
                      ),
                      child: const SizedBox.expand(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class TrendChartPainter extends CustomPainter {
  TrendChartPainter({
    required this.samples,
    required this.metric,
    required this.scheme,
  });

  final List<TrendSample> samples;
  final TrendMetric metric;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    const axisWidth = 42.0;
    const bottomHeight = 17.0;
    final plot = Rect.fromLTWH(
      axisWidth,
      2,
      math.max(0, size.width - axisWidth - 3),
      math.max(0, size.height - bottomHeight - 2),
    );
    if (plot.width <= 0 || plot.height <= 0) return;

    final values = samples.map(metric.valueOf).toList(growable: false);
    final rawMin = values.reduce(math.min);
    final rawMax = values.reduce(math.max);
    final spread = rawMax - rawMin;
    final minimumPadding = metric == TrendMetric.voltage ? .05 : .01;
    final padding = math.max(spread * .12, minimumPadding);
    final lower = math.max(0, rawMin - padding);
    final upper = math.max(lower + minimumPadding * 2, rawMax + padding);

    final gridPaint = Paint()
      ..color = scheme.outlineVariant.withValues(alpha: .36)
      ..strokeWidth = 1;
    for (var row = 0; row <= 4; row++) {
      final y = plot.top + plot.height * row / 4;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
      final value = upper - (upper - lower) * row / 4;
      _drawText(
        canvas,
        value.toStringAsFixed(2),
        Offset(0, y - 7),
        scheme.onSurfaceVariant.withValues(alpha: .8),
        10,
      );
    }
    for (var column = 0; column <= 4; column++) {
      final x = plot.left + plot.width * column / 4;
      canvas.drawLine(Offset(x, plot.top), Offset(x, plot.bottom), gridPaint);
    }

    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = plot.left + plot.width * i / (values.length - 1);
      final ratio = (values[i] - lower) / (upper - lower);
      final y = plot.bottom - ratio.clamp(0.0, 1.0) * plot.height;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }

    final glow = Paint()
      ..color = scheme.primary.withValues(alpha: .18)
      ..strokeWidth = 8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, glow);
    canvas.drawPath(
      path,
      Paint()
        ..color = scheme.primary
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final lastX = plot.right;
    final lastRatio = (values.last - lower) / (upper - lower);
    final lastY = plot.bottom - lastRatio.clamp(0.0, 1.0) * plot.height;
    canvas.drawCircle(Offset(lastX, lastY), 4, Paint()..color = scheme.surface);
    canvas.drawCircle(
      Offset(lastX, lastY),
      2.5,
      Paint()..color = scheme.primary,
    );

    _drawText(
      canvas,
      '较早',
      Offset(plot.left, plot.bottom + 4),
      scheme.onSurfaceVariant,
      10,
    );
    _drawText(
      canvas,
      '现在',
      Offset(plot.right - 22, plot.bottom + 4),
      scheme.onSurfaceVariant,
      10,
    );
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset,
    Color color,
    double size,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: size),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant TrendChartPainter oldDelegate) =>
      oldDelegate.samples != samples ||
      oldDelegate.metric != metric ||
      oldDelegate.scheme != scheme;
}
