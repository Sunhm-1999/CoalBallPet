import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../theme/health_dashboard_tokens.dart';
import '../../../theme/health_detail_tokens.dart';
import '../../../theme/pet_tokens.dart';
import '../../../theme/pet_typography.dart';
import '../../domain/health_trend_models.dart';
import '../health_messages.dart';

typedef HealthTrendSelected = void Function(int index);

/// 详情页的趋势柱状图。
///
/// 只负责画图与选中：Y 轴刻度在右、网格线横向、选中柱用领域主色、其余柱
/// 使用同色低透明度；柱高在数据或周期变化时从基线生长。周/月/年视图支持
/// 点击或横向拖动选柱，值由调用方根据 [onSelected] 更新。
final class HealthTrendChart extends StatelessWidget {
  const HealthTrendChart({
    required this.points,
    required this.period,
    required this.selectedIndex,
    required this.accent,
    required this.messages,
    required this.semanticLabel,
    this.onSelected,
    super.key,
  });

  final List<HealthTrendPoint> points;
  final HealthTrendPeriod period;
  final int? selectedIndex;
  final Color accent;
  final HealthMessages messages;
  final String semanticLabel;
  final HealthTrendSelected? onSelected;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final xAxisHeight =
        HealthTrendChartTokens.xAxisHeight +
        HealthTrendChartTokens.xAxisTextGrowth *
            (textScale - 1).clamp(0.0, 1.5).toDouble();
    final yAxisWidth =
        HealthTrendChartTokens.yAxisWidth +
        HealthTrendChartTokens.yAxisWidthGrowth *
            (textScale - 1).clamp(0.0, 1.0).toDouble();
    final chartHeight =
        HealthTrendChartTokens.plotHeight +
        xAxisHeight +
        HealthTrendChartTokens.knobRowHeight;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      container: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: SizedBox(
        height: chartHeight,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final plotWidth = math.max(0.0, constraints.maxWidth - yAxisWidth);
            Widget chart = TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: reduceMotion ? Duration.zero : PetMotion.slow,
              curve: Curves.easeOutCubic,
              builder: (context, progress, _) {
                return SizedBox.expand(
                  child: CustomPaint(
                    painter: _HealthTrendChartPainter(
                      points: points,
                      period: period,
                      selectedIndex: selectedIndex,
                      accent: accent,
                      progress: progress,
                      messages: messages,
                      textScaler: MediaQuery.textScalerOf(context),
                      textDirection: Directionality.of(context),
                      yAxisWidth: yAxisWidth,
                      xAxisHeight: xAxisHeight,
                    ),
                  ),
                );
              },
            );

            if (onSelected != null && period != HealthTrendPeriod.day) {
              chart = GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) {
                  _selectAt(
                    details.localPosition,
                    plotWidth,
                    allowOutside: false,
                  );
                },
                onHorizontalDragStart: (details) {
                  _selectAt(
                    details.localPosition,
                    plotWidth,
                    allowOutside: true,
                  );
                },
                onHorizontalDragUpdate: (details) {
                  _selectAt(
                    details.localPosition,
                    plotWidth,
                    allowOutside: true,
                  );
                },
                child: chart,
              );
            }
            return chart;
          },
        ),
      ),
    );
  }

  void _selectAt(
    Offset position,
    double plotWidth, {
    required bool allowOutside,
  }) {
    if (plotWidth <= 0 || points.isEmpty) return;
    if (position.dx > plotWidth && !allowOutside) return;
    final ratio = (position.dx / plotWidth).clamp(0.0, 0.999999);
    final index = (ratio * points.length).floor();
    if (index < 0 || index >= points.length) return;
    if (points[index].value == null || index == selectedIndex) return;
    onSelected?.call(index);
  }
}

final class _TrendTick {
  const _TrendTick({
    required this.position,
    required this.emphasized,
    this.primary,
    this.secondary,
  });

