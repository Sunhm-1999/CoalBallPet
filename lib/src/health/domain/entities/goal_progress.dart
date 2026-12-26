/// 每日目标的完成情况（报告「目标完成」块用）。
///
/// 目标由用户设置，默认取健康区间下限；报告只用它算完成度，不参与健康判定。
library;

import 'daily_metrics.dart';

/// 单项指标的完成情况。
class GoalMetricProgress {
  const GoalMetricProgress({
    required this.metric,
    required this.goal,
    required this.recordedDays,
    required this.achievedDays,
    required this.exceededDays,
    required this.longestStreak,
    this.best,
    this.average,
  });

  final HealthMetric metric;

  /// 当前目标（用户设的或区间下限）。
  final double goal;

  final int recordedDays;

  /// 达到目标的天数（≥ 目标）。
  final int achievedDays;

  /// 超额完成的天数（≥ 目标 × 1.2）。
  final int exceededDays;

  /// 连续达标的最长天数。
  final int longestStreak;

  /// 周期内最高的一次。
  final double? best;

  final double? average;

  double get rate => recordedDays == 0 ? 0 : achievedDays / recordedDays;

  /// 最高一次相当于目标的几倍。
  double? get bestRatio {
    final double? value = best;
    if (value == null || goal <= 0) return null;
    return value / goal;
  }

  bool get hasData => recordedDays > 0;
}

/// 一份报告里的全部目标完成情况。
class GoalProgress {
  const GoalProgress({required this.metrics});

  final List<GoalMetricProgress> metrics;

  List<GoalMetricProgress> get withData => <GoalMetricProgress>[
    for (final GoalMetricProgress item in metrics)
      if (item.hasData) item,
  ];

  int get recordedDays => _sum((GoalMetricProgress m) => m.recordedDays);

  int get achievedDays => _sum((GoalMetricProgress m) => m.achievedDays);

  int get exceededDays => _sum((GoalMetricProgress m) => m.exceededDays);

  /// 达成率：所有目标项按天汇总。
  double get rate => recordedDays == 0 ? 0 : achievedDays / recordedDays;

  bool get isEmpty => withData.isEmpty;

  /// 连续达标最长的那一项（用户最想被夸的那个）。
  GoalMetricProgress? get bestStreak {
    GoalMetricProgress? best;
    for (final GoalMetricProgress item in withData) {
      if (best == null || item.longestStreak > best.longestStreak) best = item;
    }
    return best;
  }

  int _sum(int Function(GoalMetricProgress) pick) =>
      metrics.fold(0, (int sum, GoalMetricProgress m) => sum + pick(m));

  /// 超额判定阈值：达到目标的 1.2 倍。
  static const double exceedRatio = 1.2;
}
