/// 品种标准目录（`assets/data/pet_baselines.json` 的内存形态）。
///
/// 纯数据 + 查表，不含换算；换算在 `BreedStandardResolver`。
library;

import 'health_common.dart';

/// 某物种某年龄档的基础区间，单位为「分钟 / 克每公斤 / 毫升每公斤」。
class SpeciesRange {
  const SpeciesRange({
    required this.activeMinutesMin,
    required this.activeMinutesMax,
    required this.sleepMinutesMin,
    required this.sleepMinutesMax,
    required this.intakeGPerKgMin,
    required this.intakeGPerKgMax,
    required this.waterMlPerKgMin,
    required this.waterMlPerKgMax,
    this.feedingSpeedMin = 0,
    this.feedingSpeedMax = 0,
    this.gaitSymmetryMin = 0,
    this.gaitSymmetryMax = 100,
    this.litterCountMin = 0,
    this.litterCountMax = 0,
    this.litterMinutesMin = 0,
    this.litterMinutesMax = 0,
    this.urineClumpsMin = 0,
    this.urineClumpsMax = 0,
    this.stoolCountMin = 0,
    this.stoolCountMax = 0,
    this.stepsMin = 0,
    this.stepsMax = 0,
    this.distanceKmMin = 0,
    this.distanceKmMax = 0,
    this.activityKcalPerKgMin = 0,
    this.activityKcalPerKgMax = 0,
    this.bodyTempMin = 0,
    this.bodyTempMax = 0,
  });

  final double activeMinutesMin;
  final double activeMinutesMax;
  final double sleepMinutesMin;
  final double sleepMinutesMax;
  final double intakeGPerKgMin;
  final double intakeGPerKgMax;
  final double waterMlPerKgMin;
  final double waterMlPerKgMax;
  final double feedingSpeedMin;
  final double feedingSpeedMax;
  final double gaitSymmetryMin;
  final double gaitSymmetryMax;
  final double litterCountMin;
  final double litterCountMax;
  final double litterMinutesMin;
  final double litterMinutesMax;
  final double urineClumpsMin;
  final double urineClumpsMax;
  final double stoolCountMin;
  final double stoolCountMax;
  final double stepsMin;
  final double stepsMax;
  final double distanceKmMin;
  final double distanceKmMax;

  /// 活动热量：每千克体重每天消耗多少千卡。
  final double activityKcalPerKgMin;
  final double activityKcalPerKgMax;

  /// 体温区间（℃）。
  final double bodyTempMin;
  final double bodyTempMax;
}

/// 品种族条目：能量等级 + 常见体重区间。
class BreedEntry {
  const BreedEntry({
    required this.energyLevel,
    required this.weightKgMin,
    required this.weightKgMax,
  });

  final EnergyLevel energyLevel;
  final double weightKgMin;
  final double weightKgMax;

  bool containsWeight(double? weight) {
    if (weight == null) return false;
    return weight >= weightKgMin && weight <= weightKgMax;
  }
}

class PetBaselineCatalog {
  const PetBaselineCatalog({
    required this.version,
    required this.source,
    required this.species,
    required this.breeds,
    required this.activityFactors,
    required this.sleepFactors,
  });

  final String version;
  final String source;

  /// 物种（cat / dog）→ 年龄档 → 基础区间。
  final Map<String, Map<HealthAgeStage, SpeciesRange>> species;

  /// 物种 → 品种族名 → 条目。
  final Map<String, Map<String, BreedEntry>> breeds;

  final Map<EnergyLevel, double> activityFactors;
  final Map<EnergyLevel, double> sleepFactors;

  SpeciesRange? rangeOf(String speciesName, HealthAgeStage stage) =>
      species[speciesName]?[stage];

  Map<String, BreedEntry> breedsOf(String speciesName) =>
      breeds[speciesName] ?? const <String, BreedEntry>{};

  double activityFactor(EnergyLevel level) => activityFactors[level] ?? 1.0;

  double sleepFactor(EnergyLevel level) => sleepFactors[level] ?? 1.0;
}
