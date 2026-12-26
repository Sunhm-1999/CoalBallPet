/// 把周期内的逐日数据算成报告分析结果。
///
/// 逐日判定沿用与状态卡同一套阈值（偏低约 2σ、次数类要求连续两天），
/// 这样「报告说今年异常 5 次」和「首页说今天不正常」是同一口径，不会打架。
library;

import '../entities/daily_metrics.dart';
import '../entities/metric_baseline.dart';
import '../entities/report_analysis.dart';
import 'metric_status_evaluator.dart';
import 'report_event_detector.dart';
import 'report_index.dart';
import 'report_insight_builder.dart';

class ReportAnalyzer {
  const ReportAnalyzer();

  /// 参与报告的指标与对应的参考标准项。
  static const List<(HealthMetric, HealthMetricName)> _auditedMetrics =
      <(HealthMetric, HealthMetricName)>[
        (HealthMetric.steps, HealthMetricName.steps),
        (HealthMetric.activeMinutes, HealthMetricName.activeMinutes),
        (HealthMetric.activityCalories, HealthMetricName.activityCalories),
        (HealthMetric.foodGrams, HealthMetricName.foodGrams),
        (HealthMetric.waterMl, HealthMetricName.waterMl),
        (HealthMetric.sleepMinutes, HealthMetricName.sleepMinutes),
        (HealthMetric.gaitSymmetry, HealthMetricName.gaitSymmetry),
        (HealthMetric.litterCount, HealthMetricName.litterCount),
        // 排泄时间也参与如厕维度：猫砂盆停留时长偏短会被算进达标率。
        (
          HealthMetric.litterDurationMinutes,
          HealthMetricName.litterDurationMinutes,
        ),
        (HealthMetric.bodyTemp, HealthMetricName.bodyTemp),
        (HealthMetric.weightKg, HealthMetricName.weightKg),
      ];

  /// 参与「本期 vs 上期」的指标。
  static const List<HealthMetric> _deltaMetrics = <HealthMetric>[
    HealthMetric.steps,
    HealthMetric.activeMinutes,
    HealthMetric.foodGrams,
    HealthMetric.waterMl,
    HealthMetric.sleepMinutes,
  ];

  ReportAnalysis analyze({
    required List<DailyMetrics> records,
    required DateTime start,
    required DateTime end,
    required BreedStandard standard,
  }) {
    final DateTime from = ReportIndex.normalize(start);
    final DateTime to = ReportIndex.normalize(end);
    final ReportIndex index = ReportIndex(records);
    final int periodDays = to.difference(from).inDays + 1;
    final ReportSpan span = ReportSpan.fromDays(periodDays);

    final List<MetricAudit> audits = <MetricAudit>[
      for (final (HealthMetric metric, HealthMetricName name) item
          in _auditedMetrics)
        _audit(index, item.$1, standard.standardOf(item.$2), from, to),
    ];
    final List<HealthEvent> events = _events(
      index,
      from,
      to,
      // 事件与健康区间同源：发热阈值取标准的体温上限，没有标准才回退。
      bodyTempMax: standard.standardOf(HealthMetricName.bodyTemp)?.max,
    );
    final ReportInsightBuilder builder = ReportInsightBuilder(
      index: index,
      standard: standard,
      from: from,
      to: to,
      span: span,
    );

    return ReportAnalysis(
      audits: audits,
      events: events,
      deltas: _deltas(index, from, to),
      yearAgoDeltas: span.hasYearAgo
          ? _yearAgoDeltas(index, from, to)
          : const <PeriodDelta>[],
      highlights: builder.highlights(audits: audits, events: events),
      dimensions: builder.dimensions(audits),
      buckets: builder.buckets(events),
      bucketDays: span.bucketDays,
      periodStart: from,
      periodEnd: to,
      recordedDays: builder.recordedDays,
      periodDays: periodDays,
      rhythm: builder.rhythm(),
      behaviors: builder.behaviors(),
    );
  }

