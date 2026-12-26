import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/health_common.dart';
import '../../domain/entities/metric_baseline.dart';
import 'metric_display.dart';
import 'metric_status_copy.dart';

/// 本期 / 平时 / 品种标准三列对比。
///
/// 报告「原因」层与分项详情页共用同一个组件，保证两处口径一致：
/// 本期均值、个体基线中位数、品种标准区间。
class MetricCompareCard extends StatelessWidget {
  const MetricCompareCard({
    super.key,
    required this.metric,
    required this.availability,
    this.currentAverage,
    this.baseline,
    this.standard,
    this.basis,
  });

  final HealthMetric metric;
  final DataAvailability availability;
  final double? currentAverage;
  final BaselineStats? baseline;
  final MetricStandard? standard;

  /// 判定依据（品种 · 年龄 · 体重）；为空时不显示这一行。
  final String? basis;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String unit = metric.unit(l10n);
    final BaselineStats? base = baseline;
    final MetricStandard? range = standard;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(HealthReportSpacing.lg),
      decoration: BoxDecoration(
        color: HealthReportColors.homeCard,
        borderRadius: BorderRadius.circular(HealthReportSpacing.radiusLg),
        boxShadow: HealthReportColors.homeCardShadowSoft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(metric.icon, size: 14, color: metric.color),
              const SizedBox(width: 6),
              Text(
                metric.label(l10n),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: HealthReportColors.homeInk,
                ),
              ),
              const Spacer(),
              if (availability != DataAvailability.available)
                AvailabilityPill(availability: availability),
            ],
          ),
          const SizedBox(height: 8),
          _row(
            l10n.reportCurrentLabel,
            '${formatMetricValue(currentAverage, metric)} $unit',
            emphasize: true,
          ),
          const SizedBox(height: 4),
          _row(
            l10n.reportBaselineLabel,
            base == null || !base.isReady
                ? l10n.reportNoData
                : '${formatMetricValue(base.median, metric)} $unit',
            emphasize: false,
          ),
          const SizedBox(height: 4),
          _row(
            l10n.reportStandardMainLabel,
            range == null
                ? l10n.reportMetricNoStandard
                : healthRangeValue(l10n, metric, (
                    min: range.min,
                    max: range.max,
                  )),
            emphasize: false,
          ),
          if (basis != null && basis!.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              l10n.healthEvidence(basis!),
              style: const TextStyle(
                fontSize: 10,
                color: HealthReportColors.homeMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value, {required bool emphasize}) {
    return Row(
      children: <Widget>[
        SizedBox(
          width: 78,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: HealthReportColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
              color: emphasize
                  ? HealthReportColors.homeInk
                  : HealthReportColors.reportBody,
            ),
          ),
        ),
      ],
    );
  }
}

/// 数据可用性角标：数据积累中 / 缺设备 / 估算 / 暂不支持。
class AvailabilityPill extends StatelessWidget {
  const AvailabilityPill({super.key, required this.availability});

  final DataAvailability availability;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String label = switch (availability) {
      DataAvailability.available => '',
      DataAvailability.accumulating => l10n.reportAvailabilityAccumulating,
      DataAvailability.lockedDevice => l10n.reportAvailabilityLocked,
      DataAvailability.estimated => l10n.reportAvailabilityEstimated,
      DataAvailability.unsupported => l10n.reportAvailabilityUnsupported,
    };
    if (label.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: HealthReportColors.surfaceMuted,
        borderRadius: BorderRadius.circular(HealthReportSpacing.radiusFull),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: HealthReportColors.homeAccentApricot,
        ),
      ),
    );
  }
}
