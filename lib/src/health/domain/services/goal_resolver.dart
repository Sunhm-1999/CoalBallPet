/// 每日目标的解析：用户设过的用用户值，没设过的用健康区间下限。
///
/// 目标只影响「完成度」，不参与健康判定——用户把目标调低不会让报告变得更好，
/// 这条边界由 `docs/health-goal-design.md` 固定。
library;

import '../entities/daily_metrics.dart';
import '../entities/metric_baseline.dart';
import 'report_insight_builder.dart';

/// 允许设目标的 6 项（顺序即设置页顺序）。
const List<HealthMetric> goalMetrics = <HealthMetric>[
  HealthMetric.steps,
  HealthMetric.distanceKm,
  HealthMetric.activeMinutes,
  HealthMetric.foodGrams,
  HealthMetric.waterMl,
  HealthMetric.sleepMinutes,
];

/// 建议值：健康区间下限；没有区间返回 null。
double? suggestedGoal(BreedStandard standard, HealthMetric metric) =>
    standardFor(standard, metric)?.min;

/// 有效目标：默认取健康区间下限；历史遗留的低于下限的覆盖值也抬到下限，
/// 避免同一张卡上「区间 8,000 以上」和「目标 6,000」互相打架。
double? effectiveGoal(
  BreedStandard standard,
  HealthMetric metric, {
  double? override,
}) {
  final double? min = suggestedGoal(standard, metric);
  if (min == null) return override;
  if (override == null || override < min) return min;
  return override;
}

/// 有效目标 = 用户覆盖值（不低于区间下限）?? 健康区间下限。
Map<HealthMetric, double> resolveDailyGoals({
  required BreedStandard standard,
  required Map<HealthMetric, double> overrides,
}) {
  final Map<HealthMetric, double> result = <HealthMetric, double>{};
  for (final HealthMetric metric in goalMetrics) {
    final double? value = effectiveGoal(
      standard,
      metric,
      override: overrides[metric],
    );
    if (value != null && value > 0) result[metric] = value;
  }
  return result;
}
