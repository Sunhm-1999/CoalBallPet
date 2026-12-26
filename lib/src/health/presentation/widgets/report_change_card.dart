import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/report_analysis.dart';
import '../widgets/metric_display.dart';
import 'report_shell.dart';

/// 「全貌」里的环比行：本期 vs 上一个同长度周期。
///
/// 只保留有可比数据（上一期 ≥7 天）的行；一列数字，不再自带卡片与标题。
class ReportChangeBlock extends StatelessWidget {
  const ReportChangeBlock({
    super.key,
    required this.analysis,
    required this.onOpenMetric,
  });

  final ReportAnalysis analysis;
  final void Function(HealthMetric metric) onOpenMetric;

  /// 有可比数据的行；空列表时整块不显示。
  static List<PeriodDelta> comparable(ReportAnalysis analysis) => <PeriodDelta>[
    for (final PeriodDelta delta in analysis.deltas)
      if (delta.hasComparison) delta,
  ];

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<PeriodDelta> rows = comparable(analysis);
    if (rows.isEmpty) {
      return Text(
        l10n.reportChangeNoPrevious,
        style: const TextStyle(
          fontSize: 11.5,
          height: 1.6,
          color: HealthReportColors.reportBody,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < rows.length; i++) ...<Widget>[
          if (i > 0) const ReportDivider(),
          ReportTapRow(
            onTap: () => onOpenMetric(rows[i].metric),
            child: _DeltaRow(delta: rows[i]),
          ),
        ],
      ],
    );
  }
}

class _DeltaRow extends StatelessWidget {
  const _DeltaRow({required this.delta});

  final PeriodDelta delta;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final HealthMetric metric = delta.metric;
    final String unit = metric.unit(l10n);
    final double? rate = delta.changeRate;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              metric.icon,
              size: 15,
              color: HealthReportColors.textSecondary,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  metric.label(l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: HealthReportColors.homeInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.reportChangePair(
                    '${formatMetricValue(delta.current, metric)} $unit',
                    '${formatMetricValue(delta.previous, metric)} $unit',
                  ),
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.45,
                    color: HealthReportColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            _changeText(l10n, rate),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: reportDeltaColor(rate),
            ),
          ),
        ],
      ),
    );
  }

  static String _changeText(AppLocalizations l10n, double? rate) {
    if (rate == null || rate.abs() < 0.005) return l10n.reportChangeFlat;
    final int percent = (rate * 100).abs().round();
    return rate > 0
        ? l10n.reportChangeUp(percent)
        : l10n.reportChangeDown(percent);
  }
}
