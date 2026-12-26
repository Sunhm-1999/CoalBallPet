import 'dart:convert';

import 'package:flutter/services.dart';

import '../../domain/entities/health_common.dart';
import '../../domain/entities/pet_baseline_catalog.dart';

/// 读取打包的品种标准表。
///
/// 数据文件在 `assets/data/pet_baselines.json`，只读、随版本更新；换权威数据
/// 时只改这个文件与 `version`，不动代码。
class PetBaselineLocalDataSource {
  const PetBaselineLocalDataSource();

  static const String assetPath = 'assets/data/pet_baselines.json';

  Future<PetBaselineCatalog> load() async {
    final String raw = await rootBundle.loadString(assetPath);
    return decode(raw);
  }

  /// 解析 JSON 文本。抽成独立方法方便以后换成远程配置。
  PetBaselineCatalog decode(String raw) {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('pet_baselines.json 根节点不是对象');
    }
    return PetBaselineCatalog(
      version: decoded['version'] as String? ?? '0',
      source: decoded['source'] as String? ?? '',
      species: _species(decoded['species']),
      breeds: _breeds(decoded['breeds']),
      activityFactors: _factors(decoded['energyFactors'], 'activity'),
      sleepFactors: _factors(decoded['energyFactors'], 'sleep'),
    );
  }

  Map<String, Map<HealthAgeStage, SpeciesRange>> _species(Object? raw) {
    final Map<String, Map<HealthAgeStage, SpeciesRange>> result =
        <String, Map<HealthAgeStage, SpeciesRange>>{};
    if (raw is! Map<String, dynamic>) return result;
    raw.forEach((String speciesName, dynamic stages) {
      if (stages is! Map<String, dynamic>) return;
      final Map<HealthAgeStage, SpeciesRange> byStage =
          <HealthAgeStage, SpeciesRange>{};
      stages.forEach((String stageName, dynamic value) {
        final HealthAgeStage? stage = _stage(stageName);
        if (stage == null || value is! Map<String, dynamic>) return;
        byStage[stage] = SpeciesRange(
          activeMinutesMin: _pair(value['activeMinutes'], 0),
          activeMinutesMax: _pair(value['activeMinutes'], 1),
          sleepMinutesMin: _pair(value['sleepMinutes'], 0),
          sleepMinutesMax: _pair(value['sleepMinutes'], 1),
          intakeGPerKgMin: _pair(value['intakeGPerKg'], 0),
          intakeGPerKgMax: _pair(value['intakeGPerKg'], 1),
          waterMlPerKgMin: _pair(value['waterMlPerKg'], 0),
          waterMlPerKgMax: _pair(value['waterMlPerKg'], 1),
          feedingSpeedMin: _pair(value['feedingSpeed'], 0),
          feedingSpeedMax: _pair(value['feedingSpeed'], 1),
          gaitSymmetryMin: _pair(value['gaitSymmetry'], 0),
          gaitSymmetryMax: _pair(value['gaitSymmetry'], 1),
          litterCountMin: _pair(value['litterCount'], 0),
          litterCountMax: _pair(value['litterCount'], 1),
          litterMinutesMin: _pair(value['litterMinutes'], 0),
          litterMinutesMax: _pair(value['litterMinutes'], 1),
          urineClumpsMin: _pair(value['urineClumps'], 0),
          urineClumpsMax: _pair(value['urineClumps'], 1),
          stoolCountMin: _pair(value['stoolCount'], 0),
          stoolCountMax: _pair(value['stoolCount'], 1),
          stepsMin: _pair(value['steps'], 0),
          stepsMax: _pair(value['steps'], 1),
          distanceKmMin: _pair(value['distanceKm'], 0),
          distanceKmMax: _pair(value['distanceKm'], 1),
          activityKcalPerKgMin: _pair(value['activityKcalPerKg'], 0),
          activityKcalPerKgMax: _pair(value['activityKcalPerKg'], 1),
          bodyTempMin: _pair(value['bodyTempC'], 0),
          bodyTempMax: _pair(value['bodyTempC'], 1),
        );
      });
      result[speciesName] = byStage;
    });
    return result;
  }

  Map<String, Map<String, BreedEntry>> _breeds(Object? raw) {
    final Map<String, Map<String, BreedEntry>> result =
        <String, Map<String, BreedEntry>>{};
    if (raw is! Map<String, dynamic>) return result;
    raw.forEach((String speciesName, dynamic entries) {
      if (entries is! Map<String, dynamic>) return;
      result[speciesName] = <String, BreedEntry>{
        for (final MapEntry<String, dynamic> entry in entries.entries)
          if (entry.value case final Map<String, dynamic> value)
            entry.key: BreedEntry(
              energyLevel: EnergyLevel.fromWire(
                value['energyLevel'] as String?,
              ),
              weightKgMin: _pair(value['weightKg'], 0),
              weightKgMax: _pair(value['weightKg'], 1),
            ),
      };
    });
    return result;
  }

  Map<EnergyLevel, double> _factors(Object? raw, String kind) {
    if (raw is! Map<String, dynamic>) return <EnergyLevel, double>{};
    final Object? group = raw[kind];
    if (group is! Map<String, dynamic>) return <EnergyLevel, double>{};
    return <EnergyLevel, double>{
      for (final EnergyLevel level in EnergyLevel.values)
        if (group[level.name] is num)
          level: (group[level.name] as num).toDouble(),
    };
  }

  static HealthAgeStage? _stage(String name) => switch (name) {
    'young' => HealthAgeStage.young,
    'adult' => HealthAgeStage.adult,
    'senior' => HealthAgeStage.senior,
    _ => null,
  };

  static double _pair(Object? raw, int index) {
    if (raw is List<dynamic> && raw.length > index) {
      final Object? value = raw[index];
      if (value is num) return value.toDouble();
    }
    return 0;
  }
}
