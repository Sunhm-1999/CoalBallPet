import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/report_analysis.dart';
import '../../domain/entities/report_insights.dart';
import '../widgets/metric_display.dart';
import 'report_behavior_card.dart';
import 'report_bucket_bars.dart';
import 'report_change_card.dart';
import 'report_dimensions_card.dart';
import 'report_rhythm_card.dart';
import 'report_shell.dart';

/// ④ 全貌：各维度达标率 + 环比 + 节奏 + 摄像头事实，压成一张卡。
///
/// 原来 C3 变化 / C4 节奏 / C5 维度 / 「摄像头看到的」是四张卡、四套百分比；
/// 这里只留一套百分比（维度达标率），其余用行与小图表表达。
class ReportOverviewCard extends StatelessWidget {
  const ReportOverviewCard({
    super.key,
    required this.analysis,
    required this.onOpenMetric,
    required this.onOpenEvents,
  });

  final ReportAnalysis analysis;
  final void Function(HealthMetric metric) onOpenMetric;
  final VoidCallback onOpenEvents;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool hasChange = ReportChangeBlock.comparable(analysis).isNotEmpty;
    final MetricBucketSeries? rhythm = analysis.rhythm;
    final List<MetricSnapshot> behaviors = ReportBehaviorBlock.measured(
      analysis,
    );

    return ReportCard(
      title: l10n.reportCardOverview,
      children: <Widget>[
        _SectionLabel(text: l10n.reportOverviewDimensions),
        const SizedBox(height: HealthReportSpacing.xs),
        ReportDimensionsBlock(analysis: analysis),
        if (hasChange) ...<Widget>[
          const ReportDivider(),
          _SectionLabel(text: l10n.reportOverviewChange),
          const SizedBox(height: HealthReportSpacing.xs),
          ReportChangeBlock(analysis: analysis, onOpenMetric: onOpenMetric),
        ],
        if (rhythm != null) ...<Widget>[
          const ReportDivider(),
          _SectionLabel(
            text: l10n.reportChangeRhythmTitle(rhythm.metric.label(l10n)),
          ),
          const SizedBox(height: 2),
          Text(
            l10n.reportChangeRhythmHint,
            style: const TextStyle(
              fontSize: 11,
              height: 1.5,
              color: HealthReportColors.textSecondary,
            ),
          ),
          const SizedBox(height: HealthReportSpacing.sm),
          ReportValueBars(series: rhythm, bucketDays: analysis.bucketDays),
        ],
        if (behaviors.isNotEmpty) ...<Widget>[
          const ReportDivider(),
          _SectionLabel(text: l10n.reportOverviewCamera),
          const SizedBox(height: HealthReportSpacing.xs),
          ReportBehaviorBlock(analysis: analysis),
        ],
        if (analysis.events.isNotEmpty) ...<Widget>[
          const ReportDivider(),
          _SectionLabel(text: l10n.reportOverviewRhythm),
          const SizedBox(height: HealthReportSpacing.xs),
          ReportRhythmBlock(analysis: analysis, onOpenEvents: onOpenEvents),
        ],
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: HealthReportColors.homeInk,
      ),
    );
  }
}
