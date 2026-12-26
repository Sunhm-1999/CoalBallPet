/// 指标在界面上的名称、单位、图标与配色。
///
/// 所有用户可见文案走 l10n；这里只做枚举到资源的映射，避免每个卡片里再写一遍
/// switch。
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/health_common.dart';
import '../../domain/entities/metric_baseline.dart';

extension HealthMetricDisplay on HealthMetric {
  String label(AppLocalizations l10n) => switch (this) {
    HealthMetric.steps => l10n.healthMetricSteps,
    HealthMetric.distanceKm => l10n.healthMetricDistance,
    HealthMetric.activeMinutes => l10n.healthMetricActiveMinutes,
    HealthMetric.activityCalories => l10n.healthMetricCalories,
    HealthMetric.foodGrams => l10n.healthMetricFood,
    HealthMetric.waterMl => l10n.healthMetricWater,
    HealthMetric.meals => l10n.healthMetricMeals,
    HealthMetric.sleepMinutes => l10n.healthMetricSleep,
    HealthMetric.nightAwakeCount => l10n.healthMetricNightAwake,
    HealthMetric.feedingSpeed => l10n.healthMetricFeedingSpeed,
    HealthMetric.waterCount => l10n.healthMetricWaterCount,
    HealthMetric.gaitSymmetry => l10n.healthMetricGait,
    HealthMetric.litterCount => l10n.healthMetricLitter,
    HealthMetric.litterDurationMinutes => l10n.healthMetricLitterDuration,
    HealthMetric.urineClumps => l10n.healthMetricUrine,
    HealthMetric.stoolCount => l10n.healthMetricStool,
    HealthMetric.bodyTemp => l10n.healthMetricBodyTemp,
    HealthMetric.weightKg => l10n.healthMetricWeight,
    HealthMetric.vomitCount => l10n.healthMetricVomit,
    HealthMetric.looseStoolCount => l10n.healthMetricLooseStool,
    HealthMetric.vocalizationCount => l10n.healthMetricVocalization,
    HealthMetric.scratchMinutes => l10n.healthMetricScratch,
  };

  String unit(AppLocalizations l10n) => switch (this) {
    HealthMetric.steps => l10n.healthUnitSteps,
    HealthMetric.distanceKm => l10n.healthUnitKm,
    HealthMetric.activeMinutes => l10n.healthUnitMinutes,
    HealthMetric.foodGrams => l10n.healthUnitGram,
    HealthMetric.waterMl => l10n.healthUnitMl,
    HealthMetric.meals => l10n.healthUnitTimes,
    HealthMetric.sleepMinutes => l10n.healthUnitHours,
    HealthMetric.nightAwakeCount => l10n.healthUnitTimes,
    HealthMetric.feedingSpeed => l10n.healthUnitGramPerMin,
    HealthMetric.waterCount => l10n.healthUnitTimes,
    HealthMetric.gaitSymmetry => l10n.healthUnitPercent,
    HealthMetric.litterCount => l10n.healthUnitTimes,
    HealthMetric.litterDurationMinutes => l10n.healthUnitMinutes,
    HealthMetric.urineClumps => l10n.healthUnitPieces,
    HealthMetric.stoolCount => l10n.healthUnitTimes,
    HealthMetric.activityCalories => l10n.healthUnitKcal,
    HealthMetric.bodyTemp => l10n.healthUnitCelsius,
    HealthMetric.weightKg => l10n.healthUnitKg,
    HealthMetric.vomitCount => l10n.healthUnitTimes,
    HealthMetric.looseStoolCount => l10n.healthUnitTimes,
    HealthMetric.vocalizationCount => l10n.healthUnitTimes,
    HealthMetric.scratchMinutes => l10n.healthUnitMinutes,
  };

  /// 展示时除以的比例：睡眠按分钟存储，界面按小时展示。
  double get displayScale => this == HealthMetric.sleepMinutes ? 60 : 1;

  /// 小数位：步数、次数、克、毫升一律整数；距离与速度保留一位。
  int get decimals => switch (this) {
    HealthMetric.distanceKm ||
    HealthMetric.feedingSpeed ||
    HealthMetric.sleepMinutes ||
    HealthMetric.bodyTemp ||
    HealthMetric.weightKg => 1,
    _ => 0,
  };

