/// 报告的逐项审计结果：达标率、异常事件、环比。
///
/// 与 [ReportAnalysis]（汇总视图）分开，是为了让文件各自控制在 300 行内；
/// `report_analysis.dart` 会 re-export 本文件，调用方仍只 import 一处。
library;

import 'daily_metrics.dart';
import 'health_common.dart';
import 'health_finding.dart';
import 'metric_baseline.dart';

/// 单个指标在一段周期内的体检结果。
class MetricAudit {
  const MetricAudit({
    required this.metric,
    required this.recordedDays,
    required this.inRangeDays,
    required this.belowDays,
    required this.longestBelowStreak,
    required this.longestBelowEnd,
    this.improvingDays = 0,
    this.standard,
    this.average,
    this.baselineMedian,
  });

  final HealthMetric metric;
  final MetricStandard? standard;

  /// 有记录的天数。
  final int recordedDays;

  /// 落在参考范围内的天数。
  final int inRangeDays;

  /// 低于参考下限的天数。
  final int belowDays;

  /// 连续低于下限的最长天数。
  final int longestBelowStreak;

  /// 那段连续不达标最后一天（用于「8 月 12 日起连续 21 天」）。
  final DateTime? longestBelowEnd;

  /// 明显高于「平时」的天数（单向指标的正向统计）。
  final int improvingDays;

  final double? average;
  final double? baselineMedian;

  bool get hasStandard => standard != null;

  /// 高于参考上限的天数（报告分布条用）。
  int get aboveDays =>
      (recordedDays - inRangeDays - belowDays).clamp(0, 1 << 30);

  /// 达标率：有标准才算，没标准的指标不参与「好不好」的判断。
  double get complianceRate {
    if (!hasStandard || recordedDays == 0) return 0;
    return inRangeDays / recordedDays;
  }

  /// 达标率够不够高（≥80% 且连续掉队不超过一周）。
  bool get isOnTrack => isDoingWell;

  /// 想看好：达标率 80% 以上，且连续不达标没超过一周。
  bool get isDoingWell =>
      hasStandard &&
      recordedDays >= minDaysForVerdict &&
      complianceRate >= 0.8 &&
      longestBelowStreak < 7;

  /// 持续没达标：达标率不到一半，或连续低于下限超过两周。
  bool get isOngoingProblem =>
      hasStandard &&
      recordedDays >= minDaysForVerdict &&
      (complianceRate < 0.5 || longestBelowStreak >= 14);

  /// 有数据但没到「持续没达标」，用于关注项的第二梯队。
  bool get isSlipping =>
      hasStandard &&
      recordedDays >= minDaysForVerdict &&
      !isOngoingProblem &&
      complianceRate < 0.6;

  /// 够不够给「达标率 / 持续未达标」这类结论。
  ///
  /// 只回答这个问题；报告能不能生成由 `minDaysForReport`（3 天）回答。
  static const int minDaysForVerdict = 14;
}

/// 一次异常事件（从历史逐日判定里回溯出来）。
class HealthEvent {
  const HealthEvent({
    required this.date,
    required this.code,
    required this.level,
    this.value,
    this.baseline,
    this.streakDays,
  });

  final DateTime date;
  final FindingCode code;
  final FindingLevel level;
  final double? value;
  final double? baseline;

  /// 这是一段连续异常的第几天；单日事件为 null。
  final int? streakDays;

  /// 合并在同一天同一类事件里用；必须带年份，否则 2 年报告里
  /// 2025 与 2026 的同月同日同类事件会被去重成一条。
  String get key =>
      '${code.name}-${date.year}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// 相对平时的变化率；缺基线返回 null。
  double? get changeRate {
    final double? now = value;
    final double? before = baseline;
    if (now == null || before == null || before <= 0) return null;
    return (now - before) / before;
  }
}

/// 周期对比：本期 vs 上一个同长度周期。
class PeriodDelta {
  const PeriodDelta({
    required this.metric,
    required this.current,
    required this.previous,
    this.previousDays = 0,
  });

  final HealthMetric metric;
  final double? current;
  final double? previous;

  /// 上一期有记录的天数；少于一周的上一期不够稳，不拿来对比。
  final int previousDays;

  /// 变化率；没有上一期数据返回 null。
  double? get changeRate {
    final double? now = current;
    final double? before = previous;
    if (now == null || before == null || before <= 0) return null;
    return (now - before) / before;
  }

  /// 上一期数据不够时行要隐藏（门槛见 `docs/report-ia.md` §6）。
  bool get hasComparison =>
      current != null && changeRate != null && previousDays >= minPreviousDays;

  static const int minPreviousDays = 7;

  /// 绝对变化量。
  double? get change {
    final double? now = current;
    final double? before = previous;
    if (now == null || before == null) return null;
    return now - before;
  }
}

/// 事件的危险等级排序权重（急、重、缓、轻）。
int eventSeverity(FindingLevel level) => switch (level) {
  FindingLevel.urgent => 0,
  FindingLevel.watch => 1,
  FindingLevel.normal => 2,
};

/// 事件对应的指标（报告内的点击要去指标解读页）。
HealthMetric? metricOfFinding(FindingCode code) => switch (code) {
  FindingCode.activityDropLight ||
  FindingCode.activityDropHeavy ||
  FindingCode.longStillness => HealthMetric.activeMinutes,
  FindingCode.intakeDrop ||
  FindingCode.noIntake ||
  FindingCode.mealSkip ||
  FindingCode.dualDrop => HealthMetric.foodGrams,
  FindingCode.sleepSurge ||
  FindingCode.nightWaking => HealthMetric.sleepMinutes,
  FindingCode.gaitAsymmetry => HealthMetric.gaitSymmetry,
  FindingCode.fenceExit => HealthMetric.distanceKm,
  FindingCode.activityUp => HealthMetric.activeMinutes,
  FindingCode.vomit => HealthMetric.vomitCount,
  FindingCode.looseStool => HealthMetric.looseStoolCount,
  FindingCode.fever => HealthMetric.bodyTemp,
  FindingCode.scratchIncrease => HealthMetric.scratchMinutes,
  FindingCode.vocalizationSpike => HealthMetric.vocalizationCount,
  FindingCode.belowStandard || FindingCode.allNormal => null,
};

/// 是否属于「吃」这一维的异常（供建议文案归类）。
bool isIntakeFinding(FindingCode code) =>
    code == FindingCode.intakeDrop ||
    code == FindingCode.noIntake ||
    code == FindingCode.mealSkip ||
    code == FindingCode.dualDrop;

/// 事件的数据可用性：估算事件不进 A 级结论。
bool isUrgentEvent(HealthEvent event) => event.level == FindingLevel.urgent;
