import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/metric_baseline.dart';
import '../../domain/services/metric_period_stats.dart';
import '../widgets/metric_chart.dart';
import '../widgets/metric_display.dart';
import 'metric_detail_overview_chrome.dart';

class MetricWeeklyBody extends StatelessWidget {
  const MetricWeeklyBody({
    super.key,
    required this.metric,
    required this.label,
    required this.unit,
    required this.pet,
    required this.stats,
    required this.standard,
  });

  final HealthMetric metric;
  final String label;
  final String unit;
  final String pet;
  final MetricPeriodStats stats;
  final MetricStandard? standard;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final double? average = stats.last7Average;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          average == null
              ? l10n.metricDetailNoData
              : l10n.metricDetailWeekSentence(
                  pet,
                  label,
                  formatMetricValue(average, metric),
                  unit,
                ),
          style: const TextStyle(
            fontSize: 13,
            height: 1.5,
            fontWeight: FontWeight.w600,
            color: HealthReportColors.homeInk,
          ),
        ),
        const SizedBox(height: 12),
        if (average != null)
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: <Widget>[
                      Text(
                        formatMetricValue(average, metric),
                        style: const TextStyle(
                          fontSize: 24,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          color: HealthReportColors.homeInk,
                        ),
                      ),
                      Text(
                        ' $unit',
                        style: const TextStyle(
                          fontSize: 10,
                          color: HealthReportColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.metricDetailDailyAverage,
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: HealthReportColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: Column(
                    children: <Widget>[
                      SizedBox(
                        height: 76,
                        child: MetricChart(
                          metric: metric,
                          values: stats.last7,
                          abnormalIndices: metricBelowRange(
                            stats.last7,
                            standard?.min,
                          ),
                          target: standard?.min,
                          targetHigh: null,
                          barMode: metricUsesBars(metric),
                          axisMin: axisFloorFor(metric, stats.last7),
                          showAxis: false,
                          autoSelectToday: false,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Last7DayLabels(compact: true),
                    ],
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class MetricCompareBody extends StatelessWidget {
  const MetricCompareBody({
    super.key,
    required this.sentence,
    required this.currentLabel,
    required this.current,
    required this.previousLabel,
    required this.previous,
    required this.metric,
    required this.unit,
  });

  final String sentence;
  final String currentLabel;
  final double? current;
  final String previousLabel;
  final double? previous;
  final HealthMetric metric;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (current == null && previous == null) {
      return Text(
        l10n.metricDetailNoData,
        style: const TextStyle(
          fontSize: 12.5,
          color: HealthReportColors.textSecondary,
        ),
      );
    }
    final double maxValue = <double>[
      current ?? 0,
      previous ?? 0,
    ].reduce((double a, double b) => a > b ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          sentence,
          style: const TextStyle(
            fontSize: 13,
            height: 1.5,
            fontWeight: FontWeight.w600,
            color: HealthReportColors.homeInk,
          ),
        ),
        const SizedBox(height: 12),
        MetricCompareRow(
          label: currentLabel,
          value: current,
          maxValue: maxValue,
          metric: metric,
          unit: unit,
          active: true,
        ),
        const SizedBox(height: 8),
        MetricCompareRow(
          label: previousLabel,
          value: previous,
          maxValue: maxValue,
          metric: metric,
          unit: unit,
          active: false,
        ),
      ],
    );
  }
}
