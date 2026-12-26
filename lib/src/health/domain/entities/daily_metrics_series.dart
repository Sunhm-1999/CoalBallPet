/// 逐日记录的查询与序列工具。
///
/// 与实体分开，是为了让 `daily_metrics.dart` 只放「一天长什么样」；这里是
/// 「一段时间里的某指标怎么取」。
library;

import 'daily_metrics.dart';

/// 取某一天的记录；没有返回 null。
DailyMetrics? findDay(List<DailyMetrics> records, DateTime day) {
  for (final DailyMetrics record in records) {
    if (record.date.year == day.year &&
        record.date.month == day.month &&
        record.date.day == day.day) {
      return record;
    }
  }
  return null;
}

/// 某指标最近 [days] 天的逐日值（无记录为 null）。
///
/// 返回值按时间升序，最后一项是今天。
List<(DateTime, double?)> metricSeries(
  List<DailyMetrics> records,
  HealthMetric metric,
  int days, {
  DateTime? today,
}) {
  final DateTime anchor = today ?? DateTime.now();
  final DateTime end = DateTime(anchor.year, anchor.month, anchor.day);
  final List<(DateTime, double?)> result = <(DateTime, double?)>[];
  for (int i = days - 1; i >= 0; i--) {
    final DateTime day = end.subtract(Duration(days: i));
    final double? value = findDay(records, day)?.valueOf(metric);
    result.add((day, value));
  }
  return result;
}

/// 一段日期区间内「有记录」的天数。
int recordedDays(
  List<DailyMetrics> records,
  HealthMetric metric,
  DateTime start,
  DateTime end,
) {
  int count = 0;
  final DateTime from = DateTime(start.year, start.month, start.day);
  final DateTime to = DateTime(end.year, end.month, end.day);
  for (
    DateTime day = from;
    !day.isAfter(to);
    day = day.add(const Duration(days: 1))
  ) {
    if (findDay(records, day)?.valueOf(metric) != null) count++;
  }
  return count;
}
