/// 报告的「分析与建议」：把达标率和异常事件合成一段判断 + 1–3 条动作。
///
/// 这里只做数据取舍，不拼界面：先回答「哪里没达标、异常和它是不是同一件事」，
/// 再按「先处理最急 → 再处理没达标 → 维持 / 回看」给动作。
library;

import '../../../l10n/generated/app_localizations.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/health_common.dart';
import '../../domain/entities/health_finding.dart';
import '../../domain/entities/report_analysis.dart';
import '../../domain/entities/report_insights.dart';
import '../widgets/finding_copy.dart';
import '../widgets/metric_display.dart';
import 'report_advice_copy.dart';

/// 一张分析卡需要的两段内容。
class ReportNarrative {
  const ReportNarrative({required this.analysis, required this.advice});

  /// 一段连续的分析，2–3 句。
  final String analysis;

  /// 1–3 条按优先级排好的建议。
  final List<String> advice;
}

/// 把报告分析结果转成用户能读的判断与动作。
ReportNarrative buildReportNarrative(
  AppLocalizations l10n,
  ReportAnalysis analysis,
) {
  final _EventGroup? dominant = _dominantGroup(analysis);
  final MetricAudit? primary = _primaryProblem(l10n, analysis);
  final Set<HealthDimension> avoid = _avoidDimensions(primary, dominant);
  final String good = goodMetricNames(l10n, analysis, avoid);

  final String compliance = _complianceLine(l10n, analysis, good);
  final String anomalies = _anomalyLine(l10n, analysis, dominant);
  return ReportNarrative(
    analysis: '$compliance$anomalies',
    advice: buildAdviceLines(l10n, analysis, primary: primary),
  );
}

/// 达标面：先说哪几项没达标，再补一句「其余没有持续偏低」。
String _complianceLine(
  AppLocalizations l10n,
  ReportAnalysis analysis,
  String good,
) {
  if (!analysis.hasEnoughForRate) {
    return l10n.reportAnalysisShort(MetricAudit.minDaysForVerdict);
  }
  final List<MetricAudit> ongoing = analysis.ongoingProblems;
  if (ongoing.isNotEmpty) {
    final String names = _metricNames(l10n, ongoing, 3);
    return good.isEmpty
        ? l10n.reportAnalysisOngoing(names)
        : l10n.reportAnalysisOngoingGood(names, good);
  }
  final List<MetricAudit> slipping = <MetricAudit>[
    for (final MetricAudit audit in analysis.audits)
      if (audit.isSlipping) audit,
  ];
  if (slipping.isNotEmpty) {
    return l10n.reportAnalysisSlipping(_metricNames(l10n, slipping, 2));
  }
  return good.isEmpty
      ? l10n.reportAnalysisNoOngoing
      : l10n.reportAnalysisNoOngoingGood(good);
}

/// 异常面：先给主要类型，再看它有没有把整期达标率拖下去。
String _anomalyLine(
  AppLocalizations l10n,
  ReportAnalysis analysis,
  _EventGroup? dominant,
) {
  if (analysis.events.isEmpty) return l10n.reportAnalysisEventsNone;
  final _EventGroup? group = dominant;
  if (group == null) return l10n.reportAnalysisEventsNone;
  final String type = group.code.title(l10n);
  final String prefix;
  if (group.count == analysis.events.length) {
    prefix = l10n.reportAnalysisEventsSame(type);
  } else if (group.isPriority) {
    prefix = l10n.reportAnalysisEventsFocus(type, group.count);
  } else {
    prefix = l10n.reportAnalysisEventsMixed(type, group.count);
  }
  final String window = _eventWindow(l10n, analysis.events) ?? '';
  final String link = _linkLine(l10n, analysis, group) ?? '';
  return '$prefix$window$link';
}

/// 短跨度时把日期收在一句里；跨度超过一周就不写，避免变成流水账。
String? _eventWindow(AppLocalizations l10n, List<HealthEvent> events) {
  if (events.length < 2) return null;
  DateTime first = events.first.date;
  DateTime last = events.first.date;
  for (final HealthEvent event in events) {
    if (event.date.isBefore(first)) first = event.date;
    if (event.date.isAfter(last)) last = event.date;
  }
  final int span = last.difference(first).inDays;
  if (span > 7) return null;
  if (span == 0) {
    return l10n.reportAnalysisEventWindowDay(first.month, first.day);
  }
  return l10n.reportAnalysisEventWindow(
    first.month,
    first.day,
    last.month,
    last.day,
  );
}

