/// 健康摘要使用的只读模型。
///
/// 摘要只描述“当前周期相对上一周期”的变化，不读取今日概览，
/// 也不判断健康状态。比较周期由数据源按可用历史返回，页面不自行推算。
library;

/// 摘要的比较周期。
enum HealthSummaryPeriod {
  /// 数据历史不足两个月：近 7 天对比前 7 天。
  week,

  /// 数据历史超过两个月但不足一年：近 30 天对比前 30 天。
  month,

  /// 数据历史满一年：近 12 个月对比前 12 个月。
  year,
}

/// 摘要展示的日均指标。
enum HealthSummaryMetricKind {
  activeMinutes,
  steps,
  foodGrams,
  waterMl,
  sleepMinutes,
}

/// 单个指标在当前周期 / 上一周期的日均值。
final class HealthSummaryMetric {
  const HealthSummaryMetric({
    required this.kind,
    required this.current,
    required this.previous,
  });

  final HealthSummaryMetricKind kind;
  final double current;
  final double previous;

  /// 相对上一周期的变化百分比；上一周期没有数据时返回 null。
  double? get changePercent {
    if (previous == 0) return null;
    return (current - previous) / previous * 100;
  }
}

/// 独立于今日概览的健康摘要快照。
final class HealthSummary {
  const HealthSummary({required this.period, required this.metrics});

  static const empty = HealthSummary(
    period: HealthSummaryPeriod.week,
    metrics: <HealthSummaryMetric>[],
  );

  final HealthSummaryPeriod period;
  final List<HealthSummaryMetric> metrics;
}
