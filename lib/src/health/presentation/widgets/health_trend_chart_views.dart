import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../theme/health_report_tokens.dart';
import 'health_trend_models.dart';

/// 折线面积图：网格 + 基线带 + 面积 + 折线 + 圆点 + 可选目标线。
class TrendLineChart extends StatelessWidget {
  const TrendLineChart({
    super.key,
    required this.points,
    required this.color,
    this.goal,
    this.height = 64,
    this.selected,
    this.onSelected,
    this.abnormalIndices = const <int>{},
    this.bandLow,
    this.bandHigh,
  });

  final List<double> points;
  final Color color;
  final double? goal;
  final double height;

  /// 当前选中的数据点下标；选中时画竖向定位线。
  final int? selected;

  /// 点击图表时回调最近的数据点下标。
  final ValueChanged<int>? onSelected;

  /// 超出「平时波动」范围的点的下标，画成告警色。
  final Set<int> abnormalIndices;

  /// 个体基线带的上下沿（已归一化到 0~1），让趋势有参照系。
  final double? bandLow;
  final double? bandHigh;

  @override
  Widget build(BuildContext context) {
    final Widget chart = CustomPaint(
      painter: _LinePainter(
        points: points,
        color: color,
        goal: goal,
        selected: selected,
        abnormalIndices: abnormalIndices,
        bandLow: bandLow,
        bandHigh: bandHigh,
      ),
    );
    final ValueChanged<int>? onSelected = this.onSelected;
    if (onSelected == null) {
      return SizedBox(height: height, width: double.infinity, child: chart);
    }
    return SizedBox(
      height: height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (TapDownDetails details) {
              final int last = points.length - 1;
              if (last < 0) return;
              final double stepX = last == 0
                  ? constraints.maxWidth
                  : constraints.maxWidth / last;
              final int index = (details.localPosition.dx / stepX)
                  .round()
                  .clamp(0, last);
              onSelected(index);
            },
            onTap: () {},
            child: chart,
          );
        },
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.points,
    required this.color,
    this.goal,
    this.selected,
    this.abnormalIndices = const <int>{},
    this.bandLow,
    this.bandHigh,
  });

  final List<double> points;
  final Color color;
  final double? goal;
  final int? selected;
  final Set<int> abnormalIndices;
  final double? bandLow;
  final double? bandHigh;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final Paint grid = Paint()
      ..color = HealthReportColors.homeMuted.withValues(alpha: 0.12)
      ..strokeWidth = 1;

    // 三条横向网格。
    for (final double y in <double>[0.1, 0.5, 0.94]) {
      canvas.drawLine(
        Offset(0, size.height * y),
        Offset(size.width, size.height * y),
        grid,
      );
    }

    // 个体基线带：先画在底层，作为「平时范围」的参照。
    final double? bandLow = this.bandLow;
    final double? bandHigh = this.bandHigh;
    if (bandLow != null && bandHigh != null) {
      final double top =
          size.height - 4 - bandHigh.clamp(0.0, 1.0) * (size.height - 12);
      final double bottom =
          size.height - 4 - bandLow.clamp(0.0, 1.0) * (size.height - 12);
      canvas.drawRect(
        Rect.fromLTRB(0, top, size.width, bottom),
        Paint()..color = color.withValues(alpha: 0.08),
      );
    }

    final double stepX = points.length > 1
        ? size.width / (points.length - 1)
        : size.width;
    final List<Offset> dots = <Offset>[
      for (int i = 0; i < points.length; i++)
        Offset(
          stepX * i,
          size.height - 4 - points[i].clamp(0, 1) * (size.height - 12),
        ),
    ];

    // 折线（用平滑二次曲线连接，贴近参考稿）。
    final Path line = Path()..moveTo(dots.first.dx, dots.first.dy);
    for (int i = 1; i < dots.length; i++) {
      final Offset prev = dots[i - 1];
      final Offset cur = dots[i];
      final double midX = (prev.dx + cur.dx) / 2;
      line.cubicTo(midX, prev.dy, midX, cur.dy, cur.dx, cur.dy);
    }

    if (goal != null) {
      final double y = size.height - 4 - goal!.clamp(0, 1) * (size.height - 12);
      final Paint dash = Paint()
        ..color = color.withValues(alpha: 0.55)
        ..strokeWidth = 1.4;
      for (double x = 0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(x + 4, y), dash);
      }
    }

    final Path area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = color.withValues(alpha: 0.10));
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (int i = 0; i < dots.length; i++) {
      final bool abnormal = abnormalIndices.contains(i);
      canvas.drawCircle(
        dots[i],
        abnormal ? 3.2 : 2,
        Paint()..color = abnormal ? HealthReportColors.brandDeep : color,
      );
      if (abnormal) {
        canvas.drawCircle(
          dots[i],
          5.6,
          Paint()
            ..color = HealthReportColors.brandDeep.withValues(alpha: 0.22)
            ..style = PaintingStyle.fill,
        );
      }
    }

    // 选中的点：竖向定位虚线 + 放大圆点。
    final int? selected = this.selected;
    if (selected != null && selected >= 0 && selected < dots.length) {
      final Offset dot = dots[selected];
      final Paint guide = Paint()
        ..color = color.withValues(alpha: 0.45)
        ..strokeWidth = 1;
      for (double y = 0; y < size.height; y += 6) {
        canvas.drawLine(
          Offset(dot.dx, y),
          Offset(dot.dx, math.min(y + 3, size.height)),
          guide,
        );
      }
      canvas.drawCircle(dot, 3.4, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.color != color ||
      oldDelegate.goal != goal ||
      oldDelegate.selected != selected ||
      oldDelegate.abnormalIndices != abnormalIndices ||
      oldDelegate.bandLow != bandLow ||
      oldDelegate.bandHigh != bandHigh;
}

/// 柱状图：网格 + 柱 + 可选目标线。
class TrendBarsChart extends StatelessWidget {
  const TrendBarsChart({
    super.key,
    required this.values,
    required this.color,
    this.goal,
    this.height = 64,
  });

  final List<double> values;
  final Color color;
  final double? goal;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _BarsPainter(values: values, color: color, goal: goal),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  const _BarsPainter({required this.values, required this.color, this.goal});

  final List<double> values;
  final Color color;
  final double? goal;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final Paint grid = Paint()
      ..color = HealthReportColors.homeMuted.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    for (final double y in <double>[0.1, 0.5, 0.94]) {
      canvas.drawLine(
        Offset(0, size.height * y),
        Offset(size.width, size.height * y),
        grid,
      );
    }

    if (goal != null) {
      final double y = size.height - 4 - goal!.clamp(0, 1) * (size.height - 12);
      final Paint dash = Paint()
        ..color = color.withValues(alpha: 0.55)
        ..strokeWidth = 1.4;
      for (double x = 0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(x + 4, y), dash);
      }
    }

    final int count = values.length;
    final double slot = size.width / count;
    final double barWidth = math.min(slot * 0.82, 38);
    for (int i = 0; i < count; i++) {
      final double value = values[i].clamp(0.0, 1.0);
      final double h = 4 + value * (size.height - 10);
      final Rect rect = Rect.fromLTWH(
        slot * i + (slot - barWidth) / 2,
        size.height - h,
        barWidth,
        h,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3)),
        Paint()..color = color.withValues(alpha: 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.color != color ||
      oldDelegate.goal != goal;
}

/// 甜甜圈：两段圆弧 + 中心两行文字。
class TrendDonut extends StatelessWidget {
  const TrendDonut({
    super.key,
    required this.value,
    required this.centerText,
    required this.centerLabel,
    required this.color,
    this.secondaryColor,
    this.size = 72,
  });

  final double value;
  final String centerText;
  final String centerLabel;
  final Color color;
  final Color? secondaryColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          CustomPaint(
            size: Size.square(size),
            painter: _DonutPainter(
              value: value,
              color: color,
              secondaryColor: secondaryColor,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (centerText.isNotEmpty) ...<Widget>[
                Text(
                  centerText,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    color: HealthReportColors.homeInk,
                  ),
                ),
                if (centerLabel.isNotEmpty) const SizedBox(height: 2),
              ],
              if (centerLabel.isNotEmpty)
                Text(
                  centerLabel,
                  style: const TextStyle(
                    fontSize: 9.5,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: HealthReportColors.homeMuted,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.value,
    required this.color,
    this.secondaryColor,
  });

  final double value;
  final Color color;
  final Color? secondaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.width / 2 - 5;
    const double stroke = 8;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = HealthReportColors.homeHairline
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    final double sweep = 2 * math.pi * value.clamp(0, 1);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
    if (secondaryColor != null && value < 1) {
      canvas.drawArc(
        rect,
        -math.pi / 2 + sweep,
        2 * math.pi * (1 - value),
        false,
        Paint()
          ..color = secondaryColor!
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_DonutPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.color != color ||
      oldDelegate.secondaryColor != secondaryColor;
}

/// 进度条（粮仓余量 / 厌食预警）。
class TrendTankBar extends StatelessWidget {
  const TrendTankBar({
    super.key,
    required this.value,
    required this.color,
    this.mark,
    this.height = 16,
  });

  final double value;
  final Color color;
  final double? mark;
  final double height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        return SizedBox(
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Container(
                decoration: BoxDecoration(
                  color: HealthReportColors.roomCanvas,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Container(
                width: width * value.clamp(0, 1),
                height: height,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              if (mark != null)
                Positioned(
                  left: width * mark!.clamp(0, 1) - 1,
                  top: -3,
                  child: Container(
                    width: 2,
                    height: height + 6,
                    color: HealthReportColors.danger.withValues(alpha: 0.7),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 堆叠条（多宠占比）。
class TrendStackBar extends StatelessWidget {
  const TrendStackBar({super.key, required this.segments, this.height = 12});

  final List<TrendSegment> segments;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: height,
        child: Row(
          children: <Widget>[
            for (final TrendSegment seg in segments)
              Expanded(
                flex: (seg.ratio * 1000).round(),
                child: ColoredBox(color: seg.color),
              ),
          ],
        ),
      ),
    );
  }
}
