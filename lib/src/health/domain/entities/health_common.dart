/// 健康域的基础枚举与口径。
///
/// 这里只放「能不能用、可不可信、严不严重」这类判定结果，不放任何用户可见
/// 文案：文案由 presentation 层按枚举映射到 l10n。
library;

/// 数据可信度。
///
/// 与《双设备状态方案》§05 输出层一致：
/// 高 = 双设备 + 满 7 天基线 + 信号同向；中 = 单设备；低 = 新用户 / 多宠 /
/// 设备异常。
enum Confidence {
  high,
  medium,
  low;

  /// 单设备封顶「中」，不满基线一律「低」。
  Confidence cap(Confidence ceiling) => index <= ceiling.index ? this : ceiling;

  static Confidence fromDevices({required int deviceCount}) =>
      deviceCount >= 2 ? Confidence.high : Confidence.medium;
}

/// 某个数据项在界面上的呈现状态。
///
/// 对应方案 §6：有数据 / 攒数据 / 缺设备 / 估算 / 做不了。
enum DataAvailability {
  /// 数据齐全且可信，可以直接进结论。
  available,

  /// 数据在积累，还没到基线天数。
  accumulating,

  /// 缺对应设备，接上才能解锁。
  lockedDevice,

  /// 有数据但是估算值（碗重推算、多宠家庭总等）。
  estimated,

  /// 缺传感器，本期不提供判断。
  unsupported,
}

/// 发现的关注度三档。
///
/// 不下「疾病风险」，只表达「偏离到什么程度、该做什么」。
enum FindingLevel {
  /// 建议尽快处理：急症状态、连续未回升的异常。
  urgent,

  /// 需要留意：偏离基线但未到急症。
  watch,

  /// 正常波动。
  normal,
}

/// 报告顶层结论。
enum ReportVerdict { stable, watch, action }

/// 生理阶段。
///
/// 与 `features/pets` 的 `PetAgeStage` 解耦，由 presentation 层做映射，
/// 避免跨 feature 依赖。
enum HealthAgeStage {
  young,
  adult,
  senior;

  static HealthAgeStage fromAgeYears(int? years) {
    if (years == null) return HealthAgeStage.adult;
    if (years < 1) return HealthAgeStage.young;
    if (years >= 8) return HealthAgeStage.senior;
    return HealthAgeStage.adult;
  }
}

/// 品种能量等级：决定活动量与睡眠目标的缩放系数。
enum EnergyLevel {
  low,
  medium,
  high;

  /// 活动目标倍率。
  double get activityFactor => switch (this) {
    EnergyLevel.low => 0.7,
    EnergyLevel.medium => 1.0,
    EnergyLevel.high => 1.3,
  };

  /// 睡眠目标倍率（越安静睡得越多）。
  double get sleepFactor => switch (this) {
    EnergyLevel.low => 1.1,
    EnergyLevel.medium => 1.0,
    EnergyLevel.high => 0.95,
  };

  static EnergyLevel fromWire(String? value) => switch (value) {
    'low' => EnergyLevel.low,
    'high' => EnergyLevel.high,
    _ => EnergyLevel.medium,
  };
}

/// 数据缺口。报告必须显式列出，不能把缺口当 0。
enum DataGap {
  /// 项圈离线 / 没戴。
  collarOffline,

  /// 喂食器离线 / 出粮失败。
  feederOffline,

  /// 不满基线天数。
  noBaseline,

  /// 摄入为估算值。
  estimatedIntake,

  /// 多宠家庭，摄入无法归属到个体。
  multiPet,

  /// 设备未绑定。
  deviceNotBound,

  /// 缺对应传感器。
  unsupportedSensor,

  /// 档案缺体重，无法换算克/毫升目标。
  missingWeight,
}
