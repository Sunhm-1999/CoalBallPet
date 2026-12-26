/// 逐日健康记录与指标枚举。
///
/// 字段为 null 表示「当天该项没有记录」，与「记录为 0」严格区分：缺失不能
/// 按 0 参与统计（《双设备状态方案》§06 数据红线的要求）。
///
/// 22 个指标分五组来源：项圈（活动/睡眠/步态/**体温**）、喂食器（进食/速度）、
/// 饮水机、猫砂盆、**摄像头**（呕吐/软便/抓挠/叫声）、**手动**（体重）。
library;

/// 可由设备、摄像头或用户录入的指标。
enum HealthMetric {
  steps,
  distanceKm,
  activeMinutes,

  /// 活动热量（千卡），由步数 × 品种消耗均值 × 体重推算。
  activityCalories,
  foodGrams,
  waterMl,
  meals,
  feedingSpeed,
  waterCount,
  sleepMinutes,
  nightAwakeCount,
  gaitSymmetry,
  litterCount,
  litterDurationMinutes,
  urineClumps,
  stoolCount,

  /// 体温（℃），项圈上报。
  bodyTemp,

  /// 体重（kg），用户手动填写。
  weightKg,

  /// 呕吐次数，摄像头抓拍。
  vomitCount,

  /// 软便次数，摄像头抓拍。
  looseStoolCount,

  /// 叫声次数，摄像头麦克风。
  vocalizationCount,

  /// 抓挠时长（分钟），摄像头抓拍。
  scratchMinutes;

  /// 是否属于「吃」这一维。
  bool get isIntake => this == foodGrams || this == waterMl || this == meals;

  /// 是否属于「动」这一维。
  bool get isActivity =>
      this == steps ||
      this == distanceKm ||
      this == activeMinutes ||
      this == activityCalories;

  /// 是否属于「睡」这一维。
  bool get isSleep => this == sleepMinutes || this == nightAwakeCount;

  /// 是否属于「如厕」这一维。
  bool get isExcretion =>
      this == litterCount ||
      this == litterDurationMinutes ||
      this == urineClumps ||
      this == stoolCount;

  /// 体征：体温与体重。
  bool get isVital => this == bodyTemp || this == weightKg;

  /// 消化：呕吐与软便（摄像头）。
  bool get isDigestive => this == vomitCount || this == looseStoolCount;

  /// 行为与皮肤：叫声与抓挠（摄像头）。
  bool get isBehavior => this == vocalizationCount || this == scratchMinutes;

  /// 单向指标：只判下限，越高越好（高于下限不算异常）。
  bool get isOneSided =>
      this == steps ||
      this == distanceKm ||
      this == activeMinutes ||
      this == activityCalories ||
      this == gaitSymmetry;

  /// 次数类指标：差 1 次不算异常，判定时要额外要求绝对差。
  bool get isCount =>
      this == meals ||
      this == waterCount ||
      this == nightAwakeCount ||
      this == litterCount ||
      this == urineClumps ||
      this == stoolCount ||
      this == vomitCount ||
      this == looseStoolCount ||
      this == vocalizationCount;
}

/// 某一天的记录。
class DailyMetrics {
  const DailyMetrics({
    required this.date,
    this.steps,
    this.distanceKm,
    this.activeMinutes,
    this.activityCalories,
    this.foodGrams,
    this.waterMl,
    this.meals,
    this.feedingSpeed,
    this.waterCount,
    this.sleepMinutes,
    this.nightAwakeCount,
    this.gaitSymmetry,
    this.litterCount,
    this.litterDurationMinutes,
    this.urineClumps,
    this.stoolCount,
    this.bodyTempC,
    this.weightKg,
    this.vomitCount,
    this.looseStoolCount,
    this.vocalizationCount,
    this.scratchMinutes,
    this.estimated = false,
  });

  final DateTime date;
  final int? steps;
  final double? distanceKm;
  final int? activeMinutes;

  /// 活动热量（千卡）。
  final int? activityCalories;
  final int? foodGrams;
  final int? waterMl;
  final int? meals;

  /// 单餐平均进食速度（g/min）。
  final double? feedingSpeed;

  /// 饮水次数。
  final int? waterCount;

  /// 睡眠时长（分钟）。
  final int? sleepMinutes;

  /// 夜间醒来次数。
  final int? nightAwakeCount;

  /// 步态左右对称性（百分比）。
  final double? gaitSymmetry;

  /// 如厕次数。
  final int? litterCount;

  /// 如厕总停留时长（分钟）。
  final int? litterDurationMinutes;

