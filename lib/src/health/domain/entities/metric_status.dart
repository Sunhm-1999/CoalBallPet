/// 指标状态：方向 + 程度，而不是一个抽象分数。
///
/// 规则（`docs/health-goal-design.md`）：
/// - 单向指标（步数/距离/活动时长/活动热量/步态）只判下限，高于下限不算异常，
///   明显高于「平时」是「明显提升」，要正向反馈；
/// - 双向指标（进食/饮水/睡眠/体温/体重/如厕）两边都判；
/// - 出区间幅度 ≥20% 或连续 ≥2 天，才从「偏低/偏高」升级为「明显偏低/明显偏高」。
library;

/// 单项指标当前状态。
enum MetricStatus {
  /// 没有记录或没有区间。
  none,

  /// 在健康区间内，且没有明显变化。
  normal,

  /// 明显高于平时（单向指标），正向。
  improving,

  /// 低于下限，但幅度小、未连续。
  low,

  /// 明显偏低：幅度 ≥20% 或连续 ≥2 天。
  clearlyLow,

  /// 高于上限，但幅度小、未连续（只对双向指标出现）。
  high,

  /// 明显偏高：幅度 ≥20% 或连续 ≥2 天。
  clearlyHigh,
}

/// 一次判定的结果，带足够的证据给文案用。
class MetricStatusResult {
  const MetricStatusResult({
    required this.status,
    this.gapValue,
    this.streakDays = 0,
    this.improvingRate,
  });

  final MetricStatus status;

  /// 与区间边界的差（正数，单位同指标）。
  final double? gapValue;

  /// 关注方向上的连续天数。
  final int streakDays;

  /// 相对「平时」的提升比例，0.18 表示多 18%。
  final double? improvingRate;

  /// 需要用户注意。
  bool get needsAttention =>
      status == MetricStatus.low ||
      status == MetricStatus.clearlyLow ||
      status == MetricStatus.high ||
      status == MetricStatus.clearlyHigh;

  /// 值得表扬。
  bool get isPositive => status == MetricStatus.improving;
}
