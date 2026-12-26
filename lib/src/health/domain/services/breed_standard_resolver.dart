/// 把「品种 + 年龄档 + 体重」解析成一套可用的标准区间。
///
/// 三级回落（方案 §7.2）：具体品种族 → 物种 × 年龄档 → 物种通用。命中品种
/// 只影响能量等级；进食 / 饮水按体重换算，所以缺体重时这两项没有标准，界面
/// 要提示补档案，而不是拿物种默认值糊弄。
library;

import '../entities/health_common.dart';
import '../entities/metric_baseline.dart';
import '../entities/pet_baseline_catalog.dart';

class BreedStandardQuery {
  const BreedStandardQuery({
    required this.species,
    required this.ageStage,
    this.breedName = '',
    this.weightKg,
  });

  /// `cat` / `dog`。
  final String species;
  final HealthAgeStage ageStage;
  final String breedName;
  final double? weightKg;
}

class BreedStandardResolver {
  const BreedStandardResolver(this.catalog);

  final PetBaselineCatalog catalog;

  BreedStandard resolve(BreedStandardQuery query) {
    final SpeciesRange? range =
        catalog.rangeOf(query.species, query.ageStage) ??
        catalog.rangeOf(query.species, HealthAgeStage.adult);
    final String? family = matchFamily(query.species, query.breedName);
    final BreedEntry? entry = family == null
        ? null
        : catalog.breedsOf(query.species)[family];
    final EnergyLevel energy = entry?.energyLevel ?? EnergyLevel.medium;

    if (range == null) {
      // 连物种级数据都没有：返回只有体重信息的空标准，界面据此降级。
      return BreedStandard(
        key: '${query.species}.${query.ageStage.name}',
        label: family ?? '',
        species: query.species,
        ageStage: query.ageStage,
        energyLevel: energy,
        source: catalog.source,
        isFallback: true,
        weightKg: query.weightKg,
      );
    }

    final double activityFactor = catalog.activityFactor(energy);
    final double sleepFactor = catalog.sleepFactor(energy);
    final MetricStandard active = MetricStandard(
      min: range.activeMinutesMin * activityFactor,
      max: range.activeMinutesMax * activityFactor,
    );
    final MetricStandard sleep = MetricStandard(
      min: range.sleepMinutesMin * sleepFactor,
      max: range.sleepMinutesMax * sleepFactor,
    );
    final double? weight = query.weightKg;
    // 活动热量按体重换算：每千克消耗 × 体重，再按能量等级缩放。
    final MetricStandard? calories =
        weight == null || range.activityKcalPerKgMax <= 0
        ? null
        : MetricStandard(
            min: range.activityKcalPerKgMin * weight * activityFactor,
            max: range.activityKcalPerKgMax * weight * activityFactor,
          );
    // 体温不随年龄缩放；物种区间即可。
    final MetricStandard? bodyTemp = range.bodyTempMax <= 0
        ? null
        : MetricStandard(min: range.bodyTempMin, max: range.bodyTempMax);
    // 体重参考的是品种族的常见区间，没命中品种就不给（物种区间不适用）。
    final MetricStandard? weightRange = entry == null
        ? null
        : MetricStandard(min: entry.weightKgMin, max: entry.weightKgMax);
    final MetricStandard? food = weight == null
        ? null
        : MetricStandard(
            min: range.intakeGPerKgMin * weight,
            max: range.intakeGPerKgMax * weight,
          );
    final MetricStandard? water = weight == null
        ? null
        : MetricStandard(
            min: range.waterMlPerKgMin * weight,
            max: range.waterMlPerKgMax * weight,
          );

    // 喂食速度、步态对称性与排泄三项不随能量等级缩放，直接取物种年龄段区间。
    MetricStandard? rangeOf(double min, double max) =>
        max <= 0 ? null : MetricStandard(min: min, max: max);

    return BreedStandard(
      key: family == null
          ? '${query.species}.${query.ageStage.name}'
          : '${query.species}.$family',
      label: family ?? '',
      species: query.species,
      ageStage: query.ageStage,
      energyLevel: energy,
      source: catalog.source,
      isFallback: family == null,
      weightKg: weight,
      activeMinutes: active,
      activityCalories: calories,
      sleepMinutes: sleep,
      foodGrams: food,
      waterMl: water,
      feedingSpeed: rangeOf(range.feedingSpeedMin, range.feedingSpeedMax),
      gaitSymmetry: rangeOf(range.gaitSymmetryMin, range.gaitSymmetryMax),
      steps: rangeOf(
        range.stepsMin * activityFactor,
        range.stepsMax * activityFactor,
      ),
      distanceKm: rangeOf(
        range.distanceKmMin * activityFactor,
        range.distanceKmMax * activityFactor,
      ),
      litterCount: rangeOf(range.litterCountMin, range.litterCountMax),
      litterDurationMinutes: rangeOf(
        range.litterMinutesMin,
        range.litterMinutesMax,
      ),
      urineClumps: rangeOf(range.urineClumpsMin, range.urineClumpsMax),
      stoolCount: rangeOf(range.stoolCountMin, range.stoolCountMax),
      bodyTemp: bodyTemp,
      weightKgRange: weightRange,
    );
  }

  /// 品种名命中最长的品种族前缀，例如「英国短毛猫-蓝猫-幼猫」→「英国短毛猫」。
  ///
  /// 品种目录里带颜色 / 年龄后缀，所以按「最长前缀」匹配，而不是精确相等。
  String? matchFamily(String species, String breedName) {
    final String name = breedName.trim();
    if (name.isEmpty) return null;
    String? best;
    for (final String family in catalog.breedsOf(species).keys) {
      if (!name.startsWith(family)) continue;
      if (best == null || family.length > best.length) best = family;
    }
    return best;
  }
}
