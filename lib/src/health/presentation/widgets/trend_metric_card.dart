import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/metric_baseline.dart';
import '../../domain/entities/metric_status.dart';
import '../../domain/entities/metric_trend.dart';
import '../../domain/services/metric_status_evaluator.dart';
import 'metric_chart.dart';
import 'metric_display.dart';
import 'metric_card_header.dart';

/// 单个指标的趋势卡。
///
/// 回答四个问题：现在多少 → 健康区间多少 → 当前状态（正常/明显提升/偏低…）
/// → 和平时、和上周比怎么样。状态只给方向词，不下诊断。
class TrendMetricCard extends StatelessWidget {
  const TrendMetricCard({
    super.key,
    required this.trend,
    this.standard,
    this.onTap,
    this.petName,
  });

  final MetricTrend trend;
  final String? petName;

  /// 品种同龄健康区间；没有区间的指标传 null。
  final MetricStandard? standard;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final HealthMetric metric = trend.metric;
    final double? average = trend.last7Average;
    final String pet = (petName ?? '').trim().isEmpty
        ? l10n.healthTrendPetFallback
        : petName!.trim();
    final MetricStatusResult status = const MetricStatusEvaluator().evaluate(
      metric: metric,
      series: trend.series,
      standard: standard,
      baseline: trend.baseline,
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: HealthReportColors.homeCard,
          borderRadius: BorderRadius.circular(HealthReportSpacing.radiusLg),
          border: Border.all(color: HealthReportColors.homeHairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            MetricCardHeader(metric: metric, status: status),
            const SizedBox(height: 6),
            Text(
              average == null
                  ? l10n.healthTrendLast7Empty(pet, metric.label(l10n))
                  : l10n.healthTrendLast7Avg(
                      pet,
                      metric.label(l10n),
                      formatMetricValue(average, metric),
                      metric.unit(l10n),
                    ),
              style: const TextStyle(
                fontSize: 13,
                height: 1.45,
                fontWeight: FontWeight.w600,
                color: HealthReportColors.homeInk,
              ),
            ),
            const SizedBox(height: 8),
            // 图表轴 / 日期 / 图例是固定几何的小字，允许放大到 1.4 倍；
            // 再大就会把 Y 轴挤出画布（200% 字号实测溢出 24px）。
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  MetricChart(
                    metric: metric,
                    values: trend.series,
                    // 红点 = 低于健康区间下限，不是「低于平时」。
                    abnormalIndices: _belowRange(trend, standard),
                    target: standard?.min,
                    // 卡片只画一条健康指标线：取下限，不再画上限第二条虚线。
                    targetHigh: null,
                    barMode: _isCountMetric(metric),
                    axisMin: axisFloorFor(metric, trend.series),
                  ),
                  const SizedBox(height: 4),
                  const Last7DayLabels(),
                  const SizedBox(height: 6),
                  _ChartLegend(metric: metric, standard: standard),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 低于健康区间下限的点；高于上限暂不标红。
  static Set<int> _belowRange(MetricTrend trend, MetricStandard? standard) {
    if (standard == null) return const <int>{};
    final Set<int> result = <int>{};
    for (int i = 0; i < trend.series.length; i++) {
      final double? value = trend.series[i];
      if (value != null && value < standard.min) result.add(i);
    }
    return result;
  }

  /// 次数类指标用柱状图，连续量用折线。
  static bool _isCountMetric(HealthMetric metric) =>
      metric == HealthMetric.meals ||
      metric == HealthMetric.waterCount ||
      metric == HealthMetric.nightAwakeCount ||
      metric == HealthMetric.litterCount ||
      metric == HealthMetric.urineClumps ||
      metric == HealthMetric.stoolCount;
}

/// 图例：虚线 = 健康区间，浅带 = 平时范围，红点 = 低于平时。
class _ChartLegend extends StatelessWidget {
  const _ChartLegend({required this.metric, required this.standard});

  final HealthMetric metric;
  final MetricStandard? standard;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final MetricStandard? range = standard;
    if (range == null) return const SizedBox.shrink();
    // 卡片只展示一个健康指标值：取下限，不写「区间」，也不写上限。
    final String targetValue =
        '${formatMetricValue(range.min, metric)} ${metric.unit(l10n)}';
    return Row(
      children: <Widget>[
        _item('${l10n.chartLegendTarget} $targetValue', _dash()),
        const SizedBox(width: 12),
        _item(l10n.chartLegendBelowRange, _dot()),
      ],
    );
  }

  static Widget _item(String label, Widget marker) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        marker,
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 9.5,
            color: HealthReportColors.textSecondary,
          ),
        ),
      ],
    );
  }

  /// 与图上的健康区间同款：5px 线 + 4px 间隔，颜色也一致。
  static Widget _dash() {
    final Color color = HealthReportColors.homeInk.withValues(alpha: 0.45);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(width: 5, height: 1.6, color: color),
        const SizedBox(width: 4),
        Container(width: 5, height: 1.6, color: color),
      ],
    );
  }

  /// 与图上的异常点同色：低于健康区间的红点。
  static Widget _dot() => Container(
    width: 6,
    height: 6,
    decoration: const BoxDecoration(
      color: HealthReportColors.brandDeep,
      shape: BoxShape.circle,
    ),
  );
}
