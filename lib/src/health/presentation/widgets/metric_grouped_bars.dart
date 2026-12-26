import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../theme/health_report_tokens.dart';

/// 分组柱状趋势：前段灰色、后段淡绿，顶部贴两组平均值。
///
/// 只用于「趋势」签：半年 = 21 周灰 + 5 周绿；全年 = 9 个月灰 + 3 个月绿。
/// 无 Y 轴、不补 0；柱下标签可选。
class MetricGroupedBars extends StatelessWidget {
  const MetricGroupedBars({
    super.key,
    required this.values,
    required this.greenFrom,
    this.oldLabel,
    this.oldValue,
    this.newLabel,
    this.newValue,
    this.bottomLabels,
    this.target,
    this.height = 112,
  });

  final List<double?> values;

  /// 从该下标开始用绿色；之前的柱子用灰色。
  final int greenFrom;

  final String? oldLabel;
  final String? oldValue;
  final String? newLabel;
  final String? newValue;
  final List<String>? bottomLabels;
  final double? target;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        if (oldLabel != null || newLabel != null) ...<Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: _GroupLabel(
                  label: oldLabel,
                  value: oldValue,
                  color: HealthReportColors.textSecondary,
                  dotColor: HealthReportColors.textSecondary.withValues(
                    alpha: 0.25,
                  ),
                  alignment: CrossAxisAlignment.start,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _GroupLabel(
                  label: newLabel,
                  value: newValue,
                  color: HealthReportColors.homeInk,
                  dotColor: HealthReportColors.success.withValues(alpha: 0.52),
                  alignment: CrossAxisAlignment.end,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        SizedBox(
          height: height,
          child: CustomPaint(
            painter: _GroupedBarsPainter(
              values: values,
              greenFrom: greenFrom,
              target: target,
              green: HealthReportColors.success.withValues(alpha: 0.52),
              grey: HealthReportColors.textSecondary.withValues(alpha: 0.24),
              targetColor: HealthReportColors.homeInk.withValues(alpha: 0.45),
              baselineColor: HealthReportColors.homeHairline,
            ),
            child: const SizedBox.expand(),
          ),
        ),
        if (bottomLabels != null) ...<Widget>[
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              for (final String label in bottomLabels!)
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 8.5,
                      height: 1.2,
                      color: HealthReportColors.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel({
    required this.label,
    required this.value,
    required this.color,
    required this.dotColor,
    required this.alignment,
  });

  final String? label;
  final String? value;
  final Color color;
  final Color dotColor;
  final CrossAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final String? text = label;
    if (text == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: alignment,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9.5,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
        if (value != null) ...<Widget>[
          const SizedBox(height: 2),
          Text(
            value!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              height: 1.2,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ],
    );
  }
}

class _GroupedBarsPainter extends CustomPainter {
  const _GroupedBarsPainter({
    required this.values,
    required this.greenFrom,
    required this.target,
    required this.green,
    required this.grey,
    required this.targetColor,
    required this.baselineColor,
  });

  final List<double?> values;
  final int greenFrom;
  final double? target;
  final Color green;
  final Color grey;
  final Color targetColor;
  final Color baselineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) return;
    final double maxValue = <double>[
      ...values.whereType<double>(),
      ?target,
    ].fold(0.0, math.max);
    if (maxValue <= 0) return;

    final double slot = size.width / values.length;
    final double barWidth = math.max(2, slot * 0.55);
    final double bottom = size.height - 1;

    canvas.drawLine(
      Offset(0, bottom),
      Offset(size.width, bottom),
      Paint()
        ..color = baselineColor
        ..strokeWidth = 1,
    );

    for (int i = 0; i < values.length; i++) {
      final double? value = values[i];
      if (value == null) continue;
      final double cx = slot * (i + 0.5);
      final double barHeight =
          (value / maxValue).clamp(0.0, 1.0) * (size.height - 4);
      final Color color = i >= greenFrom ? green : grey;
      final double left = cx - barWidth / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(left, bottom - barHeight, left + barWidth, bottom),
          const Radius.circular(3.5),
        ),
        Paint()..color = color,
      );
    }

    final double? targetValue = target;
    if (targetValue == null || targetValue <= 0) return;
    final double targetY =
        bottom - (targetValue / maxValue).clamp(0.0, 1.0) * (size.height - 4);
    final Paint dash = Paint()
      ..color = targetColor
      ..strokeWidth = 1.4;
    for (double x = 0; x < size.width; x += 9) {
      canvas.drawLine(
        Offset(x, targetY),
        Offset(math.min(x + 5, size.width), targetY),
        dash,
      );
    }
  }

  @override
  bool shouldRepaint(_GroupedBarsPainter old) =>
      old.values != values ||
      old.greenFrom != greenFrom ||
      old.target != target ||
      old.green != green ||
      old.grey != grey ||
      old.targetColor != targetColor ||
      old.baselineColor != baselineColor;
}
