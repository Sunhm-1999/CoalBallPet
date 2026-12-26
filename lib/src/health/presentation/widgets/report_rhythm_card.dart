import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/report_analysis.dart';
import '../widgets/finding_copy.dart';
import 'report_bucket_bars.dart';
import 'report_shell.dart';

/// 「全貌」里的节奏块：每个时间桶的事件数 + 最近几条 + 查看全部。
///
/// 计数只有一处来源 `analysis.events.length`（事件已在 analyzer 里去重），
/// 不再出现「共 3 次 / 共 5 条」两套数。
class ReportRhythmBlock extends StatelessWidget {
  const ReportRhythmBlock({
    super.key,
    required this.analysis,
    required this.onOpenEvents,
  });

  final ReportAnalysis analysis;
  final VoidCallback onOpenEvents;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<HealthEvent> events = analysis.events;
    if (events.isEmpty) {
      return Text(
        l10n.reportRhythmEmpty,
        style: const TextStyle(
          fontSize: 11.5,
          height: 1.6,
          color: HealthReportColors.reportBody,
        ),
      );
    }
    final List<HealthEvent> recent = <HealthEvent>[...events]
      ..sort((HealthEvent a, HealthEvent b) => b.date.compareTo(a.date));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ReportCountBars(
          buckets: analysis.buckets,
          bucketDays: analysis.bucketDays,
        ),
        const SizedBox(height: HealthReportSpacing.md),
        for (final HealthEvent event in recent.take(3)) _EventRow(event: event),
        ReportTapRow(
          onTap: onOpenEvents,
          semanticLabel: l10n.reportRhythmAll(events.length),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              l10n.reportRhythmAll(events.length),
              style: const TextStyle(
                fontSize: 12,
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

/// 事件行：只读事实，不带箭头（能点的是下面「查看全部」）。
class _EventRow extends StatelessWidget {
  const _EventRow({required this.event});

  final HealthEvent event;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          // 颜色不是唯一编码：等级同时给图标。
          Icon(event.level.icon, size: 12, color: event.level.color),
          const SizedBox(width: HealthReportSpacing.sm),
          Text(
            l10n.reportDayMonth(event.date.month, event.date.day),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: HealthReportColors.homeInk,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              event.code.title(l10n),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: HealthReportColors.reportBody,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