/// 异常和达标率对得上还是对不上：这是「结合达标与异常」的关键一句。
String? _linkLine(
  AppLocalizations l10n,
  ReportAnalysis analysis,
  _EventGroup group,
) {
  final HealthMetric? metric = metricOfFinding(group.code);
  if (metric == null) return null;
  final MetricAudit? audit = analysis.auditOf(metric);
  if (audit == null ||
      !audit.hasStandard ||
      audit.recordedDays < MetricAudit.minDaysForVerdict) {
    return null;
  }
  final bool urgent = analysis.events.any(
    (HealthEvent event) =>
        event.code == group.code && event.level == FindingLevel.urgent,
  );
  if (audit.complianceRate >= 0.8) {
    // 急症不能写成「不是问题」；只说整期达标率仍在，动作交给关注项。
    return urgent
        ? l10n.reportAnalysisLinkUrgent(metric.label(l10n))
        : l10n.reportAnalysisLinkHigh(metric.label(l10n));
  }
  if (audit.complianceRate < 0.6) {
    return l10n.reportAnalysisLinkLow(metric.label(l10n));
  }
  return null;
}

/// 最该处理的一项：持续未达标优先，其次是达标率边缘；优先取能给出动作的。
MetricAudit? _primaryProblem(AppLocalizations l10n, ReportAnalysis analysis) {
  final List<MetricAudit> candidates = <MetricAudit>[
    ...analysis.ongoingProblems,
    for (final MetricAudit audit in analysis.audits)
      if (audit.isSlipping) audit,
  ];
  for (final MetricAudit audit in candidates) {
    if (actionForMetric(l10n, audit) != null) return audit;
  }
  return null;
}

/// 「没有持续偏低」的指标名，最多两个，多出来的用「等」收尾。
String goodMetricNames(
  AppLocalizations l10n,
  ReportAnalysis analysis,
  Set<HealthDimension> avoid,
) {
  final List<String> names = <String>[];
  for (final MetricAudit audit in analysis.doingWell) {
    if (avoid.any((HealthDimension d) => d.contains(audit.metric))) continue;
    names.add(audit.metric.label(l10n));
  }
  if (names.isEmpty) return '';
  if (names.length <= 2) return names.join('、');
  return '${names.take(2).join('、')}等';
}

String _metricNames(
  AppLocalizations l10n,
  List<MetricAudit> audits,
  int limit,
) {
  final List<String> names = audits
      .take(limit)
      .map((MetricAudit audit) => audit.metric.label(l10n))
      .toList();
  return audits.length > limit ? '${names.join('、')}等' : names.join('、');
}

/// 要避开的维度：主问题所在维度、异常主类型所在维度。
///
/// 不避开就会出现「活动偏少 63 次」和「运动不用调整」同屏打架。
Set<HealthDimension> _avoidDimensions(
  MetricAudit? primary,
  _EventGroup? dominant,
) {
  final Set<HealthDimension> result = <HealthDimension>{};
  void add(HealthMetric? metric) {
    if (metric == null) return;
    for (final HealthDimension dimension in HealthDimension.values) {
      if (dimension.contains(metric)) result.add(dimension);
    }
  }

  add(primary?.metric);
  add(dominant == null ? null : metricOfFinding(dominant.code));
  return result;
}

/// 关注项里第一条事件；没有事件关注项时退回到出现最多的事件类型。
///
/// 只按次数排会选出「软便 25 次」，而关注项最上面是体温/活动异常，两边打架。
/// 次数相同的时候取更严重的一类。
_EventGroup? _dominantGroup(ReportAnalysis analysis) {
  final List<HealthEvent> events = analysis.events;
  if (events.isEmpty) return null;
  final Map<FindingCode, int> counts = <FindingCode, int>{};
  final Map<FindingCode, int> severity = <FindingCode, int>{};
  for (final HealthEvent event in events) {
    counts[event.code] = (counts[event.code] ?? 0) + 1;
    final int current = eventSeverity(event.level);
    final int? previous = severity[event.code];
    if (previous == null || current < previous) {
      severity[event.code] = current;
    }
  }
  for (final ReportHighlight highlight in analysis.highlights) {
    final FindingCode? code = highlight.event?.code;
    if (code == null) continue;
    final int count = counts[code] ?? 0;
    if (count > 0) {
      return _EventGroup(code: code, count: count, isPriority: true);
    }
  }
  final List<MapEntry<FindingCode, int>> sorted = counts.entries.toList()
    ..sort((MapEntry<FindingCode, int> a, MapEntry<FindingCode, int> b) {
      final int byCount = b.value.compareTo(a.value);
      if (byCount != 0) return byCount;
      return (severity[a.key] ?? 9).compareTo(severity[b.key] ?? 9);
    });
  final MapEntry<FindingCode, int> top = sorted.first;
  return _EventGroup(code: top.key, count: top.value, isPriority: false);
}

class _EventGroup {
  const _EventGroup({
    required this.code,
    required this.count,
    required this.isPriority,
  });

  final FindingCode code;
  final int count;

  /// 这个类型已经出现在关注项里；用它解释时不能写「为主」。
  final bool isPriority;
}