  MetricAudit _audit(
    ReportIndex index,
    HealthMetric metric,
    MetricStandard? standard,
    DateTime from,
    DateTime to,
  ) {
    int recorded = 0;
    int inRange = 0;
    int below = 0;
    int improving = 0;
    int streak = 0;
    int longestStreak = 0;
    DateTime? longestEnd;
    final bool oneSided = metric.isOneSided;

    for (
      DateTime day = from;
      !day.isAfter(to);
      day = day.add(const Duration(days: 1))
    ) {
      final double? value = index.valueOf(metric, day);
      if (value == null) {
        streak = 0;
        continue;
      }
      recorded++;
      if (standard == null) continue;
      if (value < standard.min) {
        below++;
        streak++;
        if (streak > longestStreak) {
          longestStreak = streak;
          longestEnd = day;
        }
        continue;
      }
      // 单向指标只判下限：高于下限一律算正常，数字大是好事。
      if (oneSided || standard.contains(value)) inRange++;
      streak = 0;
      if (oneSided) {
        final BaselineStats? base = index.baseline(metric, day);
        if (base != null &&
            base.isReady &&
            base.changeRate(value) >=
                MetricStatusEvaluator.improvingThreshold) {
          improving++;
        }
      }
    }

    return MetricAudit(
      metric: metric,
      standard: standard,
      recordedDays: recorded,
      inRangeDays: inRange,
      belowDays: below,
      longestBelowStreak: longestStreak,
      longestBelowEnd: longestEnd,
      improvingDays: improving,
      average: index.average(metric, from, to),
      // 基线窗必须落在报告期之前（`index.baseline` 取 day 之前 7 天），
      // 否则 6 天报告的「平时」就是这 6 天自己。
      baselineMedian: index.baseline(metric, from)?.median,
    );
  }

  /// 回溯异常事件（判定规则在 `ReportEventDetector` 里，报告与首页同口径）。
  ///
  /// 同一天同一类只留一条（有急症级就留急症级），让报告里所有「共 N 次」
  /// 都等于 `analysis.events.length`，不再是三套数。
  List<HealthEvent> _events(
    ReportIndex index,
    DateTime from,
    DateTime to, {
    double? bodyTempMax,
  }) {
    final List<HealthEvent> raw = const ReportEventDetector().detect(
      index: index,
      from: from,
      to: to,
      bodyTempMax: bodyTempMax,
    );
    final Map<String, HealthEvent> unique = <String, HealthEvent>{};
    for (final HealthEvent event in raw) {
      final HealthEvent? seen = unique[event.key];
      if (seen == null ||
          eventSeverity(event.level) < eventSeverity(seen.level)) {
        unique[event.key] = event;
      }
    }
    return unique.values.toList()
      ..sort((HealthEvent a, HealthEvent b) => a.date.compareTo(b.date));
  }

  /// 与上一个同长度周期比较均值。
  List<PeriodDelta> _deltas(ReportIndex index, DateTime from, DateTime to) {
    final int span = to.difference(from).inDays + 1;
    final DateTime previousEnd = from.subtract(const Duration(days: 1));
    return _compare(
      index,
      from,
      to,
      previousEnd.subtract(Duration(days: span - 1)),
      previousEnd,
    );
  }

  /// 与去年同期比较；去年同期没有数据时该行为空。
  List<PeriodDelta> _yearAgoDeltas(
    ReportIndex index,
    DateTime from,
    DateTime to,
  ) => _compare(
    index,
    from,
    to,
    from.subtract(const Duration(days: 365)),
    to.subtract(const Duration(days: 365)),
  );

  List<PeriodDelta> _compare(
    ReportIndex index,
    DateTime from,
    DateTime to,
    DateTime previousStart,
    DateTime previousEnd,
  ) => <PeriodDelta>[
    for (final HealthMetric metric in _deltaMetrics)
      PeriodDelta(
        metric: metric,
        current: index.average(metric, from, to),
        previous: index.average(metric, previousStart, previousEnd),
        previousDays: index.recordedDays(metric, previousStart, previousEnd),
      ),
  ];
}
