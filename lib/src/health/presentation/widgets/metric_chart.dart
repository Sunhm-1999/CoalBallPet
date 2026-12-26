import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import 'metric_display.dart';

/// 指标趋势图：折线 / 柱状 + 网格 + 个体基线带 + 标准线 + 异常点 + Y 轴刻度。
///
/// 设计参考：
/// - 华为运动健康的「Y 轴刻度 + 目标值」，让用户看得出「超没超」；
/// - Apple 健康摘要的「近期与长期对比」，所以图下还有一行周对比。
class MetricChart extends StatefulWidget {
  const MetricChart({
    super.key,
    required this.metric,
    required this.values,
    this.abnormalIndices = const <int>{},
    this.bandLow,
    this.bandHigh,
    this.target,
    this.targetHigh,
    this.height = 104,
    this.barMode = false,
    this.axisMin,
    this.showAxis = true,
    this.autoSelectToday = true,
  });

  final HealthMetric metric;

  /// 原始值序列；null 表示当天没有记录。
  final List<double?> values;

  /// 低于基线的异常点下标（只标「比平时少」，不标偏多）。
  final Set<int> abnormalIndices;

  /// 个体基线带上下沿（原始值）。
  final double? bandLow;
  final double? bandHigh;

  /// 健康区间下限（原始值），画成虚线。
  final double? target;

  /// 健康区间上限（原始值）；双向指标才传，和下限一样画虚线。
  final double? targetHigh;

  final double height;

  /// 离散计数类指标用柱状，连续量用折线。
  final bool barMode;

  /// Y 轴下界（原始值）。体温、体重这类窄区间指标必须给，否则 0 基线会把
  /// 曲线压成一条贴边的直线；为 null 时按 0 起画。
  final double? axisMin;

  /// 是否显示左侧 Y 轴；摘要卡里的迷你图可以关掉，只留目标线和数据。
  final bool showAxis;

  /// 是否默认选中今天；卡片默认 true，详情页摘要图可以关掉。
  final bool autoSelectToday;

  @override
  State<MetricChart> createState() => _MetricChartState();
}

class _MetricChartState extends State<MetricChart> {
  int? _selected;

  @override
  void initState() {
    super.initState();
    // 默认选中今天（序列最后一天），用户不用自己点；详情图可关掉。
    _selected = widget.autoSelectToday ? _todayIndex(widget.values) : null;
  }

  @override
  void didUpdateWidget(covariant MetricChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 切跨度 / 切指标 / 新数据进来后重新选中今天，避免旧下标越界。
    if (oldWidget.metric != widget.metric ||
        !listEquals(oldWidget.values, widget.values)) {
      _selected = widget.autoSelectToday ? _todayIndex(widget.values) : null;
    }
  }

  static int? _todayIndex(List<double?> values) =>
      values.isEmpty ? null : values.length - 1;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<double?> raw = widget.values;
    final bool hasData = raw.any((double? v) => v != null);
    if (!hasData) {
      return SizedBox(
        height: widget.height,
        child: Center(
          child: Text(
            l10n.reportNoData,
            style: const TextStyle(
              fontSize: 12,
              color: HealthReportColors.homeMuted,
            ),
          ),
        ),
      );
    }

    final double minValue = (widget.axisMin ?? 0) / widget.metric.displayScale;
    final double maxValue = _axisMax(minValue);
    final double midValue = (maxValue + minValue) / 2;

