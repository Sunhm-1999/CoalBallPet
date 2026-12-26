/// 个体基线计算：中位数 + 中位绝对偏差（MAD）。
///
/// 口径来自《双设备状态方案》§05 预处理层：「同一只宠物前 7 天中位数/MAD 当
/// 平时；新用户不满 7 天只显示『数据积累中』」。
library;

import '../entities/daily_metrics.dart';
import '../entities/daily_metrics_series.dart';
import '../entities/metric_baseline.dart';

class BaselineCalculator {
  const BaselineCalculator();

  /// 用一串可为空的值算基线；缺失值（null）不计入样本。
  BaselineStats? fromValues(List<double?> values) {
    final List<double> samples =
        values.whereType<double>().where((double v) => v.isFinite).toList()
          ..sort();
    if (samples.isEmpty) return null;
    final double median = _median(samples);
    final List<double> deviations =
        samples.map((double v) => (v - median).abs()).toList()..sort();
    return BaselineStats(
      sampleCount: samples.length,
      median: median,
      mad: _median(deviations),
      min: samples.first,
      max: samples.last,
    );
  }

  /// 某指标在 [today] 之前 [windowDays] 天（不含今天）的基线。
  BaselineStats? forMetric(
    List<DailyMetrics> records,
    HealthMetric metric, {
    DateTime? today,
    int windowDays = BaselineStats.requiredSamples,
  }) {
    final DateTime anchor = today ?? DateTime.now();
    final List<double?> values = <double?>[];
    for (int i = windowDays; i >= 1; i--) {
      final DateTime day = DateTime(
        anchor.year,
        anchor.month,
        anchor.day,
      ).subtract(Duration(days: i));
      values.add(findDay(records, day)?.valueOf(metric));
    }
    return fromValues(values);
  }

  /// 基线窗口（用于「再 X 天解锁」）。
  BaselineWindow windowFor(
    List<DailyMetrics> records,
    HealthMetric metric, {
    DateTime? today,
    int windowDays = BaselineStats.requiredSamples,
  }) {
    final DateTime anchor = today ?? DateTime.now();
    final BaselineWindow base = BaselineWindow.endingAt(
      anchor,
      days: windowDays,
    );
    return base.withAvailableDays(
      recordedDays(records, metric, base.start, base.end),
    );
  }

  /// 一段区间内有记录日的均值；没有样本返回 null。
  double? periodAverage(
    List<DailyMetrics> records,
    HealthMetric metric,
    DateTime start,
    DateTime end,
  ) {
    final List<double> samples = <double>[];
    final DateTime from = DateTime(start.year, start.month, start.day);
    final DateTime to = DateTime(end.year, end.month, end.day);
    for (
      DateTime day = from;
      !day.isAfter(to);
      day = day.add(const Duration(days: 1))
    ) {
      final double? value = findDay(records, day)?.valueOf(metric);
      if (value != null) samples.add(value);
    }
    if (samples.isEmpty) return null;
    final double sum = samples.fold(0, (double a, double b) => a + b);
    return sum / samples.length;
  }

  /// 连续满足 [matches] 的天数，从 [today] 往前数。
  int consecutiveDays(
    DateTime today,
    bool Function(DateTime day) matches, {
    int maxDays = 14,
  }) {
    int count = 0;
    for (int i = 0; i < maxDays; i++) {
      final DateTime day = DateTime(
        today.year,
        today.month,
        today.day,
      ).subtract(Duration(days: i));
      if (!matches(day)) break;
      count++;
    }
    return count;
  }

  /// 中位数；空列表返回 0。
  static double _median(List<double> sorted) {
    if (sorted.isEmpty) return 0;
    final int middle = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[middle];
    return (sorted[middle - 1] + sorted[middle]) / 2;
  }
}
