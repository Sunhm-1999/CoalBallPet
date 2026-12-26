import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../widgets/metric_display.dart';

class MetricDetailOverviewTabs extends StatelessWidget {
  const MetricDetailOverviewTabs({
    super.key,
    required this.index,
    required this.onChanged,
  });

  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<String> labels = <String>[
      l10n.metricDetailSummaryTab,
      l10n.metricDetailTrendTab,
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: HealthReportColors.surface,
        borderRadius: BorderRadius.circular(HealthReportSpacing.radiusFull),
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == index
                        ? HealthReportColors.homeInk
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(
                      HealthReportSpacing.radiusFull,
                    ),
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: i == index
                          ? HealthReportColors.surface
                          : HealthReportColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class MetricOverviewSectionTitle extends StatelessWidget {
  const MetricOverviewSectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: HealthReportColors.homeInk,
        ),
      ),
    );
  }
}

class MetricOverviewSectionCard extends StatelessWidget {
  const MetricOverviewSectionCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(HealthReportSpacing.lg),
      decoration: BoxDecoration(
        color: HealthReportColors.surface,
        borderRadius: BorderRadius.circular(HealthReportSpacing.radiusLg),
        border: Border.all(color: HealthReportColors.homeHairline),
      ),
      child: child,
    );
  }
}

/// 步数 / 距离 / 进食时长这类「每天一个总量」用柱状；
/// 体温、体重、步态、进食速度这类连续量用折线。
bool metricUsesBars(HealthMetric metric) =>
    metric.isCount ||
    metric == HealthMetric.steps ||
    metric == HealthMetric.distanceKm ||
    metric == HealthMetric.activeMinutes ||
    metric == HealthMetric.activityCalories ||
    metric.isIntake ||
    metric.isSleep;

/// 展示值相同（如 2.96 与 3.04 都显示 3 次）或差 <3% 时视为相仿。
bool metricValuesLookSame(
  HealthMetric metric,
  double? current,
  double? previous,
) {
  if (current == null || previous == null) return false;
  if (formatMetricValue(current, metric) ==
      formatMetricValue(previous, metric)) {
    return true;
  }
  final double base = previous.abs();
  if (base < 0.0001) return (current - previous).abs() < 0.0001;
  return ((current - previous) / base).abs() < 0.03;
}

Set<int> metricBelowRange(List<double?> values, double? target) {
  if (target == null) return const <int>{};
  final Set<int> result = <int>{};
  for (int i = 0; i < values.length; i++) {
    final double? value = values[i];
    if (value != null && value < target) result.add(i);
  }
  return result;
}

class MetricCompareRow extends StatelessWidget {
  const MetricCompareRow({
    super.key,
    required this.label,
    required this.value,
    required this.maxValue,
    required this.metric,
    required this.unit,
    required this.active,
  });

  final String label;
  final double? value;
  final double maxValue;
  final HealthMetric metric;
  final String unit;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final double ratio = maxValue <= 0 || value == null
        ? 0
        : (value! / maxValue).clamp(0.0, 1.0);
    return Row(
      children: <Widget>[
        SizedBox(
          width: 78,
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: HealthReportColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          // 体温 / 体重 / 步态这类连续量从 0 画横条会失真，只留数值。
          child: metricUsesBars(metric)
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(
                    HealthReportSpacing.radiusFull,
                  ),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 8,
                    backgroundColor: HealthReportColors.homeHairline,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      active
                          ? HealthReportColors.success
                          : HealthReportColors.textSecondary,
                    ),
                  ),
                )
              : const SizedBox(height: 8),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 104,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value == null
                  ? '—'
                  : '${formatMetricValue(value!, metric)} $unit',
              maxLines: 1,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: HealthReportColors.homeInk,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

String monthShortLabel(AppLocalizations l10n, int month) => switch (month) {
  1 => l10n.monthJanShort,
  2 => l10n.monthFebShort,
  3 => l10n.monthMarShort,
  4 => l10n.monthAprShort,
  5 => l10n.monthMayShort,
  6 => l10n.monthJunShort,
  7 => l10n.monthJulShort,
  8 => l10n.monthAugShort,
  9 => l10n.monthSepShort,
  10 => l10n.monthOctShort,
  11 => l10n.monthNovShort,
  _ => l10n.monthDecShort,
};
