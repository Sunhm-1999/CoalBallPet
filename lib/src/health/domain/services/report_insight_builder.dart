/// 把审计结果组装成报告一级卡要用的结构：关注项、维度、时间桶、节奏序列。
library;

import '../entities/daily_metrics.dart';
import '../entities/metric_baseline.dart';
import '../entities/report_audit.dart';
import '../entities/report_insights.dart';
import '../entities/report_span.dart';
import 'report_index.dart';

class ReportInsightBuilder {
  const ReportInsightBuilder({
    required this.index,
    required this.standard,
    required this.from,
    required this.to,
    required this.span,
  });

  final ReportIndex index;
  final BreedStandard standard;
  final DateTime from;
  final DateTime to;
  final ReportSpan span;

  /// 周期内有任意记录的天数。
  int get recordedDays {
    int count = 0;
    for (
      DateTime day = from;
      !day.isAfter(to);
      day = day.add(const Duration(days: 1))
    ) {
      if (index.at(day)?.hasAnyRecord ?? false) count++;
    }
    return count;
  }

  /// 四个维度的汇总（顺序固定：运动 / 饮食 / 睡眠 / 如厕）。
  List<DimensionSummary> dimensions(List<MetricAudit> audits) {
    return <DimensionSummary>[
      for (final HealthDimension dimension in HealthDimension.values)
        () {
          final List<MetricAudit> items = <MetricAudit>[
            for (final MetricAudit audit in audits)
              if (audit.hasStandard &&
                  audit.recordedDays > 0 &&
                  dimension.contains(audit.metric))
                audit,
          ];
          final int days = items.fold(
            0,
            (int best, MetricAudit a) =>
                a.recordedDays > best ? a.recordedDays : best,
          );
          return DimensionSummary(
            dimension: dimension,
            audits: items,
            recordedDays: days,
          );
        }(),
    ];
  }

  /// 关注项：急症事件 → 持续未达标 → 单次异常 → 达标率偏低，取前三。
  List<ReportHighlight> highlights({
    required List<MetricAudit> audits,
    required List<HealthEvent> events,
  }) {
    final List<ReportHighlight> all = <ReportHighlight>[
      for (final HealthEvent event in <HealthEvent>[
        for (final HealthEvent event in events)
          if (isUrgentEvent(event)) event,
      ]..sort((HealthEvent a, HealthEvent b) => b.date.compareTo(a.date)))
        ReportHighlight(kind: HighlightKind.urgentEvent, event: event),
      for (final MetricAudit audit
          in <MetricAudit>[
            for (final MetricAudit audit in audits)
              if (audit.isOngoingProblem) audit,
          ]..sort(
            (MetricAudit a, MetricAudit b) =>
                a.complianceRate.compareTo(b.complianceRate),
          ))
        ReportHighlight(kind: HighlightKind.ongoingProblem, audit: audit),
      for (final HealthEvent event in <HealthEvent>[
        for (final HealthEvent event in events)
          if (!isUrgentEvent(event)) event,
      ]..sort((HealthEvent a, HealthEvent b) => b.date.compareTo(a.date)))
        ReportHighlight(kind: HighlightKind.event, event: event),
      for (final MetricAudit audit
          in <MetricAudit>[
            for (final MetricAudit audit in audits)
              if (audit.isSlipping) audit,
          ]..sort(
            (MetricAudit a, MetricAudit b) =>
                a.complianceRate.compareTo(b.complianceRate),
          ))
        ReportHighlight(kind: HighlightKind.slipping, audit: audit),
    ];
    // 同一天同一类事件只留一条，否则一个连续低谷会占满前三。
    // key 为 `事件 key`（含年份），2 年报告不会把两年同月同日合成一条。
    final Map<String, ReportHighlight> unique = <String, ReportHighlight>{};
    for (final ReportHighlight item in all) {
      final String key = item.event == null
          ? 'audit-${item.audit?.metric.name}'
          : 'event-${item.event!.key}';
      unique.putIfAbsent(key, () => item);
    }
    return unique.values.take(3).toList();
  }

  /// 事件按桶聚合；空桶也保留，柱状图要能看出「这段时间没出事」。
  List<EventBucket> buckets(List<HealthEvent> events) {
    final Map<int, int> counts = <int, int>{};
    for (final HealthEvent event in events) {
      final int bucket = _bucketIndex(event.date);
      counts[bucket] = (counts[bucket] ?? 0) + 1;
    }
    final List<EventBucket> result = <EventBucket>[];
    for (int i = 0; i < bucketCount; i++) {
      result.add(
        EventBucket(
          start: _bucketStart(i),
          end: _bucketEnd(i),
          count: counts[i] ?? 0,
        ),
      );
    }
    return result;
  }

  /// 主指标的节奏序列；跨度不足一个季度返回 null。
  MetricBucketSeries? rhythm() {
    if (!span.hasMonthlyRhythm) return null;
    for (final HealthMetric metric in _rhythmOrder) {
      final MetricBucketSeries series = buildBucketSeries(
        index: index,
        metric: metric,
        from: from,
        to: to,
        bucketDays: span.bucketDays,
        standard: standardFor(standard, metric),
      );
      if (series.hasData) return series;
    }
    return null;
  }

  /// 摄像头类指标的周期快照：抓挠、叫声、呕吐、软便。
  List<MetricSnapshot> behaviors() => <MetricSnapshot>[
    for (final HealthMetric metric in _behaviorMetrics) _snapshot(metric),
  ];

