/// 报告的分析层：把逐日数据算成「这一段时间到底怎么样」。
///
/// 健康页只回答「今天怎么样」，报告要回答的是：
/// 达标率多少、哪几项一直没达标、哪几项做得不错、异常事件发生在哪几天、
/// 和上一期比是变好还是变坏。
///
/// 结构：本文件是汇总视图（[ReportAnalysis]），逐项审计在 `report_audit.dart`、
/// 关注项/维度/时间桶在 `report_insights.dart`，这里统一 re-export。
library;

import 'daily_metrics.dart';
import 'health_common.dart';
import 'metric_baseline.dart';
import 'report_audit.dart';
import 'report_insights.dart';

export 'report_audit.dart';
export 'report_span.dart';

/// 报告分析结果。
class ReportAnalysis {
  const ReportAnalysis({
    required this.audits,
    required this.events,
    required this.deltas,
    required this.yearAgoDeltas,
    required this.highlights,
    required this.dimensions,
    required this.buckets,
    required this.bucketDays,
    required this.periodStart,
    required this.periodEnd,
    required this.recordedDays,
    required this.periodDays,
    required this.rhythm,
    required this.behaviors,
  });

  final List<MetricAudit> audits;
  final List<HealthEvent> events;

  /// 本期 vs 上一个同长度周期。
  final List<PeriodDelta> deltas;

  /// 本期 vs 去年同期；跨度不足一年时为空。
  final List<PeriodDelta> yearAgoDeltas;

  /// 「最该看的 3 项」，已按急重缓轻排序。
  final List<ReportHighlight> highlights;

  /// 运动 / 饮食 / 睡眠 / 如厕 四个维度的达标率。
  final List<DimensionSummary> dimensions;

  /// 时间段里每个桶的事件数。
  final List<EventBucket> buckets;

  /// 时间桶粒度（天）。
  final int bucketDays;

  final DateTime periodStart;
  final DateTime periodEnd;

  final int recordedDays;
  final int periodDays;

  /// 主指标的逐桶均值（月度节奏条用）；跨度太短时为 null。
  final MetricBucketSeries? rhythm;

  /// 摄像头类指标的周期快照（呕吐/软便/抓挠/叫声）。
  final List<MetricSnapshot> behaviors;

  List<MetricAudit> get ongoingProblems =>
      <MetricAudit>[
        for (final MetricAudit audit in audits)
          if (audit.isOngoingProblem) audit,
      ]..sort(
        (MetricAudit a, MetricAudit b) =>
            a.complianceRate.compareTo(b.complianceRate),
      );

  List<MetricAudit> get doingWell =>
      <MetricAudit>[
        for (final MetricAudit audit in audits)
          if (audit.isDoingWell) audit,
      ]..sort(
        (MetricAudit a, MetricAudit b) =>
            b.complianceRate.compareTo(a.complianceRate),
      );

  /// 急症事件，最近的在最前。
  List<HealthEvent> get urgentEvents => <HealthEvent>[
    for (final HealthEvent event in events)
      if (isUrgentEvent(event)) event,
  ]..sort((HealthEvent a, HealthEvent b) => b.date.compareTo(a.date));

  /// 最近一次急症事件距周期结束多少天。
  int? get daysSinceUrgent {
    final List<HealthEvent> urgent = urgentEvents;
    if (urgent.isEmpty) return null;
    return periodEnd.difference(urgent.first.date).inDays;
  }

  /// 「建议尽快处理」只在最近 14 天内有急症事件时成立；
  /// 更早的急症事件是历史事实，进时间桶，但不在开头制造紧迫感。
  bool get hasRecentUrgent {
    final int? days = daysSinceUrgent;
    return days != null && days <= recentUrgentDays;
  }

  /// 报告级结论：近期急症 → action；有持续未达标 → watch；否则 stable。
  ReportVerdict get verdict {
    if (hasRecentUrgent) return ReportVerdict.action;
    if (ongoingProblems.isNotEmpty) return ReportVerdict.watch;
    return ReportVerdict.stable;
  }

  /// 「上一期」与「去年同期」正好是同一段窗口时不做两遍对比。
  bool get yearAgoSameAsPrevious => (periodDays - 365).abs() <= 1;

  /// 有效天数够不够谈达标率（两周才谈）。
  bool get hasEnoughForRate => recordedDays >= MetricAudit.minDaysForVerdict;

  /// 整体达标率（只算有标准、有记录的指标，按记录天加权）。
  double get overallCompliance {
    final List<MetricAudit> withStandard = <MetricAudit>[
      for (final MetricAudit audit in audits)
        if (audit.hasStandard && audit.recordedDays > 0) audit,
    ];
    if (withStandard.isEmpty) return 0;
    final int total = withStandard.fold(
      0,
      (int sum, MetricAudit a) => sum + a.recordedDays,
    );
    if (total == 0) return 0;
    final int inRange = withStandard.fold(
      0,
      (int sum, MetricAudit a) => sum + a.inRangeDays,
    );
    return inRange / total;
  }

  /// 在参考范围内的天数（结论句的分子）。
  int get inRangeDays {
    int total = 0;
    for (final MetricAudit audit in audits) {
      if (audit.hasStandard && audit.recordedDays > 0) {
        total += audit.inRangeDays;
      }
    }
    return total;
  }

  /// 参与达标率计算的天数（结论句的分母）。
  int get ratedDays {
    int total = 0;
    for (final MetricAudit audit in audits) {
      if (audit.hasStandard && audit.recordedDays > 0) {
        total += audit.recordedDays;
      }
    }
    return total;
  }

  /// 有参考标准、且这期有数据的指标（「原因」层只列这些）。
  List<MetricAudit> get measuredAudits => <MetricAudit>[
    for (final MetricAudit audit in audits)
      if (audit.hasStandard && audit.recordedDays > 0) audit,
  ];

  MetricAudit? auditOf(HealthMetric metric) {
    for (final MetricAudit audit in audits) {
      if (audit.metric == metric) return audit;
    }
    return null;
  }

  DimensionSummary? dimensionOf(HealthDimension dimension) {
    for (final DimensionSummary item in dimensions) {
      if (item.dimension == dimension) return item;
    }
    return null;
  }

  /// 13 天内算「近期」。
  static const int recentUrgentDays = 14;
}

/// 某个指标的时期结果（报告二级页用）。
class MetricPeriodResult {
  const MetricPeriodResult({
    required this.metric,
    required this.audit,
    required this.standard,
    required this.baselineMedian,
    required this.changeRate,
    required this.series,
  });

  final HealthMetric metric;
  final MetricAudit? audit;
  final MetricStandard? standard;

  /// 个体基线中位数。
  final double? baselineMedian;

  /// 与上期相比的变化率。
  final double? changeRate;

  /// 逐桶均值序列。
  final MetricBucketSeries? series;
}
