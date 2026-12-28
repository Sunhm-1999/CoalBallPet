/// 健康页使用的只读展示模型。
///
/// 这里只承载“最后一次记录到的实际值”，不做状态判断，也不保存健康结论。
library;

enum HealthHeroLens { petals, rings }

enum HealthDomain {
  exercise,
  feeding,
  sleep,
  weight,
  temperature,
  toilet,
  camera,
  gait,
}

enum HealthDeviceKind { collar, feeder, bed, litterBox, camera }

/// 账号当前有没有某一类设备。
final class HealthDeviceAvailability {
  const HealthDeviceAvailability({
    this.hasCollar = false,
    this.hasFeeder = false,
    this.hasBed = false,
    this.hasLitterBox = false,
    this.hasCamera = false,
  });

  static const none = HealthDeviceAvailability();

  final bool hasCollar;
  final bool hasFeeder;
  final bool hasBed;
  final bool hasLitterBox;
  final bool hasCamera;

  bool supports(HealthDeviceKind kind) => switch (kind) {
    HealthDeviceKind.collar => hasCollar,
    HealthDeviceKind.feeder => hasFeeder,
    HealthDeviceKind.bed => hasBed,
    HealthDeviceKind.litterBox => hasLitterBox,
    HealthDeviceKind.camera => hasCamera,
  };

  bool supportsDomain(HealthDomain domain) => switch (domain) {
    HealthDomain.exercise ||
    HealthDomain.sleep ||
    HealthDomain.temperature ||
    HealthDomain.gait => hasCollar,
    HealthDomain.feeding => hasFeeder,
    HealthDomain.weight => hasBed,
    HealthDomain.toilet => hasLitterBox,
    HealthDomain.camera => hasCamera,
  };
}

/// 三态主卡共用的“今日”口径。
final class HealthTodayMetrics {
  const HealthTodayMetrics({
    this.steps = 0,
    this.distanceKm = 0,
    this.activeMinutes = 0,
    this.calories = 0,
    this.foodGrams = 0,
    this.waterMl = 0,
    this.sleepMinutes = 0,
  });

  static const zero = HealthTodayMetrics();

  final int steps;
  final double distanceKm;
  final int activeMinutes;
  final double calories;
  final double foodGrams;
  final int waterMl;
  final int sleepMinutes;
}

final class HealthExerciseSnapshot {
  const HealthExerciseSnapshot({
    this.distanceKm = 0,
    this.steps = 0,
    this.activeMinutes = 0,
    this.calories = 0,
    this.lastReportedAt,
  });

  static const zero = HealthExerciseSnapshot();

  final double distanceKm;
  final int steps;
  final int activeMinutes;
  final double calories;
  final DateTime? lastReportedAt;
}

final class HealthFeedingSnapshot {
  const HealthFeedingSnapshot({
    this.foodGrams = 0,
    this.waterMl = 0,
    this.mealCount = 0,
    this.speedGramsPerMinute = 0,
    this.lastReportedAt,
  });

  static const zero = HealthFeedingSnapshot();

  final double foodGrams;
  final int waterMl;
  final int mealCount;
  final double speedGramsPerMinute;
  final DateTime? lastReportedAt;
}

final class HealthSleepSnapshot {
  const HealthSleepSnapshot({
    this.durationMinutes = 0,
    this.awakenings = 0,
    this.lastReportedAt,
  });

  static const zero = HealthSleepSnapshot();

  final int durationMinutes;
  final int awakenings;
  final DateTime? lastReportedAt;
}

final class HealthWeightSnapshot {
  const HealthWeightSnapshot({this.weightKg = 0, this.lastReportedAt});

  static const zero = HealthWeightSnapshot();

  final double weightKg;
  final DateTime? lastReportedAt;
}

final class HealthTemperatureSnapshot {
  const HealthTemperatureSnapshot({this.celsius = 0, this.lastReportedAt});

  static const zero = HealthTemperatureSnapshot();

  final double celsius;
  final DateTime? lastReportedAt;
}

final class HealthToiletSnapshot {
  const HealthToiletSnapshot({
    this.boxUses = 0,
    this.dwellMinutes = 0,
    this.urineClumps = 0,
    this.bowelMovements = 0,
    this.lastReportedAt,
  });

  static const zero = HealthToiletSnapshot();

  final int boxUses;
  final int dwellMinutes;
  final int urineClumps;
  final int bowelMovements;
  final DateTime? lastReportedAt;
}

final class HealthCameraSnapshot {
  const HealthCameraSnapshot({
    this.vocalizations = 0,
    this.scratchingMinutes = 0,
    this.vomitingCount = 0,
    this.softStoolCount = 0,
    this.lastReportedAt,
  });

  static const zero = HealthCameraSnapshot();

  final int vocalizations;
  final int scratchingMinutes;
  final int vomitingCount;
  final int softStoolCount;
  final DateTime? lastReportedAt;
}

final class HealthGaitSnapshot {
  const HealthGaitSnapshot({this.symmetryPercent = 0, this.lastReportedAt});

  static const zero = HealthGaitSnapshot();

  final int symmetryPercent;
  final DateTime? lastReportedAt;
}

/// 整个健康概览页的只读快照。
///
/// 头部三态使用 [today]；下方领域卡使用各自的快照，因此卡片允许停留在
/// 上一次有数据的日期。未取得对应数据时所有字段都按 0 展示。
final class HealthOverview {
  const HealthOverview({
    required this.today,
    required this.devices,
    required this.deviceAvailabilityKnown,
    required this.exercise,
    required this.feeding,
    required this.sleep,
    required this.weight,
    required this.temperature,
    required this.toilet,
    required this.camera,
    required this.gait,
  });

  static const empty = HealthOverview(
    today: HealthTodayMetrics.zero,
    devices: HealthDeviceAvailability.none,
    deviceAvailabilityKnown: false,
    exercise: HealthExerciseSnapshot.zero,
    feeding: HealthFeedingSnapshot.zero,
    sleep: HealthSleepSnapshot.zero,
    weight: HealthWeightSnapshot.zero,
    temperature: HealthTemperatureSnapshot.zero,
    toilet: HealthToiletSnapshot.zero,
    camera: HealthCameraSnapshot.zero,
    gait: HealthGaitSnapshot.zero,
  );

  final HealthTodayMetrics today;
  final HealthDeviceAvailability devices;
  final bool deviceAvailabilityKnown;
  final HealthExerciseSnapshot exercise;
  final HealthFeedingSnapshot feeding;
  final HealthSleepSnapshot sleep;
  final HealthWeightSnapshot weight;
  final HealthTemperatureSnapshot temperature;
  final HealthToiletSnapshot toilet;
  final HealthCameraSnapshot camera;
  final HealthGaitSnapshot gait;

  bool showsPromoFor(HealthDomain domain) =>
      deviceAvailabilityKnown && !devices.supportsDomain(domain);
}