  IconData get icon => switch (this) {
    HealthMetric.steps => LucideIcons.footprints,
    HealthMetric.distanceKm => LucideIcons.route,
    HealthMetric.activeMinutes => LucideIcons.timer,
    HealthMetric.foodGrams => LucideIcons.utensils,
    HealthMetric.waterMl => LucideIcons.droplet,
    HealthMetric.meals => LucideIcons.clock,
    HealthMetric.sleepMinutes => LucideIcons.moonStar,
    HealthMetric.nightAwakeCount => LucideIcons.moon,
    HealthMetric.feedingSpeed => LucideIcons.gauge,
    HealthMetric.waterCount => LucideIcons.droplet,
    HealthMetric.gaitSymmetry => LucideIcons.accessibility,
    HealthMetric.litterCount => LucideIcons.pawPrint,
    HealthMetric.litterDurationMinutes => LucideIcons.hourglass,
    HealthMetric.urineClumps => LucideIcons.droplet,
    HealthMetric.stoolCount => LucideIcons.scatterChart,
    HealthMetric.activityCalories => LucideIcons.flame,
    HealthMetric.bodyTemp => LucideIcons.thermometer,
    HealthMetric.weightKg => LucideIcons.weight,
    HealthMetric.vomitCount => LucideIcons.thermometer,
    HealthMetric.looseStoolCount => LucideIcons.chartPie,
    HealthMetric.vocalizationCount => LucideIcons.audioLines,
    HealthMetric.scratchMinutes => LucideIcons.hand,
  };

  /// 这一项的数据来自哪台设备。
  String sourceDevice(AppLocalizations l10n) => switch (this) {
    HealthMetric.steps ||
    HealthMetric.distanceKm ||
    HealthMetric.activeMinutes ||
    HealthMetric.sleepMinutes ||
    HealthMetric.nightAwakeCount ||
    HealthMetric.gaitSymmetry => l10n.deviceCollar,
    HealthMetric.foodGrams || HealthMetric.meals => l10n.deviceFeeder,
    HealthMetric.waterMl || HealthMetric.waterCount => l10n.deviceFountain,
    HealthMetric.litterCount ||
    HealthMetric.litterDurationMinutes ||
    HealthMetric.urineClumps ||
    HealthMetric.stoolCount => l10n.deviceLitterBox,
    HealthMetric.feedingSpeed => l10n.deviceFeeder,
    HealthMetric.activityCalories || HealthMetric.bodyTemp => l10n.deviceCollar,
    HealthMetric.weightKg => l10n.deviceManual,
    HealthMetric.vomitCount ||
    HealthMetric.looseStoolCount ||
    HealthMetric.vocalizationCount ||
    HealthMetric.scratchMinutes => l10n.deviceCamera,
  };

  /// 该指标对应的品种标准项；没有标准的返回 null。
  static HealthMetricName? standardNameOf(HealthMetric metric) =>
      switch (metric) {
        HealthMetric.steps => HealthMetricName.steps,
        HealthMetric.distanceKm => HealthMetricName.distanceKm,
        HealthMetric.activeMinutes => HealthMetricName.activeMinutes,
        HealthMetric.sleepMinutes => HealthMetricName.sleepMinutes,
        HealthMetric.foodGrams => HealthMetricName.foodGrams,
        HealthMetric.waterMl => HealthMetricName.waterMl,
        HealthMetric.feedingSpeed => HealthMetricName.feedingSpeed,
        HealthMetric.gaitSymmetry => HealthMetricName.gaitSymmetry,
        HealthMetric.litterCount => HealthMetricName.litterCount,
        HealthMetric.litterDurationMinutes =>
          HealthMetricName.litterDurationMinutes,
        HealthMetric.urineClumps => HealthMetricName.urineClumps,
        HealthMetric.stoolCount => HealthMetricName.stoolCount,
        HealthMetric.meals ||
        HealthMetric.waterCount ||
        HealthMetric.nightAwakeCount ||
        HealthMetric.vomitCount ||
        HealthMetric.looseStoolCount ||
        HealthMetric.vocalizationCount ||
        HealthMetric.scratchMinutes => null,
        HealthMetric.activityCalories => HealthMetricName.activityCalories,
        HealthMetric.bodyTemp => HealthMetricName.bodyTemp,
        HealthMetric.weightKg => HealthMetricName.weightKg,
      };

