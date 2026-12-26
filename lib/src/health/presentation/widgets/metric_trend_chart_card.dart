import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import 'health_trend_chart_views.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import 'metric_display.dart';

/// 指标趋势图卡：折线 + 个体基线带 + 异常点标红 + 点选气泡。
///
/// 报告、健康页、分项详情共用：三处的图形口径必须一致，否则同一份数据在
/// 不同页面看起来「不一样」。
class MetricTrendChartCard extends StatefulWidget {
  const MetricTrendChartCard({
    super.key,
    required this.metric,
    required this.rawSeries,
    this.abnormalIndices = const <int>{},
    this.bandLow,
    this.bandHigh,
    this.height = 64,
  });

  final HealthMetric metric;

  /// 原始值序列；null 表示当天没有记录。
  final List<double?> rawSeries;
  final Set<int> abnormalIndices;

  /// 基线带上下沿（原始单位，非归一化）。
  final double? bandLow;
  final double? bandHigh;

  final double height;

  @override
  State<MetricTrendChartCard> createState() => _MetricTrendChartCardState();
}

class _MetricTrendChartCardState extends State<MetricTrendChartCard> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final List<double?> raw = widget.rawSeries;
    final bool hasData = raw.any((double? value) => value != null);
    if (!hasData) {
      final AppLocalizations l10n = AppLocalizations.of(context);
      return SizedBox(
        height: widget.height,
        child: Center(
          child: Text(
            l10n.reportNoData,
            style: const TextStyle(
              fontSize: 12.5,
              color: HealthReportColors.textSecondary,
            ),
          ),
        ),
      );
    }

    final double maxValue = _peak();
    final double? low = widget.bandLow;
    final double? high = widget.bandHigh;
    // 缺记录的日沿用前一个有效值，只为让折线不断裂；异常点仍只按真实值判定。
    final List<double> points = <double>[];
    double carry = 0;
    for (final double? value in raw) {
      if (value != null) carry = value / widget.metric.displayScale;
      points.add((carry / maxValue).clamp(0.0, 1.0));
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return SizedBox(
          height: widget.height,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              TrendLineChart(
                points: points,
                color: widget.metric.color,
                abnormalIndices: widget.abnormalIndices,
                bandLow: low == null
                    ? null
                    : low / widget.metric.displayScale / maxValue,
                bandHigh: high == null
                    ? null
                    : high / widget.metric.displayScale / maxValue,
                height: widget.height,
                selected: _selected,
                onSelected: (int index) => setState(() => _selected = index),
              ),
              if (_selected != null)
                _bubble(constraints.maxWidth, _selected!, raw),
            ],
          ),
        );
      },
    );
  }

  double _peak() {
    double peak = widget.bandHigh ?? 0;
    for (final double? value in widget.rawSeries) {
      if (value == null) continue;
      final double scaled = value / widget.metric.displayScale;
      if (scaled > peak) peak = scaled;
    }
    return peak <= 0 ? 1 : peak;
  }

  Widget _bubble(double width, int index, List<double?> raw) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int last = raw.length - 1;
    final double x = last <= 0 ? 0 : index / last * width;
    final double? value = raw[index];
    final String text = value == null
        ? l10n.reportNoData
        : '${formatMetricValue(value, widget.metric)}'
              ' ${widget.metric.unit(l10n)}';
    return Positioned(
      left: (x - 44).clamp(0.0, math.max(0.0, width - 88)).toDouble(),
      top: 0,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: HealthReportColors.homeInk,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: HealthReportColors.surface,
            ),
          ),
        ),
      ),
    );
  }
}

/// 折线图下方的日期标签（近 7 天）。
class Last7DayLabels extends StatelessWidget {
  const Last7DayLabels({super.key});

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    return Row(
      children: <Widget>[
        for (int i = 6; i >= 0; i--)
          Expanded(
            child: Text(
              '${now.subtract(Duration(days: i)).month}/'
              '${now.subtract(Duration(days: i)).day}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                color: HealthReportColors.textSecondary,
              ),
            ),
          ),
      ],
    );
  }
}

/// 图表卡外壳：白底 + 圆角 + 阴影。
class ChartCardShell extends StatelessWidget {
  const ChartCardShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(HealthReportSpacing.lg),
      decoration: BoxDecoration(
        color: HealthReportColors.homeCard,
        borderRadius: BorderRadius.circular(HealthReportSpacing.radiusLg),
        boxShadow: HealthReportColors.homeCardShadowSoft,
      ),
      child: child,
    );
  }
}
