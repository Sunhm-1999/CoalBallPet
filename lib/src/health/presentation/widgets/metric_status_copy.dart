/// 指标状态 → 界面文案与配色。
///
/// 状态词只传达方向（偏低/偏高）与程度（明显），正向单独给「明显提升」；
/// 颜色永远配文字，不靠颜色单独编码（WCAG 2.2 AA）。
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/metric_status.dart';
import 'metric_display.dart';

extension MetricStatusCopy on MetricStatus {
  String label(AppLocalizations l10n) => switch (this) {
    MetricStatus.none => '',
    MetricStatus.normal => l10n.metricStatusNormal,
    MetricStatus.improving => l10n.metricStatusImproving,
    MetricStatus.low => l10n.metricStatusLow,
    MetricStatus.clearlyLow => l10n.metricStatusClearlyLow,
    MetricStatus.high => l10n.metricStatusHigh,
    MetricStatus.clearlyHigh => l10n.metricStatusClearlyHigh,
  };

  Color get color => switch (this) {
    MetricStatus.none => HealthReportColors.textSecondary,
    MetricStatus.normal || MetricStatus.improving => HealthReportColors.success,
    MetricStatus.low || MetricStatus.high => HealthReportColors.warning,
    MetricStatus.clearlyLow ||
    MetricStatus.clearlyHigh => HealthReportColors.danger,
  };

  IconData? get icon => switch (this) {
    MetricStatus.improving => LucideIcons.trendingUp,
    MetricStatus.clearlyLow ||
    MetricStatus.clearlyHigh => LucideIcons.circleAlert,
    MetricStatus.low || MetricStatus.high => LucideIcons.info,
    MetricStatus.normal || MetricStatus.none => null,
  };
}

/// 状态 + 依据合成一句话，例如「明显提升 · 比平时多 18%」。
String metricStatusDetail(
  AppLocalizations l10n,
  MetricStatusResult result,
  HealthMetric metric,
) {
  final String label = result.status.label(l10n);
  if (result.status == MetricStatus.improving && result.improvingRate != null) {
    return '$label，${l10n.metricStatusImprovingDetail((result.improvingRate! * 100).round())}';
  }
  final double? gap = result.gapValue;
  if (result.needsAttention && gap != null) {
    return '$label ${formatMetricValue(gap, metric)} ${metric.unit(l10n)}';
  }
  return label;
}

/// 健康区间文案：单向指标只说下限，双向指标给区间。
String healthRangeText(
  AppLocalizations l10n,
  HealthMetric metric,
  ({double min, double max})? range,
) {
  if (range == null) return '';
  final String unit = metric.unit(l10n);
  if (metric.isOneSided) {
    return l10n.healthRangeOneSided(formatMetricValue(range.min, metric), unit);
  }
  return l10n.metricStandardLine(
    formatMetricValue(range.min, metric),
    formatMetricValue(range.max, metric),
    unit,
  );
}

/// 只给区间值本身（行标签已经写了「健康区间」时用），避免同一个词出现两遍。
String healthRangeValue(
  AppLocalizations l10n,
  HealthMetric metric,
  ({double min, double max})? range,
) {
  if (range == null) return '';
  final String unit = metric.unit(l10n);
  if (metric.isOneSided) {
    return l10n.healthRangeAboveValue(
      formatMetricValue(range.min, metric),
      unit,
    );
  }
  return '${formatMetricValue(range.min, metric)}–'
      '${formatMetricValue(range.max, metric)} $unit';
}
