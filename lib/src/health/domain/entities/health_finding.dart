/// 报告与状态卡片里的一条「发现」。
///
/// 只携带判定结果与数值，不带文案：文案由 presentation 按 [FindingCode] 映射
/// 到 l10n。每条发现必须凑齐方案 §5.3 的六件套：
/// 指标 / 当前值 vs 基线 / 持续时长 / 触发次数 / 下一步 / 置信度 + 缺口。
library;

import 'daily_metrics.dart';
import 'health_common.dart';

/// 发现类型。命名对应《双设备状态方案》§05 判定规则的输出。
enum FindingCode {
  /// 活动比基线低 20%~50%（D3 活动偏少）。
  activityDropLight,

  /// 活动比基线低 50% 以上（D4）。
  activityDropHeavy,

  /// 日摄入低于基线 70%（食欲下降）。
  intakeDrop,

  /// 吃动双降：活动低 50% 且摄入低 30%，连续 2 天（D5）。
  dualDrop,

  /// 睡眠比基线高 30% 以上（D4 伴随信号）。
  sleepSurge,

  /// 夜间醒来次数超过基线 2 倍（D8）。
  nightWaking,

  /// 餐次间隔超过 14 小时（漏餐）。
  mealSkip,

  /// 连续静止超过 2 小时（D7 久卧）。
  longStillness,

  /// 围栏外超过 5 分钟（D7）。
  fenceExit,

  /// 长时间不食：猫 24h / 狗 48h（D7）。
  noIntake,

  /// 步态对称性异常（D6）。
  gaitAsymmetry,

  /// 活动高于基线 30% 以上（正向）。
  activityUp,

  /// 低于品种/年龄参考范围（外标准）。
  belowStandard,

  /// 摄像头抓到呕吐。
  vomit,

  /// 摄像头抓到软便。
  looseStool,

  /// 体温高于正常区间。
  fever,

  /// 抓挠时长明显高于平时（皮肤/瘙痒）。
  scratchIncrease,

  /// 叫声次数明显高于平时（分离焦虑/环境变化）。
  vocalizationSpike,

  /// 各维度都在正常范围（正向）。
  allNormal,
}

/// 发现对应的维度，供排序与图标映射。
enum FindingDimension { activity, sleep, intake, safety, gait, vitals, skin }

/// 一条发现。
class HealthFinding {
  const HealthFinding({
    required this.code,
    required this.level,
    required this.dimension,
    required this.confidence,
    this.metric,
    this.currentValue,
    this.baselineValue,
    this.consecutiveDays = 0,
    this.occurrences = 0,
    this.gaps = const <DataGap>[],
  });

  final FindingCode code;
  final FindingLevel level;
  final FindingDimension dimension;
  final Confidence confidence;

  /// 关联指标；安全类事件为 null。
  final HealthMetric? metric;

  final double? currentValue;
  final double? baselineValue;

  /// 连续满足条件的天数。
  final int consecutiveDays;

  /// 本期触发次数（事件类用）。
  final int occurrences;

  /// 这条结论成立时的数据缺口。
  final List<DataGap> gaps;

  /// 相对基线的变化率；缺数值时返回 null。
  double? get changeRate {
    final double? current = currentValue;
    final double? baseline = baselineValue;
    if (current == null || baseline == null || baseline <= 0) return null;
    return (current - baseline) / baseline;
  }

  /// 是否属于「需要行动」的发现。
  bool get needsAction => level == FindingLevel.urgent;

  /// 排序权重：急症优先，其次是维度顺序，最后是偏离幅度。
  int get sortKey => switch (level) {
    FindingLevel.urgent => 0,
    FindingLevel.watch => 1,
    FindingLevel.normal => 2,
  };
}

/// 排序：按等级、维度、偏离幅度（大的在前）。
List<HealthFinding> sortFindings(List<HealthFinding> findings) {
  final List<HealthFinding> sorted = List<HealthFinding>.of(findings);
  sorted.sort((HealthFinding a, HealthFinding b) {
    final int byLevel = a.sortKey.compareTo(b.sortKey);
    if (byLevel != 0) return byLevel;
    final int byDimension = a.dimension.index.compareTo(b.dimension.index);
    if (byDimension != 0) return byDimension;
    final double aRate = (a.changeRate ?? 0).abs();
    final double bRate = (b.changeRate ?? 0).abs();
    return bRate.compareTo(aRate);
  });
  return sorted;
}