  Color get color => switch (this) {
    HealthMetric.steps => HealthReportColors.homeAccentGreen,
    HealthMetric.distanceKm => HealthReportColors.homeAccentOrange,
    HealthMetric.activeMinutes => HealthReportColors.homeAccentBlue,
    HealthMetric.foodGrams => HealthReportColors.homeAccentApricot,
    HealthMetric.waterMl => HealthReportColors.homeAccentSky,
    HealthMetric.meals => HealthReportColors.welcomeAccent,
    HealthMetric.sleepMinutes => HealthReportColors.homeAccentPurple,
    HealthMetric.nightAwakeCount => HealthReportColors.homeAccentPink,
    HealthMetric.feedingSpeed => HealthReportColors.homeAccentOrange,
    HealthMetric.waterCount => HealthReportColors.homeAccentSky,
    HealthMetric.gaitSymmetry => HealthReportColors.homeAccentPurpleDeep,
    HealthMetric.litterCount => HealthReportColors.homeAccentApricot,
    HealthMetric.litterDurationMinutes => HealthReportColors.homeAccentBlue,
    HealthMetric.urineClumps => HealthReportColors.welcomeAccent,
    HealthMetric.stoolCount => HealthReportColors.homeAccentPink,
    HealthMetric.activityCalories => HealthReportColors.homeAccentOrange,
    HealthMetric.bodyTemp => HealthReportColors.homeAccentPurpleDeep,
    HealthMetric.weightKg => HealthReportColors.welcomeAccent,
    HealthMetric.vomitCount => HealthReportColors.warning,
    HealthMetric.looseStoolCount => HealthReportColors.homeAccentApricot,
    HealthMetric.vocalizationCount => HealthReportColors.homeAccentBlue,
    HealthMetric.scratchMinutes => HealthReportColors.homeAccentPink,
  };
}

/// 把数值格式化成界面文案：按指标精度取整，不做无意义的四舍五入噪声。
String formatMetricValue(double? raw, HealthMetric metric) {
  if (raw == null) return '--';
  final double value = raw / metric.displayScale;
  if (metric.decimals == 0) return value.round().toString();
  return value.toStringAsFixed(metric.decimals);
}

/// 不带指标换算的数值格式化。
String formatNumber(double? value) {
  if (value == null) return '--';
  if (value == value.roundToDouble()) return value.round().toString();
  return value.toStringAsFixed(1);
}

/// 窄区间指标的 Y 轴下界。
///
/// 体温（38.x）和体重（3.0x）如果从 0 起画，曲线会贴在最上/最下一条线上，
/// 看不出变化；这里给小一个窗口。其余指标返回 null，仍从 0 起画。
double? axisFloorFor(HealthMetric metric, List<double?> values) {
  if (metric == HealthMetric.bodyTemp) return 37.4;
  // 步态是百分比且正常值在 90–100，从 0 起画等于把曲线压成一条直线。
  if (metric == HealthMetric.gaitSymmetry) return 80;
  if (metric != HealthMetric.weightKg) return null;
  final List<double> nums = values.whereType<double>().toList();
  if (nums.isEmpty) return null;
  final double min = nums.reduce(math.min);
  final double max = nums.reduce(math.max);
  final double pad = math.max(0.1, (max - min) * 0.6);
  return math.max(0, min - pad);
}

extension HealthAgeStageCopy on HealthAgeStage {
  String label(AppLocalizations l10n) => switch (this) {
    HealthAgeStage.young => l10n.healthAgeYoung,
    HealthAgeStage.adult => l10n.healthAgeAdult,
    HealthAgeStage.senior => l10n.healthAgeSenior,
  };
}

/// 判定依据：「柯基犬（成年，3.0 kg）」。
///
/// 文案规则：不用「A · B · C」这种中点分隔（DESIGN.md §9），改用括号与逗号。
String healthBasisText(AppLocalizations l10n, BreedStandard standard) {
  final String breed = standard.label.isEmpty
      ? l10n.healthBasisGeneric
      : standard.label;
  final List<String> details = <String>[
    standard.ageStage.label(l10n),
    if (standard.weightKg != null)
      '${formatNumber(standard.weightKg)} ${l10n.healthUnitKg}',
  ];
  return details.isEmpty ? breed : '$breed（${details.join('，')}）';
}