  MetricSnapshot _snapshot(HealthMetric metric) {
    final List<double> values = index.valuesBetween(metric, from, to);
    final double? total = values.isEmpty
        ? null
        : values.fold<double>(0, (double sum, double value) => sum + value);
    return MetricSnapshot(
      metric: metric,
      recordedDays: values.length,
      average: total == null || values.isEmpty ? null : total / values.length,
      // 基线窗在报告期之前，不落进报告期本身。
      baseline: index.baseline(metric, from)?.median,
      total: total,
    );
  }

  static const List<HealthMetric> _behaviorMetrics = <HealthMetric>[
    HealthMetric.scratchMinutes,
    HealthMetric.vocalizationCount,
    HealthMetric.vomitCount,
    HealthMetric.looseStoolCount,
  ];

  /// 节奏条的候选主指标：活动优先，其次步数、进食。
  static const List<HealthMetric> _rhythmOrder = <HealthMetric>[
    HealthMetric.activeMinutes,
    HealthMetric.steps,
    HealthMetric.foodGrams,
  ];

  int get bucketCount => bucketCountOf(from, to, span.bucketDays);

  int _bucketIndex(DateTime day) {
    final DateTime value = ReportIndex.normalize(day);
    if (span.bucketDays >= 28) {
      final int index =
          (value.year - from.year) * 12 + (value.month - from.month);
      return index.clamp(0, bucketCount - 1);
    }
    final int offset = value.difference(from).inDays;
    if (offset < 0) return 0;
    final int index = offset ~/ span.bucketDays;
    return index >= bucketCount ? bucketCount - 1 : index;
  }

  DateTime _bucketStart(int i) => bucketStartOf(from, i, span.bucketDays);

  DateTime _bucketEnd(int i) => bucketEndOf(from, to, i, span.bucketDays);
}

/// 时间桶数量（向上取整，保证最后一段不满也画出来）。
int bucketCountOf(DateTime from, DateTime to, int bucketDays) {
  if (bucketDays >= 28) {
    return (to.year - from.year) * 12 + (to.month - from.month) + 1;
  }
  final int days = to.difference(from).inDays + 1;
  return (days / bucketDays).ceil();
}

DateTime bucketStartOf(DateTime from, int index, int bucketDays) {
  if (bucketDays < 28) return from.add(Duration(days: index * bucketDays));
  if (index == 0) return from;
  return DateTime(from.year, from.month + index, 1);
}

DateTime bucketEndOf(DateTime from, DateTime to, int index, int bucketDays) {
  if (bucketDays >= 28) {
    final DateTime next = DateTime(from.year, from.month + index + 1, 1);
    final DateTime last = next.subtract(const Duration(days: 1));
    return last.isAfter(to) ? to : last;
  }
  final DateTime raw = bucketStartOf(
    from,
    index,
    bucketDays,
  ).add(Duration(days: bucketDays - 1));
  return raw.isAfter(to) ? to : raw;
}

/// 某个指标按时间桶聚合的均值序列（报告二级页与节奏条共用）。
MetricBucketSeries buildBucketSeries({
  required ReportIndex index,
  required HealthMetric metric,
  required DateTime from,
  required DateTime to,
  required int bucketDays,
  MetricStandard? standard,
}) {
  final int count = bucketCountOf(from, to, bucketDays);
  return MetricBucketSeries(
    metric: metric,
    standard: standard,
    points: <MetricBucketPoint>[
      for (int i = 0; i < count; i++)
        MetricBucketPoint(
          start: bucketStartOf(from, i, bucketDays),
          end: bucketEndOf(from, to, i, bucketDays),
          value: index.average(
            metric,
            bucketStartOf(from, i, bucketDays),
            bucketEndOf(from, to, i, bucketDays),
          ),
        ),
    ],
  );
}

/// 指标对应的参考标准项；没有标准的指标返回 null。
HealthMetricName? standardNameOfMetric(HealthMetric metric) => switch (metric) {
  HealthMetric.activeMinutes => HealthMetricName.activeMinutes,
  HealthMetric.steps => HealthMetricName.steps,
  HealthMetric.foodGrams => HealthMetricName.foodGrams,
  HealthMetric.waterMl => HealthMetricName.waterMl,
  HealthMetric.sleepMinutes => HealthMetricName.sleepMinutes,
  HealthMetric.gaitSymmetry => HealthMetricName.gaitSymmetry,
  HealthMetric.litterCount => HealthMetricName.litterCount,
  HealthMetric.distanceKm => HealthMetricName.distanceKm,
  HealthMetric.feedingSpeed => HealthMetricName.feedingSpeed,
  HealthMetric.litterDurationMinutes => HealthMetricName.litterDurationMinutes,
  HealthMetric.urineClumps => HealthMetricName.urineClumps,
  HealthMetric.stoolCount => HealthMetricName.stoolCount,
  HealthMetric.activityCalories => HealthMetricName.activityCalories,
  HealthMetric.bodyTemp => HealthMetricName.bodyTemp,
  HealthMetric.weightKg => HealthMetricName.weightKg,
  HealthMetric.meals ||
  HealthMetric.waterCount ||
  HealthMetric.nightAwakeCount ||
  HealthMetric.vomitCount ||
  HealthMetric.looseStoolCount ||
  HealthMetric.vocalizationCount ||
  HealthMetric.scratchMinutes => null,
};

/// 取某指标在给定标准里的区间；没有标准的指标返回 null。
MetricStandard? standardFor(BreedStandard standard, HealthMetric metric) {
  final HealthMetricName? name = standardNameOfMetric(metric);
  return name == null ? null : standard.standardOf(name);
}
