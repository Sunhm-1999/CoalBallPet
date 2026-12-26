import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/report_analysis.dart';
import '../../domain/entities/report_insights.dart';
import '../widgets/metric_display.dart';
import 'report_shell.dart';

/// 「全貌」里的摄像头块：呕吐、软便、抓挠、叫声。
///
/// 这四项没有参考范围，只有「和平时比」，所以只作事实陈列，**不做可点击
/// 入口**——点进去的指标页没有达标率可看，事件又有单独的列表页。
class ReportBehaviorBlock extends StatelessWidget {
  const ReportBehaviorBlock({super.key, required this.analysis});

  final ReportAnalysis analysis;

  /// 本期真的有数据的项；一项都没有时整块不显示。
  static List<MetricSnapshot> measured(ReportAnalysis analysis) =>
      <MetricSnapshot>[
        for (final MetricSnapshot item in analysis.behaviors)
          if (item.hasData) item,
      ];

  @override
  Widget build(BuildContext context) {
    final List<MetricSnapshot> items = measured(analysis);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < items.length; i++) ...<Widget>[
          if (i > 0) const ReportDivider(),
          _BehaviorRow(snapshot: items[i]),
        ],
      ],
    );
  }
}

class _BehaviorRow extends StatelessWidget {
  const _BehaviorRow({required this.snapshot});

  final MetricSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final HealthMetric metric = snapshot.metric;
    final String unit = metric.unit(l10n);
    final String detail = _detail(
      l10n,
      metric,
      unit,
      snapshot.total,
      snapshot.baseline,
    );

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
                  detail,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.45,
                    color: HealthReportColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 次数类给「合计几次、几天」；时长类给「日均 + 平时」。
  String _detail(
    AppLocalizations l10n,
    HealthMetric metric,
    String unit,
    double? total,
    double? baseline,
  ) {
    final bool countStyle =
        metric == HealthMetric.vomitCount ||
        metric == HealthMetric.looseStoolCount;
    if (countStyle && total != null) {
      return l10n.reportBehaviorTotal(total.round(), unit);
    }
    final double? average = snapshot.average;
    if (average == null) return l10n.reportBehaviorNone;
    return l10n.reportBehaviorAvg(
      formatMetricValue(average, metric),
      unit,
      baseline == null
          ? l10n.reportValueNone
          : formatMetricValue(baseline, metric),
    );
  }
}
