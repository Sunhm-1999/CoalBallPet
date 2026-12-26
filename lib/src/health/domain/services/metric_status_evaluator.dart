/// 单项指标状态判定。
///
/// 方向策略来自产品口径：步数、距离、活动时长、活动热量、步态「越多越好」，
/// 高于下限一律算正常，明显高于平时是「明显提升」；进食、饮水、睡眠、体温、
/// 体重、如厕两边都要看。
library;

import '../entities/daily_metrics.dart';
import '../entities/metric_baseline.dart';
import '../entities/metric_status.dart';

class MetricStatusEvaluator {
  const MetricStatusEvaluator();

  /// 出区间多少比例算「明显」。
  static const double clearThreshold = 0.20;

  /// 连续几天算「明显」。
  static const int clearStreakDays = 2;

  /// 高于平时多少比例算「明显提升」。
  static const double improvingThreshold = 0.20;

  MetricStatusResult evaluate({
    required HealthMetric metric,
    required List<double?> series,
    required MetricStandard? standard,
    BaselineStats? baseline,
  }) {
    final double? value = _latest(series);
    if (value == null || standard == null) {
      return const MetricStatusResult(status: MetricStatus.none);
    }

    // 偏低：所有指标都看。
    if (value < standard.min) {
      final double gap = standard.min - value;
      final double rate = standard.min <= 0 ? 0 : gap / standard.min;
      final int streak = _streak(series, (double v) => v < standard.min);
      final bool clear = rate >= clearThreshold || streak >= clearStreakDays;
      return MetricStatusResult(
        status: clear ? MetricStatus.clearlyLow : MetricStatus.low,
        gapValue: gap,
        streakDays: streak,
      );
    }

    // 偏高：只有双向指标才判。
    if (!metric.isOneSided && value > standard.max) {
      final double gap = value - standard.max;
      final double rate = standard.max <= 0 ? 0 : gap / standard.max;
      final int streak = _streak(series, (double v) => v > standard.max);
      final bool clear = rate >= clearThreshold || streak >= clearStreakDays;
      return MetricStatusResult(
        status: clear ? MetricStatus.clearlyHigh : MetricStatus.high,
        gapValue: gap,
        streakDays: streak,
      );
    }

    // 单向指标明显高于平时：正向反馈，不要报警。
    if (metric.isOneSided && baseline != null && baseline.isReady) {
      final double rate = baseline.changeRate(value);
      if (rate >= improvingThreshold) {
        return MetricStatusResult(
          status: MetricStatus.improving,
          improvingRate: rate,
        );
      }
    }

    return const MetricStatusResult(status: MetricStatus.normal);
  }

  static double? _latest(List<double?> series) {
    for (int i = series.length - 1; i >= 0; i--) {
      final double? value = series[i];
      if (value != null) return value;
    }
    return null;
  }

  /// 从最后一天往前数，连续满足条件的天数（遇到空值就停）。
  static int _streak(List<double?> series, bool Function(double) test) {
    int count = 0;
    for (int i = series.length - 1; i >= 0; i--) {
      final double? value = series[i];
      if (value == null) break;
      if (!test(value)) break;
      count++;
    }
    return count;
  }
}
