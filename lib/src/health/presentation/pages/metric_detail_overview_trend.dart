import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/metric_baseline.dart';
import '../../domain/services/metric_period_stats.dart';
import '../widgets/metric_chart.dart';
import '../widgets/metric_grouped_bars.dart';
import '../widgets/metric_display.dart';
import 'metric_detail_overview_chrome.dart';

class MetricLast30Body extends StatelessWidget {
  const MetricLast30Body({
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
    final double? average = stats.last30Average;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          average == null
              ? l10n.metricDetailNoData
              : l10n.metricDetailLast30Sentence(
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
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: SizedBox(
            height: 120,
            child: MetricChart(
              metric: metric,
              values: stats.last30,
              abnormalIndices: metricBelowRange(stats.last30, standard?.min),
              target: standard?.min,
              targetHigh: null,
              barMode: metricUsesBars(metric),
              axisMin: axisFloorFor(metric, stats.last30),
              autoSelectToday: false,
            ),
          ),
        ),
      ],
    );
  }
}

class MetricHalfYearBody extends StatelessWidget {
  const MetricHalfYearBody({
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
    final double? current = stats.last5WeeksAverage;
    final double? previous = stats.prior21WeeksAverage;
    final double? delta = current == null || previous == null
        ? null
        : current - previous;
    final String sentence = current == null || previous == null
        ? l10n.metricDetailNoData
        : metricValuesLookSame(metric, current, previous)
        ? l10n.metricDetailHalfYearSame(pet, label)
        : delta! > 0
        ? l10n.metricDetailHalfYearUp(pet, label)
        : l10n.metricDetailHalfYearDown(pet, label);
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
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: MetricGroupedBars(
            values: stats.last26Weeks,
            greenFrom: 21,
            oldLabel: l10n.metricDetailPrior21Weeks,
            oldValue: previous == null
                ? null
                : '${formatMetricValue(previous, metric)} $unit',
            newLabel: l10n.metricDetailLast5Weeks,
            newValue: current == null
                ? null
                : '${formatMetricValue(current, metric)} $unit',
            target: standard?.min,
          ),
        ),
      ],
    );
  }
}

class MetricLastYearBody extends StatelessWidget {
  const MetricLastYearBody({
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
    final double? current = stats.last90DaysAverage;
    final double? previous = stats.prior270DaysAverage;
    final double? delta = current == null || previous == null
        ? null
        : current - previous;
    final String sentence = current == null || previous == null
        ? l10n.metricDetailNoData
        : metricValuesLookSame(metric, current, previous)
        ? l10n.metricDetailQuarterSame(pet, label)
        : delta! > 0
        ? l10n.metricDetailQuarterUp(pet, label)
        : l10n.metricDetailQuarterDown(pet, label);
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
        const SizedBox(height: 12),
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: MetricGroupedBars(
            values: stats.monthly12,
            greenFrom: 9,
            oldLabel: l10n.metricDetailPrior9Months,
            oldValue: previous == null
                ? null
                : '${formatMetricValue(previous, metric)} $unit',
            newLabel: l10n.metricDetailLast3Months,
            newValue: current == null
                ? null
                : '${formatMetricValue(current, metric)} $unit',
            bottomLabels: <String>[
              for (int i = 11; i >= 0; i--)
                monthShortLabel(
                  l10n,
                  DateTime(DateTime.now().year, DateTime.now().month - i).month,
                ),
            ],
            target: standard?.min,
          ),
        ),
      ],
    );
  }
}
