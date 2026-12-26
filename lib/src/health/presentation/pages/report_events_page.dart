import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../widgets/health_page_chrome.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/health_finding.dart';
import '../../domain/entities/health_report_request.dart';
import '../../domain/entities/report_analysis.dart';
import '../providers/health_report_providers.dart';
import '../widgets/finding_copy.dart';
import '../widgets/metric_display.dart';
import '../widgets/report_copy.dart';
import '../widgets/report_shell.dart';

/// 事件清单：按时间桶分组列出全部异常。
///
/// 可以按事件码筛选——关注项里的呕吐 / 软便 / 抓挠 / 叫声点进来就是这一页，
/// 不再跳到一个「这一项没有达标率」的空指标页。
class ReportEventsPage extends ConsumerWidget {
  const ReportEventsPage({super.key, required this.request, this.code});

  final HealthReportRequest request;

  /// 只看某一类事件；null 表示全部。
  final FindingCode? code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final FindingCode? filter = code;
    final AsyncValue<ReportAnalysis> analysis = ref.watch(
      healthReportAnalysisProvider(request),
    );
    return Theme(
      data: HealthReportTheme.welcome,
      child: HealthPageScaffold(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              HealthBackHeader(
                title: filter == null
                    ? l10n.reportEventsPageTitle
                    : filter.title(l10n),
              ),
              Expanded(
                child: analysis.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                  error: (Object error, StackTrace stack) => ReportErrorState(
                    message: l10n.reportLoadFailed,
                    onRetry: () =>
                        ref.invalidate(healthReportAnalysisProvider(request)),
                  ),
                  data: (ReportAnalysis data) =>
                      _Body(analysis: data, code: filter),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.analysis, this.code});

  final ReportAnalysis analysis;
  final FindingCode? code;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<HealthEvent> events = <HealthEvent>[
      for (final HealthEvent event in analysis.events)
        if (code == null || event.code == code) event,
    ]..sort((HealthEvent a, HealthEvent b) => b.date.compareTo(a.date));
    if (events.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(HealthReportSpacing.pagePadding),
        children: <Widget>[
          ReportSurface(
            child: Text(
              code == null
                  ? l10n.reportEventsPageEmpty
                  : l10n.reportEventsFilteredEmpty,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.6,
                color: HealthReportColors.reportBody,
              ),
            ),
          ),
        ],
      );
    }

    final Map<DateTime, List<HealthEvent>> groups =
        <DateTime, List<HealthEvent>>{};
    for (final HealthEvent event in events) {
      final DateTime key = _bucketOf(event.date);
      groups.putIfAbsent(key, () => <HealthEvent>[]).add(event);
    }
    final List<DateTime> keys = groups.keys.toList()
      ..sort((DateTime a, DateTime b) => b.compareTo(a));

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        HealthReportSpacing.pagePadding,
        HealthReportSpacing.sm,
        HealthReportSpacing.pagePadding,
        HealthReportSpacing.xxl,
      ),
      children: <Widget>[
        for (final DateTime key in keys)
          ReportCard(
            title: reportBucketLabel(l10n, key, analysis.bucketDays),
            // 只有一条时不写「共 1 次」：数一遍行数就知道。
            trailing: groups[key]!.length > 1
                ? l10n.reportRhythmTotal(groups[key]!.length)
                : null,
            children: <Widget>[
              for (int i = 0; i < groups[key]!.length; i++) ...<Widget>[
                if (i > 0) const ReportDivider(),
                _EventRow(
                  event: groups[key]![i],
                  showDate: analysis.bucketDays > 1,
                  hideTitle: code != null,
                ),
              ],
            ],
          ),
      ],
    );
  }

  /// 按报告的桶粒度归组（日 / 周 / 月）。
  DateTime _bucketOf(DateTime date) {
    final DateTime day = DateTime(date.year, date.month, date.day);
    final int size = analysis.bucketDays;
    if (size <= 1) return day;
    if (size >= 28) return DateTime(day.year, day.month, 1);
    final int offset = day.difference(analysis.periodStart).inDays;
    if (offset < 0) return analysis.periodStart;
    return analysis.periodStart.add(Duration(days: (offset ~/ size) * size));
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({
    required this.event,
    required this.showDate,
    required this.hideTitle,
  });

  final HealthEvent event;

  /// 按日分组时标题已经是日期，行内不再重复同一天。
  final bool showDate;

  /// 按事件类型筛选时页头已经写了类型，行内不再重复事件名。
  final bool hideTitle;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final HealthMetric? metric = metricOfFinding(event.code);
    final String? detail = _detail(l10n, metric);
    // 有事实句时，筛选页只在事实句为空的情况下才回退显示事件名。
    final bool showTitle = !hideTitle || detail == null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(event.level.icon, size: 13, color: event.level.color),
          ),
          const SizedBox(width: HealthReportSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (showTitle)
                  Text(
                    event.code.title(l10n),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: HealthReportColors.homeInk,
                    ),
                  ),
                if (detail != null) ...<Widget>[
                  if (showTitle) const SizedBox(height: 2),
                  Text(
                    detail,
                    style: TextStyle(
                      fontSize: showTitle ? 11 : 12.5,
                      height: showTitle ? 1.45 : 1.3,
                      fontWeight: showTitle ? FontWeight.w400 : FontWeight.w600,
                      color: showTitle
                          ? HealthReportColors.textSecondary
                          : HealthReportColors.homeInk,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (showDate) ...<Widget>[
            const SizedBox(width: HealthReportSpacing.sm),
            Text(
              l10n.reportDayMonth(event.date.month, event.date.day),
              style: const TextStyle(
                fontSize: 11,
                color: HealthReportColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 没有可比数值时返回 null：行标题已经是事件名，不再重复一遍。
  String? _detail(AppLocalizations l10n, HealthMetric? metric) {
    final double? value = event.value;
    final double? baseline = event.baseline;
    if (metric == null || value == null) return null;
    final String unit = metric.unit(l10n);
    if (baseline == null) {
      return '${formatMetricValue(value, metric)} $unit';
    }
    return l10n.reportHighlightEventFact(
      formatMetricValue(value, metric),
      unit,
      formatMetricValue(baseline, metric),
    );
  }
}