  /// 横向位置，0 为绘图区左边缘、1 为右边缘。
  final double position;
  final String? primary;
  final String? secondary;
  final bool emphasized;
}

final class _HealthTrendChartPainter extends CustomPainter {
  const _HealthTrendChartPainter({
    required this.points,
    required this.period,
    required this.selectedIndex,
    required this.accent,
    required this.progress,
    required this.messages,
    required this.textScaler,
    required this.textDirection,
    required this.yAxisWidth,
    required this.xAxisHeight,
  });

  final List<HealthTrendPoint> points;
  final HealthTrendPeriod period;
  final int? selectedIndex;
  final Color accent;
  final double progress;
  final HealthMessages messages;
  final TextScaler textScaler;
  final TextDirection textDirection;
  final double yAxisWidth;
  final double xAxisHeight;

  static const List<double> _niceSteps = <double>[
    1,
    1.5,
    2,
    2.5,
    3,
    4,
    5,
    6,
    8,
    10,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final plotWidth = math.max(0.0, size.width - yAxisWidth);
    const plotHeight = HealthTrendChartTokens.plotHeight;
    const chartTop = HealthTrendChartTokens.plotVerticalPadding;
    const chartBottom = plotHeight - HealthTrendChartTokens.plotVerticalPadding;
    final chartHeight = math.max(0.0, chartBottom - chartTop);
    final axis = _axisScale();
    final maxValue = axis.$1;
    final step = axis.$2;
    final decimals = _decimalsForStep(step);
    final gridPaint = Paint()
      ..color = HealthDashboardColors.border.withValues(
        alpha: HealthTrendChartTokens.gridLineOpacity,
      )
      ..strokeWidth = HealthTrendChartTokens.gridLineWidth;

    for (
      var interval = 0;
      interval <= HealthTrendChartTokens.yAxisIntervals;
      interval++
    ) {
      final ratio = interval / HealthTrendChartTokens.yAxisIntervals;
      final y = chartBottom - ratio * chartHeight;
      canvas.drawLine(Offset(0, y), Offset(plotWidth, y), gridPaint);
      final label = messages.formatTrendAxisValue(
        maxValue * ratio,
        decimals: decimals,
      );
      final painter = _textPainter(
        label,
        PetTypography.micro.copyWith(color: PetColors.textSecondary),
      );
      final top = (y - painter.height / 2)
          .clamp(
            chartTop - painter.height / 2,
            chartBottom - painter.height / 2,
          )
          .toDouble();
      painter.paint(
        canvas,
        Offset(plotWidth + HealthTrendChartTokens.yAxisLabelGap, top),
      );
    }

    final axisPaint = Paint()
      ..color = HealthDashboardColors.border.withValues(
        alpha: HealthTrendChartTokens.axisLineOpacity,
      )
      ..strokeWidth = HealthTrendChartTokens.axisLineWidth;
    canvas.drawLine(
      Offset(plotWidth, chartTop),
      Offset(plotWidth, chartBottom),
      axisPaint,
    );

    if (points.isNotEmpty && progress > 0) {
      final slotWidth = plotWidth / points.length;
      final barWidth = (slotWidth * HealthTrendChartTokens.barWidthRatio)
          .clamp(
            HealthTrendChartTokens.barMinWidth,
            HealthTrendChartTokens.barMaxWidth,
          )
          .toDouble();
      final radius = Radius.circular(
        math.min(HealthTrendChartTokens.barTopRadius, barWidth / 2),
      );
      for (var index = 0; index < points.length; index++) {
        final value = points[index].value;
        if (value == null || value <= 0) continue;
        var barHeight =
            (value / maxValue).clamp(0.0, 1.0).toDouble() *
            chartHeight *
            progress;
        if (barHeight < HealthTrendChartTokens.minBarHeight * progress) {
          barHeight = HealthTrendChartTokens.minBarHeight * progress;
        }
        final left = slotWidth * index + (slotWidth - barWidth) / 2;
        final rect = Rect.fromLTWH(
          left,
          chartBottom - barHeight,
          barWidth,
          barHeight,
        );
        final bar = RRect.fromRectAndCorners(
          rect,
          topLeft: radius,
          topRight: radius,
        );
        canvas.drawRRect(
          bar,
          Paint()
            ..color = selectedIndex == index
                ? accent
                : accent.withValues(
                    alpha: HealthTrendChartTokens.unselectedBarOpacity,
                  ),
        );
      }
    }

    _paintXAxis(canvas: canvas, plotWidth: plotWidth, xAxisTop: plotHeight);

    final knobX = _knobX(plotWidth);
    if (knobX != null) {
      final center = Offset(
        knobX,
        plotHeight + xAxisHeight + HealthTrendChartTokens.knobRowHeight / 2,
      );
      canvas.drawCircle(
        center,
        HealthTrendChartTokens.knobRadius,
        Paint()..color = PetColors.surface,
      );
      canvas.drawCircle(
        center,
        HealthTrendChartTokens.knobRadius,
        Paint()
          ..color = PetColors.surfaceBorder.withValues(
            alpha: HealthTrendChartTokens.knobBorderOpacity,
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = HealthTrendChartTokens.knobBorderWidth,
      );
    }
  }

  double? _knobX(double plotWidth) {
    if (points.isEmpty) return null;
    if (selectedIndex != null &&
        selectedIndex! >= 0 &&
        selectedIndex! < points.length) {
      return (selectedIndex! + 0.5) / points.length * plotWidth;
    }
    return period == HealthTrendPeriod.day ? plotWidth : null;
  }

  (double, double) _axisScale() {
    var maxData = 0.0;
    for (final point in points) {
      final value = point.value;
      if (value != null && value > maxData) maxData = value;
    }
    if (maxData <= 0) {
      return (HealthTrendChartTokens.yAxisIntervals * 0.25, 0.25);
    }
    final rawStep = maxData / HealthTrendChartTokens.yAxisIntervals;
    final magnitude = math
        .pow(10, (math.log(rawStep) / math.ln10).floor())
        .toDouble();
    final normalized = rawStep / magnitude;
    final nice = _niceSteps.firstWhere(
      (candidate) => candidate >= normalized,
      orElse: () => 10,
    );
    final step = nice * magnitude;
    return (step * HealthTrendChartTokens.yAxisIntervals, step);
  }

  int _decimalsForStep(double step) {
    if (step >= 1) return 0;
    final tenths = step * 10;
    if ((tenths - tenths.round()).abs() < 1e-9) return 1;
    final hundredths = step * 100;
    if ((hundredths - hundredths.round()).abs() < 1e-9) return 2;
    return 3;
  }

  void _paintXAxis({
    required Canvas canvas,
    required double plotWidth,
    required double xAxisTop,
  }) {
    final ticks = _buildTicks();
    if (ticks.isEmpty || plotWidth <= 0) return;

    final labelStyle = PetTypography.micro.copyWith(
      color: PetColors.textSecondary,
    );
    final emphasizedStyle = PetTypography.micro.copyWith(color: PetColors.text);
    final hasSecondary = ticks.any((tick) => tick.secondary != null);
    final lineHeight = _textPainter('0', labelStyle).height;
    const lineGap = HealthTrendChartTokens.axisLabelLineGap;
    final blockHeight = hasSecondary ? lineHeight * 2 + lineGap : lineHeight;
    final blockTop = xAxisTop + math.max(0.0, (xAxisHeight - blockHeight) / 2);

    final resolved = <_ResolvedTick>[];
    for (final tick in ticks) {
      final primary = tick.primary == null
          ? null
          : _textPainter(
              tick.primary!,
              tick.emphasized ? emphasizedStyle : labelStyle,
            );
      final secondary = tick.secondary == null
          ? null
          : _textPainter(
              tick.secondary!,
              tick.emphasized ? emphasizedStyle : labelStyle,
            );
      final width = math.max(primary?.width ?? 0, secondary?.width ?? 0);
      final centerX = tick.position * plotWidth;
      final left = (centerX - width / 2)
          .clamp(0.0, math.max(0.0, plotWidth - width))
          .toDouble();
      resolved.add(
        _ResolvedTick(
          tick: tick,
          primary: primary,
          secondary: secondary,
          left: left,
          width: width,
        ),
      );
    }

    final reserved = <Rect>[
      for (final item in resolved)
        if (item.tick.emphasized) item.rect(blockTop, blockHeight),
    ];
    final drawn = <Rect>[...reserved];
    for (final item in resolved) {
      final rect = item.rect(blockTop, blockHeight);
      if (!item.tick.emphasized &&
          drawn.any((other) => other.inflate(1).overlaps(rect))) {
        continue;
      }
      if (item.tick.emphasized) {
        // 选中项优先，仍要避免与更早的选中项（理论上不会）重叠。
        if (drawn
            .where((other) => other != rect)
            .any((other) => other.inflate(0).overlaps(rect))) {
          continue;
        }
      }
      final primary = item.primary;
      final secondary = item.secondary;
      if (primary != null) {
        primary.paint(
          canvas,
          Offset(item.left + (item.width - primary.width) / 2, blockTop),
        );
      }
      if (secondary != null) {
        final top = hasSecondary ? blockTop + lineHeight + lineGap : blockTop;
        secondary.paint(
          canvas,
          Offset(item.left + (item.width - secondary.width) / 2, top),
        );
      }
      if (!item.tick.emphasized) drawn.add(rect);
    }
  }

  List<_TrendTick> _buildTicks() {
    switch (period) {
      case HealthTrendPeriod.day:
        return <_TrendTick>[
          for (final hour in const <int>[0, 6, 12, 18, 24])
            _TrendTick(
              position: hour / 24,
              primary: messages.hourLabel(hour),
              emphasized: false,
            ),
        ];
      case HealthTrendPeriod.week:
        final count = points.length;
        return <_TrendTick>[
          for (var index = 0; index < count; index++)
            _TrendTick(
              position: (index + 0.5) / count,
              primary: index == selectedIndex
                  ? messages.shortMonthDay(points[index].start)
                  : null,
              secondary: messages.weekdayShort(points[index].start),
              emphasized: index == selectedIndex,
            ),
        ];
      case HealthTrendPeriod.month:
        return <_TrendTick>[
          for (var index = 0; index < points.length; index++)
            if (points[index].start.day % 7 == 0)
              _TrendTick(
                position: (index + 0.5) / points.length,
                primary: messages.shortMonthDay(points[index].start),
                emphasized: index == selectedIndex,
              ),
        ];
      case HealthTrendPeriod.year:
        final count = points.length;
        return <_TrendTick>[
          for (var index = 0; index < count; index++)
            _TrendTick(
              position: (index + 0.5) / count,
              primary: '${points[index].start.month}',
              emphasized: index == selectedIndex,
            ),
        ];
    }
  }

  TextPainter _textPainter(String text, TextStyle style) {
    return TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout();
  }

  @override
  bool shouldRepaint(covariant _HealthTrendChartPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.period != period ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.accent != accent ||
        oldDelegate.progress != progress ||
        oldDelegate.messages.language != messages.language ||
        oldDelegate.textScaler != textScaler ||
        oldDelegate.textDirection != textDirection ||
        oldDelegate.yAxisWidth != yAxisWidth ||
        oldDelegate.xAxisHeight != xAxisHeight;
  }
}

final class _ResolvedTick {
  const _ResolvedTick({
    required this.tick,
    required this.primary,
    required this.secondary,
    required this.left,
    required this.width,
  });

  final _TrendTick tick;
  final TextPainter? primary;
  final TextPainter? secondary;
  final double left;
  final double width;

  Rect rect(double top, double height) =>
      Rect.fromLTWH(left, top, width, height);
}