    return SizedBox(
      height: widget.height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (widget.showAxis) ...<Widget>[
            // Y 轴刻度放左侧（通用阅读习惯）；右侧留给图本身和点选气泡。
            SizedBox(
              width: 34,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _axisText(maxValue),
                    _axisText(midValue),
                    _axisText(minValue),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      // 点图表只选中当天，不触发外层卡片跳转；onTap 参与手势竞技场。
                      onTap: () {},
                      onTapDown: (TapDownDetails details) => _select(
                        details.localPosition.dx,
                        constraints.maxWidth,
                      ),
                      child: CustomPaint(
                        painter: _MetricPainter(
                          values: raw,
                          scale: widget.metric.displayScale,
                          minValue: minValue,
                          maxValue: maxValue,
                          color: widget.metric.color,
                          abnormalIndices: widget.abnormalIndices,
                          bandLow: widget.bandLow,
                          bandHigh: widget.bandHigh,
                          target: widget.target,
                          targetHigh: widget.targetHigh,
                          barMode: widget.barMode,
                          selected: _selected,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                    if (_selected != null)
                      _bubble(constraints.maxWidth, _selected!, raw, l10n),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Y 轴上界：数据、基线带、标准线取最大，再留余量。
  ///
  /// 有下界时（体温/体重）按「下界 + 跨度」算，不能把峰值直接乘 1.15
  /// ——38.9 × 1.15 会让体温曲线贴在最上面。
  double _axisMax(double minValue) {
    // 有下界时只看数据本身：体重参考「10–14kg」而实测 3kg，把参考并进
    // 窗口会把曲线重新压成一条贴底的直线，参考值放在卡片头部说明就够了。
    double peak = widget.axisMin == null
        ? math.max(
            widget.bandHigh ?? 0,
            math.max(widget.target ?? 0, widget.targetHigh ?? 0),
          )
        : math.max(minValue, widget.targetHigh ?? 0);
    for (final double? value in widget.values) {
      if (value != null && value > peak) peak = value;
    }
    final double scaled = peak / widget.metric.displayScale;
    if (scaled <= 0) return minValue <= 0 ? 1 : minValue + 1;
    if (widget.axisMin == null) return scaled * 1.15;
    final double span = math.max((scaled - minValue) * 1.25, 0.4);
    return minValue + span;
  }

  Widget _axisText(double value) => Text(
    compactNumber(value),
    textAlign: TextAlign.left,
    style: const TextStyle(
      fontSize: 9.5,
      color: HealthReportColors.textSecondary,
    ),
  );

  void _select(double dx, double width) {
    final int last = widget.values.length - 1;
    if (last < 0) return;
    final double step = last == 0 ? width : width / last;
    final int index = (dx / step).round().clamp(0, last);
    setState(() => _selected = index);
  }

  Widget _bubble(
    double width,
    int index,
    List<double?> raw,
    AppLocalizations l10n,
  ) {
    final int last = raw.length - 1;
    final double x = last <= 0 ? 0 : index / last * width;
    final double? value = raw[index];
    final String text = value == null
        ? l10n.reportNoData
        : '${formatMetricValue(value, widget.metric)}'
              ' ${widget.metric.unit(l10n)}';
    return Positioned(
      left: (x - 40).clamp(0.0, math.max(0.0, width - 80)).toDouble(),
      top: -2,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: HealthReportColors.homeInk,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: HealthReportColors.surface,
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricPainter extends CustomPainter {
  const _MetricPainter({
    required this.values,
    required this.scale,
    required this.minValue,
    required this.maxValue,
    required this.color,
    required this.abnormalIndices,
    required this.bandLow,
    required this.bandHigh,
    required this.target,
    required this.targetHigh,
    required this.barMode,
    required this.selected,
  });

  final List<double?> values;
  final double scale;
  final double minValue;
  final double maxValue;
  final Color color;
  final Set<int> abnormalIndices;
  final double? bandLow;
  final double? bandHigh;
  final double? target;
  final double? targetHigh;
  final bool barMode;
  final int? selected;

  static const double _padTop = 6;
  static const double _padBottom = 6;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final double h = size.height - _padTop - _padBottom;
    final double span = maxValue - minValue;
    double y(double value) =>
        _padTop +
        h -
        ((value - minValue) / (span <= 0 ? 1 : span)).clamp(0.0, 1.0) * h;

    // 网格：0 / 50% / 100%
    final Paint grid = Paint()
      ..color = HealthReportColors.homeMuted.withValues(alpha: 0.14)
      ..strokeWidth = 1;
    for (final double fraction in <double>[0, 0.5, 1]) {
      final double gy = _padTop + h * fraction;
      canvas.drawLine(Offset(0, gy), Offset(size.width, gy), grid);
    }

    // 个体基线带
    final double? low = _normalized(bandLow);
    final double? high = _normalized(bandHigh);
    if (low != null &&
        high != null &&
        high > low &&
        low < maxValue &&
        high > minValue) {
      canvas.drawRect(
        Rect.fromLTRB(0, y(high), size.width, y(low)),
        Paint()..color = color.withValues(alpha: 0.10),
      );
    }

    // 标准线：虚线 + 左侧小标签
    for (final double? targetValue in <double?>[
      _normalized(target),
      _normalized(targetHigh),
    ]) {
      if (targetValue == null ||
          targetValue < minValue ||
          targetValue > maxValue) {
        continue;
      }
      final Paint dash = Paint()
        ..color = HealthReportColors.homeInk.withValues(alpha: 0.45)
        ..strokeWidth = 1.4;
      final double ty = y(targetValue);
      for (double x = 0; x < size.width; x += 9) {
        canvas.drawLine(
          Offset(x, ty),
          Offset(math.min(x + 5, size.width), ty),
          dash,
        );
      }
    }

    final double stepX = values.length > 1
        ? size.width / (values.length - 1)
        : size.width;

    if (barMode) {
      final double barWidth = math.max(3, (size.width / values.length) * 0.46);
      for (int i = 0; i < values.length; i++) {
        final double? value = values[i];
        if (value == null) continue;
        final double cx = values.length > 1 ? stepX * i : size.width / 2;
        final double top = y(value / scale);
        final bool abnormal = abnormalIndices.contains(i);
        final double bottom = y(0);
        final Paint paint = Paint()
          ..color = abnormal
              ? HealthReportColors.brandDeep
              : color.withValues(alpha: i == values.length - 1 ? 1 : 0.55);
        if (value == 0) {
          // 0 是真实记录，不是缺测：画一条贴底短杠，别让它消失。
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(
                cx - barWidth / 2,
                bottom - 2.5,
                cx + barWidth / 2,
                bottom,
              ),
              const Radius.circular(2),
            ),
            paint,
          );
          continue;
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(cx - barWidth / 2, top, cx + barWidth / 2, bottom),
            const Radius.circular(3),
          ),
          paint,
        );
      }
      return;
    }

    // 折线：缺测的日子断开，不沿用前值、不补 0。
    final List<Offset?> dots = <Offset?>[
      for (int i = 0; i < values.length; i++)
        values[i] == null ? null : Offset(stepX * i, y(values[i]! / scale)),
    ];
    if (dots.every((Offset? point) => point == null)) return;

    final Path line = Path();
    Offset? previous;
    for (int i = 0; i < dots.length; i++) {
      final Offset? cur = dots[i];
      if (cur == null) {
        previous = null;
        continue;
      }
      if (previous == null) {
        line.moveTo(cur.dx, cur.dy);
      } else {
        final double midX = (previous.dx + cur.dx) / 2;
        line.cubicTo(midX, previous.dy, midX, cur.dy, cur.dx, cur.dy);
      }
      previous = cur;
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round,
    );

    for (int i = 0; i < dots.length; i++) {
      final Offset? dot = dots[i];
      if (dot == null) continue;
      final bool abnormal = abnormalIndices.contains(i);
      if (abnormal) {
        canvas.drawCircle(
          dot,
          5.4,
          Paint()..color = HealthReportColors.brandDeep.withValues(alpha: 0.20),
        );
      }
      canvas.drawCircle(
        dot,
        abnormal ? 3 : 1.9,
        Paint()..color = abnormal ? HealthReportColors.brandDeep : color,
      );
    }

    final int? index = selected;
    if (index != null && index >= 0 && index < dots.length) {
      final Offset? dot = dots[index];
      if (dot == null) return;
      final Paint guide = Paint()
        ..color = color.withValues(alpha: 0.4)
        ..strokeWidth = 1;
      for (double gy = 0; gy < size.height; gy += 6) {
        canvas.drawLine(
          Offset(dot.dx, gy),
          Offset(dot.dx, math.min(gy + 3, size.height)),
          guide,
        );
      }
      canvas.drawCircle(dot, 3.6, Paint()..color = color);
    }
  }

  double? _normalized(double? value) => value == null ? null : value / scale;

  @override
  bool shouldRepaint(_MetricPainter old) =>
      old.values != values ||
      old.minValue != minValue ||
      old.maxValue != maxValue ||
      old.abnormalIndices != abnormalIndices ||
      old.bandLow != bandLow ||
      old.bandHigh != bandHigh ||
      old.target != target ||
      old.targetHigh != targetHigh ||
      old.barMode != barMode ||
      old.selected != selected;
}

/// Y 轴与图表里的紧凑数字：12345 → 1.2万；1234 → 1.2k；12.6 → 13。
String compactNumber(double value) {
  if (value >= 10000) {
    final double wan = value / 10000;
    return wan >= 10 ? '${wan.round()}万' : '${wan.toStringAsFixed(1)}万';
  }
  if (value >= 1000) {
    final double k = value / 1000;
    return k >= 10 ? '${k.round()}k' : '${k.toStringAsFixed(1)}k';
  }
  if (value == value.roundToDouble()) return value.round().toString();
  return value.toStringAsFixed(value < 10 ? 1 : 0);
}

/// 近 7 天的日期标签，与图表的绘图区左右对齐（右侧留出 Y 轴宽度）。
class Last7DayLabels extends StatelessWidget {
  const Last7DayLabels({super.key, this.compact = false});

  /// 无 Y 轴的迷你图里去掉左侧轴留白。
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final DateTime today = DateTime.now();
    return Padding(
      padding: EdgeInsets.only(left: compact ? 0 : 38),
      child: Row(
        children: <Widget>[
          for (int i = 6; i >= 0; i--)
            Expanded(
              child: Text(
                _weekday(l10n, today.subtract(Duration(days: i)).weekday),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 9.5,
                  color: HealthReportColors.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 最近 7 天按星期显示：一 / 二 / … / 日。
  static String _weekday(AppLocalizations l10n, int weekday) =>
      switch (weekday) {
        DateTime.monday => l10n.weekdayMonShort,
        DateTime.tuesday => l10n.weekdayTueShort,
        DateTime.wednesday => l10n.weekdayWedShort,
        DateTime.thursday => l10n.weekdayThuShort,
        DateTime.friday => l10n.weekdayFriShort,
        DateTime.saturday => l10n.weekdaySatShort,
        _ => l10n.weekdaySunShort,
      };
}
