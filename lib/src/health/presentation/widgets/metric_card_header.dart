import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/metric_status.dart';
import 'metric_display.dart';
import 'metric_status_copy.dart';

class MetricCardHeader extends StatelessWidget {
  const MetricCardHeader({
    required this.metric,
    required this.status,
    super.key,
  });

  final HealthMetric metric;
  final MetricStatusResult status;

  /// 正常 / 明显提升不出声；只有偏离区间的状态才显示胶囊。
  bool get _showStatus => switch (status.status) {
    MetricStatus.low ||
    MetricStatus.clearlyLow ||
    MetricStatus.high ||
    MetricStatus.clearlyHigh => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Row(
      children: <Widget>[
        Icon(metric.icon, size: 16, color: metric.color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            metric.label(l10n),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: HealthReportColors.homeInk,
            ),
          ),
        ),
        if (_showStatus)
          MetricStatusPill(
            label: metricStatusDetail(l10n, status, metric),
            color: status.status.color,
            background: switch (status.status) {
              MetricStatus.low ||
              MetricStatus.high => HealthReportColors.warningSurface,
              MetricStatus.clearlyLow ||
              MetricStatus.clearlyHigh => HealthReportColors.dangerSurface,
              _ => HealthReportColors.surfaceMuted,
            },
            icon: status.status.icon,
          ),
        const Icon(
          LucideIcons.chevronRight,
          size: 18,
          color: HealthReportColors.textSecondary,
        ),
      ],
    );
  }
}

class MetricStatusPill extends StatelessWidget {
  const MetricStatusPill({
    required this.label,
    required this.color,
    required this.background,
    this.icon,
    super.key,
  });

  final String label;
  final Color color;
  final Color background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 176),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(HealthReportSpacing.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 3),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