  /// 尿团数量。
  final int? urineClumps;

  /// 排便次数。
  final int? stoolCount;

  /// 体温（℃）。
  final double? bodyTempC;

  /// 体重（kg，手动填写）。
  final double? weightKg;

  /// 呕吐次数。
  final int? vomitCount;

  /// 软便次数。
  final int? looseStoolCount;

  /// 叫声次数（摄像头麦克风）。
  final int? vocalizationCount;

  /// 抓挠时长（分钟，摄像头）。
  final int? scratchMinutes;

  /// 该日数据是否为估算值（碗重推算 / 多宠家庭总）。
  final bool estimated;

  bool get hasAnyRecord =>
      HealthMetric.values.any((HealthMetric metric) => valueOf(metric) != null);

  /// 取某个指标的值；无记录返回 null。
  double? valueOf(HealthMetric metric) => switch (metric) {
    HealthMetric.steps => steps?.toDouble(),
    HealthMetric.distanceKm => distanceKm,
    HealthMetric.activeMinutes => activeMinutes?.toDouble(),
    HealthMetric.activityCalories => activityCalories?.toDouble(),
    HealthMetric.foodGrams => foodGrams?.toDouble(),
    HealthMetric.waterMl => waterMl?.toDouble(),
    HealthMetric.meals => meals?.toDouble(),
    HealthMetric.feedingSpeed => feedingSpeed,
    HealthMetric.waterCount => waterCount?.toDouble(),
    HealthMetric.sleepMinutes => sleepMinutes?.toDouble(),
    HealthMetric.nightAwakeCount => nightAwakeCount?.toDouble(),
    HealthMetric.gaitSymmetry => gaitSymmetry,
    HealthMetric.litterCount => litterCount?.toDouble(),
    HealthMetric.litterDurationMinutes => litterDurationMinutes?.toDouble(),
    HealthMetric.urineClumps => urineClumps?.toDouble(),
    HealthMetric.stoolCount => stoolCount?.toDouble(),
    HealthMetric.bodyTemp => bodyTempC,
    HealthMetric.weightKg => weightKg,
    HealthMetric.vomitCount => vomitCount?.toDouble(),
    HealthMetric.looseStoolCount => looseStoolCount?.toDouble(),
    HealthMetric.vocalizationCount => vocalizationCount?.toDouble(),
    HealthMetric.scratchMinutes => scratchMinutes?.toDouble(),
  };

  DailyMetrics copyWith({
    int? steps,
    double? distanceKm,
    int? activeMinutes,
    int? activityCalories,
    int? foodGrams,
    int? waterMl,
    int? meals,
    double? feedingSpeed,
    int? waterCount,
    int? sleepMinutes,
    int? nightAwakeCount,
    double? gaitSymmetry,
    int? litterCount,
    int? litterDurationMinutes,
    int? urineClumps,
    int? stoolCount,
    double? bodyTempC,
    double? weightKg,
    int? vomitCount,
    int? looseStoolCount,
    int? vocalizationCount,
    int? scratchMinutes,
    bool? estimated,
  }) {
    return DailyMetrics(
      date: date,
      steps: steps ?? this.steps,
      distanceKm: distanceKm ?? this.distanceKm,
      activeMinutes: activeMinutes ?? this.activeMinutes,
      activityCalories: activityCalories ?? this.activityCalories,
      foodGrams: foodGrams ?? this.foodGrams,
      waterMl: waterMl ?? this.waterMl,
      meals: meals ?? this.meals,
      feedingSpeed: feedingSpeed ?? this.feedingSpeed,
      waterCount: waterCount ?? this.waterCount,
      sleepMinutes: sleepMinutes ?? this.sleepMinutes,
      nightAwakeCount: nightAwakeCount ?? this.nightAwakeCount,
      gaitSymmetry: gaitSymmetry ?? this.gaitSymmetry,
      litterCount: litterCount ?? this.litterCount,
      litterDurationMinutes:
          litterDurationMinutes ?? this.litterDurationMinutes,
      urineClumps: urineClumps ?? this.urineClumps,
      stoolCount: stoolCount ?? this.stoolCount,
      bodyTempC: bodyTempC ?? this.bodyTempC,
      weightKg: weightKg ?? this.weightKg,
      vomitCount: vomitCount ?? this.vomitCount,
      looseStoolCount: looseStoolCount ?? this.looseStoolCount,
      vocalizationCount: vocalizationCount ?? this.vocalizationCount,
      scratchMinutes: scratchMinutes ?? this.scratchMinutes,
      estimated: estimated ?? this.estimated,
    );
  }
}
