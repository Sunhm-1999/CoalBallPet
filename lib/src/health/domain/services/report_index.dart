/// 逐日记录的查表索引。
///
/// 报告要在 730 天上做逐日遍历：如果每天都用线性查找（`findDay`），一次报告
/// 就是几十万次比较。这里把记录按「天序号」建一次索引，之后按天取值是 O(1)。
library;

import '../entities/daily_metrics.dart';
import '../entities/metric_baseline.dart';
import 'baseline_calculator.dart';

class ReportIndex {
  ReportIndex(List<DailyMetrics> records)
    : _byDay = <int, DailyMetrics>{
        for (final DailyMetrics record in records)
          epochDay(record.date): record,
      };

  final Map<int, DailyMetrics> _byDay;

  /// 把日期压成「自纪元起的天数」，用 UTC 避免夏令时把天数算歪。
  static int epochDay(DateTime day) =>
      DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  /// 只保留年月日，便于和索引比较。
  static DateTime normalize(DateTime day) =>
      DateTime(day.year, day.month, day.day);

  DailyMetrics? at(DateTime day) => _byDay[epochDay(day)];

  /// 某天的值；没有记录返回 null。
  double? valueOf(HealthMetric metric, DateTime day) =>
      at(day)?.valueOf(metric);

  /// [day] 之前 [windowDays] 天（不含当天）的个体基线。
  BaselineStats? baseline(
    HealthMetric metric,
    DateTime day, {
    int windowDays = BaselineStats.requiredSamples,
  }) {
    final List<double?> values = <double?>[
      for (int i = windowDays; i >= 1; i--)
        valueOf(metric, normalize(day).subtract(Duration(days: i))),
    ];
    return const BaselineCalculator().fromValues(values);
  }

  /// [from]–[to] 区间内有记录日的均值；没有样本返回 null。
  double? average(HealthMetric metric, DateTime from, DateTime to) {
    final List<double> samples = valuesBetween(metric, from, to);
    if (samples.isEmpty) return null;
    final double sum = samples.fold(0, (double a, double b) => a + b);
    return sum / samples.length;
  }

  /// 区间内某指标的有效值（按天升序）。
  List<double> valuesBetween(HealthMetric metric, DateTime from, DateTime to) {
    final List<double> samples = <double>[];
    for (
      DateTime day = normalize(from);
      !day.isAfter(normalize(to));
      day = day.add(const Duration(days: 1))
    ) {
      final double? value = valueOf(metric, day);
      if (value != null) samples.add(value);
    }
    return samples;
  }

  /// 区间内某指标有记录的天数。
  int recordedDays(HealthMetric metric, DateTime from, DateTime to) =>
      valuesBetween(metric, from, to).length;
}
