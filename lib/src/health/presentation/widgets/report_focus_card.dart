import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/health_common.dart';
import '../../domain/entities/report_analysis.dart';
import '../../domain/entities/report_insights.dart';
import '../widgets/finding_copy.dart';
import '../widgets/metric_display.dart';
import 'report_copy.dart';
import 'report_shell.dart';

/// ② 关注项：按急重缓轻排序，每行给一句事实 + 一句「下一步」。
///
/// 每行的下一步都是能立刻执行的动作；点开后事件类进事件页（真实列表），
/// 指标类进分项解读页。没有关注项时明确写「本期无关注项」并说明依据，
/// 不用「暂无数据」糊过去。
class ReportFocusCard extends StatelessWidget {
  const ReportFocusCard({
    super.key,
    required this.analysis,
    required this.onOpenHighlight,
  });

  final ReportAnalysis analysis;
  final void Function(ReportHighlight highlight) onOpenHighlight;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<ReportHighlight> highlights = analysis.highlights;
    if (highlights.isEmpty) {
      return ReportCard(
        title: l10n.reportCardFocus,
        children: <Widget>[
          Text(
            analysis.hasEnoughForRate
                ? l10n.reportFocusEmptyClean(analysis.recordedDays)
                : l10n.reportFocusEmptyInsufficient(
                    analysis.recordedDays,
                    MetricAudit.minDaysForVerdict,
                  ),
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.6,
              color: HealthReportColors.reportBody,
            ),
          ),
        ],
      );
    }

    // 同一条「下一步」在卡内只说一次：同指标的连续事件会生成同一句建议。
    final Set<String> shownSteps = <String>{};
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < highlights.length; i++) {
      final String? step = reportHighlightNextStep(l10n, highlights[i]);
      final bool showStep = step != null && shownSteps.add(step);
      if (i > 0) rows.add(const ReportDivider());
      rows.add(
        ReportTapRow(
          onTap: () => onOpenHighlight(highlights[i]),
          semanticLabel: reportHighlightTitle(l10n, highlights[i]),
          child: _HighlightTile(
            highlight: highlights[i],
            showNextStep: showStep,
          ),
        ),
      );
    }

    return ReportCard(
      title: l10n.reportCardFocusCount(highlights.length),
      children: rows,
    );
  }
}

/// 关注度标签：急症事件=异常，其余=需注意。颜色永远配图标与文字。
class _LevelTag extends StatelessWidget {
  const _LevelTag({required this.highlight});

  final ReportHighlight highlight;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final FindingLevel level = highlight.kind == HighlightKind.urgentEvent
        ? FindingLevel.urgent
        : FindingLevel.watch;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: level.background,
        borderRadius: BorderRadius.circular(HealthReportSpacing.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(level.icon, size: 10, color: level.color),
          const SizedBox(width: 3),
          Text(
            level.label(l10n),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: level.color,
            ),
          ),
        ],
      ),
    );
  }
}

class _HighlightTile extends StatelessWidget {
  const _HighlightTile({required this.highlight, required this.showNextStep});

  final ReportHighlight highlight;
  final bool showNextStep;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final HealthMetric? metric = highlight.metric;
    final String? next = reportHighlightNextStep(l10n, highlight);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              metric?.icon ?? LucideIcons.chartLine,
              size: 16,
              color: HealthReportColors.textSecondary,
            ),
          ),
          const SizedBox(width: HealthReportSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        reportHighlightTitle(l10n, highlight),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: HealthReportColors.homeInk,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _LevelTag(highlight: highlight),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  reportHighlightFact(l10n, highlight),
                  style: const TextStyle(
                    fontSize: 11.5,
                    height: 1.5,
                    color: HealthReportColors.reportBody,
                  ),
                ),
                if (showNextStep && next != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    l10n.reportNextStep(next),
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.5,
                      color: HealthReportColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
