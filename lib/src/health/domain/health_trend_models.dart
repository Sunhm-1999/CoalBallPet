/// 健康领域详情的趋势数据模型。
///
/// 一个 [HealthDomainTrend] 对应详情页当前周期内的柱状图数据。点位按时间
/// 升序排列；值为 null 表示该时间桶还没有数据（例如本周尚未到来的日期、
/// 当天尚未到来的小时），图表不绘制 null 项。
library;

enum HealthTrendPeriod { day, week, month, year }

final class HealthTrendPoint {
  const HealthTrendPoint({required this.start, required this.value});

  /// 时间桶的起点：小时 / 自然日 / 月初。
  final DateTime start;

  /// 桶内汇总值；null 表示该桶暂无数据。
  final double? value;
}

final class HealthDomainTrend {
  const HealthDomainTrend({
    required this.period,
    required this.anchor,
    required this.points,
    required this.cumulative,
  });

  final HealthTrendPeriod period;

  /// 当前周期的起点（日 / 周一 / 月初 / 年初）。
  final DateTime anchor;

  final List<HealthTrendPoint> points;

  /// 日视图的各个小时桶是否按“累计量”相加。
  ///
  /// 运动距离、进食量、睡眠时长、如厕和叫声属于累计型；体重、体温、步态
  /// 对称性属于测量型，日视图用各小时均值代表当天读数。
  final bool cumulative;
}
