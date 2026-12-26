/// 双层基准：内基线（个体历史）与外标准（品种 / 年龄 / 体重）。
///
/// 内基线判「异常」——它自己变了没；外标准判「达标」——它到没到该有的水平。
/// 报告「原因」层要把两列并排，见 docs/health-report-redesign.md §7。
library;

import 'health_common.dart';

/// 个体基线的统计结果：中位数 + 中位绝对偏差（MAD）。
///
/// 用中位数而不是均值，是为了不被单日异常值带偏；MAD 比标准差更能刻画
/// 「平时的波动范围」。
class BaselineStats {
  const BaselineStats({
    required this.sampleCount,
    required this.median,
    required this.mad,
    required this.min,
    required this.max,
  });

  /// 参与统计的有效天数（缺失日不计入）。
  final int sampleCount;

  final double median;
  final double mad;
  final double min;
  final double max;

  /// 基线至少要这么多天才算可用（方案 §3：前 7 天）。
  static const int requiredSamples = 7;

  bool get isReady => sampleCount >= requiredSamples;

  /// 相对基线的比值；基线为 0 时返回 1，避免除零。
  double ratio(double value) => median <= 0 ? 1 : value / median;

  /// 相对基线的百分比变化，-0.45 表示比平时低 45%。
  double changeRate(double value) => ratio(value) - 1;

  /// 是否落在「平时波动」范围内（中位数 ± 1 MAD）。
  bool contains(double value) => (value - median).abs() <= mad + _epsilon;

  static const double _epsilon = 1e-9;
}

/// 外标准的区间：某指标在「该品种、该年龄、该体重」下的正常范围。
class MetricStandard {
  const MetricStandard({required this.min, required this.max});

  final double min;
  final double max;

  bool contains(double value) => value >= min && value <= max;

  double get midpoint => (min + max) / 2;

  /// 值相对区间中点的偏离度，用于「原因」层排序。
  double distanceFromMidpoint(double value) =>
      midpoint <= 0 ? 0 : ((value - midpoint) / midpoint).abs();
}

/// 校准后的品种标准。
///
/// 由 `BreedStandardResolver` 把「品种族 + 年龄档 + 能量等级 + 体重」合成一套
/// 可用区间；`isFallback` 为 true 时说明没有命中具体品种，用的是物种回落值。
class BreedStandard {
  const BreedStandard({
    required this.key,
    required this.label,
    required this.species,
    required this.ageStage,
    required this.energyLevel,
    required this.source,
    required this.isFallback,
    this.weightKg,
    this.steps,
    this.distanceKm,
    this.activeMinutes,
    this.activityCalories,
    this.sleepMinutes,
    this.foodGrams,
    this.waterMl,
    this.feedingSpeed,
    this.gaitSymmetry,
    this.litterCount,
    this.litterDurationMinutes,
    this.urineClumps,
    this.stoolCount,
    this.bodyTemp,
    this.weightKgRange,
  });

  /// 命中的 key：具体品种族名为 `dog.borderCollie`，回落为 `dog.adult`。
  final String key;

  /// 展示用标签（品种族名或「狗狗通用」）。
  final String label;

  final String species;
  final HealthAgeStage ageStage;
  final EnergyLevel energyLevel;
  final String source;
  final bool isFallback;

  /// 用户填写的体重；缺失时进食 / 饮水标准无法换算。
  final double? weightKg;

  final MetricStandard? steps;
  final MetricStandard? distanceKm;
  final MetricStandard? activeMinutes;

  /// 活动热量（千卡）＝体重 × 品种每千克消耗。
  final MetricStandard? activityCalories;
  final MetricStandard? sleepMinutes;
  final MetricStandard? foodGrams;
  final MetricStandard? waterMl;
  final MetricStandard? feedingSpeed;
  final MetricStandard? gaitSymmetry;
  final MetricStandard? litterCount;
  final MetricStandard? litterDurationMinutes;
  final MetricStandard? urineClumps;
  final MetricStandard? stoolCount;

  /// 体温（℃）。
  final MetricStandard? bodyTemp;

  /// 体重（kg），按品种族的常见体重区间。
  final MetricStandard? weightKgRange;

  /// 取某指标的标准区间；没有对应标准返回 null。
  MetricStandard? standardOf(HealthMetricName name) => switch (name) {
    HealthMetricName.steps => steps,
    HealthMetricName.distanceKm => distanceKm,
    HealthMetricName.activeMinutes => activeMinutes,
    HealthMetricName.activityCalories => activityCalories,
    HealthMetricName.sleepMinutes => sleepMinutes,
    HealthMetricName.foodGrams => foodGrams,
    HealthMetricName.waterMl => waterMl,
    HealthMetricName.feedingSpeed => feedingSpeed,
    HealthMetricName.gaitSymmetry => gaitSymmetry,
    HealthMetricName.litterCount => litterCount,
    HealthMetricName.litterDurationMinutes => litterDurationMinutes,
    HealthMetricName.urineClumps => urineClumps,
    HealthMetricName.stoolCount => stoolCount,
    HealthMetricName.bodyTemp => bodyTemp,
    HealthMetricName.weightKg => weightKgRange,
  };
}

/// 需要标准区间的指标（比 [HealthMetric] 多睡眠时长）。
enum HealthMetricName {
  steps,
  distanceKm,
  activeMinutes,

  /// 活动热量（千卡）。
  activityCalories,
  sleepMinutes,
  foodGrams,
  waterMl,
  feedingSpeed,
  gaitSymmetry,
  litterCount,
  litterDurationMinutes,
  urineClumps,
  stoolCount,

  /// 体温（℃）。
  bodyTemp,

  /// 体重（kg）。
  weightKg,
}

/// 基线窗口：滚动 N 天，用于判断「攒够数据没有」。
class BaselineWindow {
  const BaselineWindow({
    required this.start,
    required this.end,
    required this.availableDays,
    required this.requiredDays,
  });

  final DateTime start;
  final DateTime end;

  /// 窗口内有记录的天数。
  final int availableDays;
  final int requiredDays;

  bool get isReady => availableDays >= requiredDays;

  /// 还差几天解锁。
  int get missingDays => isReady ? 0 : requiredDays - availableDays;

  /// 0~1 的进度。
  double get progress =>
      requiredDays <= 0 ? 1 : (availableDays / requiredDays).clamp(0, 1);

  /// 以「今天」为终点、向前 [days] 天的窗口。
  factory BaselineWindow.endingAt(DateTime today, {int days = 7}) {
    final DateTime end = DateTime(today.year, today.month, today.day);
    return BaselineWindow(
      start: end.subtract(Duration(days: days - 1)),
      end: end,
      availableDays: 0,
      requiredDays: days,
    );
  }

  BaselineWindow withAvailableDays(int available) => BaselineWindow(
    start: start,
    end: end,
    availableDays: available,
    requiredDays: requiredDays,
  );
}
