import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/report_analysis.dart';
import '../widgets/report_bucket_bars.dart';
import 'report_shell.dart';

/// 分布卡：低于下限 / 在范围内 / 高于上限 的天数占比。
class ReportDistributionCard extends StatelessWidget {
  const ReportDistributionCard({
    super.key,
    required this.l10n,
    required this.audit,
    required this.metric,
  });

  final AppLocalizations l10n;
  final MetricAudit audit;
  final HealthMetric metric;

  @override
  Widget build(BuildContext context) {
    return ReportCard(
      title: l10n.reportMetricDistribution,
      children: <Widget>[
        ReportDistributionBar(
          below: audit.belowDays,
          inRange: audit.inRangeDays,
          above: audit.aboveDays,
        ),
        const SizedBox(height: HealthReportSpacing.sm),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: <Widget>[
            _Legend(
              color: HealthReportColors.warning,
              label:
                  '${l10n.reportMetricBelow} '
                  '${l10n.reportDays(audit.belowDays)}',
            ),
            _Legend(
              color: HealthReportColors.success,
              label:
                  '${l10n.reportMetricInRange} '
                  '${l10n.reportDays(audit.inRangeDays)}',
            ),
            _Legend(
              color: HealthReportColors.warningDeep,
              label:
                  '${l10n.reportMetricAbove} '
                  '${l10n.reportDays(audit.aboveDays)}',
            ),
          ],
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: HealthReportColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class ReportFactRow extends StatelessWidget {
  const ReportFactRow({
    super.key,
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Flexible(
          flex: 2,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: HealthReportColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: HealthReportSpacing.sm),
        Expanded(
          flex: 3,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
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

class ReportNote extends StatelessWidget {
  const ReportNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return ReportSurface(
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12.5,
          height: 1.6,
          color: HealthReportColors.reportBody,
        ),
      ),
    );
  }
}

/// 环比结论：标签中性，「↑ 2% / ↓ 11%」按方向着色。
class ReportChangeNote extends StatelessWidget {
  const ReportChangeNote({
    super.key,
    required this.label,
    required this.change,
    required this.color,
  });

  final String label;
  final String change;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ReportSurface(
      child: Row(
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.6,
              color: HealthReportColors.reportBody,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            change,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.6,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
