/// 报告的文案拼装：把 domain 的枚举与数字拼成 l10n 句子。
///
/// 规则来自 `docs/report-ia.md` §3：结论只出一句、优先级互斥、每句都能在同屏
/// 找到依据；这里集中实现，避免卡片里各写一份 if/else 导致口径漂移。
library;

import '../../../l10n/generated/app_localizations.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/report_analysis.dart';
import '../../domain/entities/report_insights.dart';
import '../widgets/metric_display.dart';
import 'finding_copy.dart';

/// 报告周期：短跨度写到日，长跨度写到月。
///
/// 结论卡和分项解读共用这一句；页头 chip 已经写了「近 2 年」，卡里不再重复
/// 「近 2 年怎么样」，只写具体区间。
String reportRangeLabel(
  AppLocalizations l10n,
  DateTime start,
  DateTime end,
  ReportSpan span,
) => span.isSnapshot
    ? l10n.reportDayRange(start.month, start.day, end.month, end.day)
    : l10n.reportPeriodLabel(start.year, start.month, end.year, end.month);

/// 首屏那句结论。
///
/// 数字只出现在下面三个统计里，这句话只说「有没有事」和「哪些指标」，
/// 避免同一句里再数一遍。样本不足时只报事实，不冒充结论（评审 §5-10）。
String reportConclusion(AppLocalizations l10n, ReportAnalysis analysis) {
  if (analysis.hasRecentUrgent) {
    final HealthEvent latest = analysis.urgentEvents.first;
    return l10n.reportConclusionAction(
      analysis.urgentEvents.length,
      latest.date.month,
      latest.date.day,
    );
  }
  if (!analysis.hasEnoughForRate) {
    return analysis.events.isEmpty
        ? l10n.reportConclusionSnapshotNoEvents
        : l10n.reportConclusionSnapshot;
  }
  final List<MetricAudit> ongoing = analysis.ongoingProblems;
  if (ongoing.isNotEmpty) {
    // 数字已经由下面三个统计给，句子里只留名字；超过 3 项时用「等」收尾。
    final String names = ongoing
        .take(3)
        .map((MetricAudit audit) => audit.metric.label(l10n))
        .join('、');
    return l10n.reportConclusionWatch(ongoing.length > 3 ? '$names等' : names);
  }
  // 达标率已经在统计里，结论只说「有没有持续偏离」。
  return analysis.overallCompliance < 0.8
      ? l10n.reportConclusionWatchSoft
      : l10n.reportConclusionStable;
}

/// 关注项的标题行：指标名（事件再加日期）。
String reportHighlightTitle(AppLocalizations l10n, ReportHighlight highlight) {
  final HealthEvent? event = highlight.event;
  if (event == null) return highlight.audit?.metric.label(l10n) ?? '';
  final String name = highlight.metric?.label(l10n) ?? event.code.title(l10n);
  return l10n.reportHighlightEvent(
    name,
    l10n.reportDayMonth(event.date.month, event.date.day),
  );
}

/// 关注项的事实句：当时多少 / 多少天低于下限 / 多少天高于上限。
String reportHighlightFact(AppLocalizations l10n, ReportHighlight highlight) {
  final HealthEvent? event = highlight.event;
  if (event != null) {
    final HealthMetric? metric = highlight.metric;
    final double? value = event.value;
    final double? baseline = event.baseline;
    if (metric == null || value == null || baseline == null) {
      return event.code.title(l10n);
    }
    final String fact = l10n.reportHighlightEventFact(
      formatMetricValue(value, metric),
      metric.unit(l10n),
      formatMetricValue(baseline, metric),
    );
    final int? streak = event.streakDays;
    if (streak == null || streak < 2) return fact;
    return '$fact，${l10n.reportHighlightStreak(streak)}';
  }
  final MetricAudit? audit = highlight.audit;
  if (audit == null) return '';
  final HealthMetric metric = audit.metric;
  final String unit = metric.unit(l10n);
  final List<String> parts = <String>[];
  if (audit.hasStandard) {
    final bool below = audit.belowDays >= audit.aboveDays;
    parts.add(
      below
          ? l10n.reportHighlightBelowFact(
              audit.recordedDays,
              audit.belowDays,
              formatMetricValue(audit.standard!.min, metric),
              unit,
            )
          : l10n.reportHighlightAboveFact(
              audit.recordedDays,
              audit.aboveDays,
              formatMetricValue(audit.standard!.max, metric),
              unit,
            ),
    );
  } else {
    parts.add(l10n.reportMetricNoStandard);
  }
  if (audit.longestBelowStreak >= 7) {
    parts.add(l10n.reportHighlightStreak(audit.longestBelowStreak));
  }
  return parts.join('，');
}

/// 关注项的「下一步」：事件用 finding 自带的动作；指标项按维度给一句能做的。
///
/// 返回 null 的那几档（如厕 / 体征）不编动作，由建议卡统一给。
String? reportHighlightNextStep(
  AppLocalizations l10n,
  ReportHighlight highlight,
) {
  final HealthEvent? event = highlight.event;
  if (event != null) return event.code.nextStep(l10n);
  final HealthMetric? metric = highlight.audit?.metric;
  if (metric == null) return null;
  if (metric.isActivity || metric == HealthMetric.gaitSymmetry) {
    return l10n.findingNextActivityLight;
  }
  if (metric.isIntake) return l10n.findingNextIntakeDrop;
  if (metric.isSleep) return l10n.findingNextSleepSurge;
  return null;
}

/// 维度名。
String reportDimensionLabel(AppLocalizations l10n, HealthDimension dimension) =>
    switch (dimension) {
      HealthDimension.sport => l10n.reportDimSport,
      HealthDimension.diet => l10n.reportDimDiet,
      HealthDimension.sleep => l10n.reportDimSleep,
      HealthDimension.excretion => l10n.reportDimExcretion,
      HealthDimension.vitals => l10n.reportDimVitals,
    };

/// 时间桶的单位叫法（天 / 周 / 月）。
String reportBucketUnit(AppLocalizations l10n, int bucketDays) {
  if (bucketDays <= 1) return l10n.reportBucketDay;
  if (bucketDays <= 7) return l10n.reportBucketWeek;
  return l10n.reportBucketMonth;
}

/// 桶的坐标标签：短跨度显示到日，长跨度显示到月。
String reportBucketLabel(AppLocalizations l10n, DateTime day, int bucketDays) =>
    bucketDays >= 28
    ? l10n.reportMonthYear(day.month, day.year)
    : l10n.reportDayMonth(day.month, day.day);
