import '../../health_record/health_record_models.dart';
import '../../home/home_models.dart';

/// 三环目标：活动热量 / 运动距离 / 活动小时数，三项独立编辑，每只宠物各自保存。
///
/// 目标只是用户自己的记录尺度，不参与健康状态判断。
final class HealthGoals {
  const HealthGoals({
    required this.calories,
    required this.distanceKm,
    required this.activeHours,
  });

  final int calories;
  final double distanceKm;
  final double activeHours;

  static HealthGoals defaultsFor(HomePetSpecies species) {
    if (species == HomePetSpecies.dog) {
      return const HealthGoals(calories: 400, distanceKm: 4, activeHours: 1.5);
    }
    return const HealthGoals(calories: 200, distanceKm: 1.5, activeHours: 0.75);
  }

  HealthGoals copyWith({
    int? calories,
    double? distanceKm,
    double? activeHours,
  }) {
    return HealthGoals(
      calories: calories ?? this.calories,
      distanceKm: distanceKm ?? this.distanceKm,
      activeHours: activeHours ?? this.activeHours,
    );
  }

  Map<String, Object> toJson() => <String, Object>{
    'calories': calories,
    'distanceKm': distanceKm,
    'activeHours': activeHours,
  };

  /// 读取已保存目标；任一字段非法时整份回退，不使用半份脏数据。
  static HealthGoals? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final calories = raw['calories'];
    final distanceKm = raw['distanceKm'];
    final activeHours = raw['activeHours'];
    if (calories is! num || distanceKm is! num || activeHours is! num) {
      return null;
    }
    final parsedCalories = calories.toInt();
    final parsedDistance = distanceKm.toDouble();
    final parsedHours = activeHours.toDouble();
    if (parsedCalories <= 0 ||
        parsedCalories > 100000 ||
        parsedDistance <= 0 ||
        parsedDistance > 1000 ||
        parsedHours <= 0 ||
        parsedHours > 24) {
      return null;
    }
    return HealthGoals(
      calories: parsedCalories,
      distanceKm: parsedDistance,
      activeHours: parsedHours,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HealthGoals &&
        other.calories == calories &&
        other.distanceKm == distanceKm &&
        other.activeHours == activeHours;
  }

  @override
  int get hashCode => Object.hash(calories, distanceKm, activeHours);
}

/// 花瓣目标（饮食目标）：饮水 / 进食 / 睡眠，三项独立编辑，每只宠物各自保存。
///
/// 与三环目标分开存储；目标只决定花瓣加深层的比例，不参与健康状态判断。
final class HealthDietGoals {
  const HealthDietGoals({
    required this.waterMl,
    required this.foodGrams,
    required this.sleepHours,
  });

  static const int minWaterMl = 1;
  static const int maxWaterMl = 10000;
  static const double minFoodGrams = 0.1;
  static const double maxFoodGrams = 2000;
  static const double minSleepHours = 0.1;
  static const double maxSleepHours = 24;

  final int waterMl;
  final double foodGrams;
  final double sleepHours;

  /// 默认值沿用「记数据」详情的物种参考目标。
  static HealthDietGoals defaultsFor(HomePetSpecies species) {
    return HealthDietGoals(
      waterMl: healthRecordTarget(
        HealthRecordKind.water,
        species,
      ).round().clamp(minWaterMl, maxWaterMl).toInt(),
      foodGrams: healthRecordTarget(HealthRecordKind.food, species),
      sleepHours: healthRecordTarget(HealthRecordKind.sleep, species),
    );
  }

  HealthDietGoals copyWith({
    int? waterMl,
    double? foodGrams,
    double? sleepHours,
  }) {
    return HealthDietGoals(
      waterMl: waterMl ?? this.waterMl,
      foodGrams: foodGrams ?? this.foodGrams,
      sleepHours: sleepHours ?? this.sleepHours,
    );
  }

  Map<String, Object> toJson() => <String, Object>{
    'waterMl': waterMl,
    'foodGrams': foodGrams,
    'sleepHours': sleepHours,
  };

  /// 读取已保存目标；任一字段非法时整份回退，不使用半份脏数据。
  static HealthDietGoals? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final waterMl = raw['waterMl'];
    final foodGrams = raw['foodGrams'];
    final sleepHours = raw['sleepHours'];
    if (waterMl is! num || foodGrams is! num || sleepHours is! num) {
      return null;
    }
    final parsedWater = waterMl.toInt();
    final parsedFood = foodGrams.toDouble();
    final parsedSleep = sleepHours.toDouble();
    if (parsedWater < minWaterMl ||
        parsedWater > maxWaterMl ||
        parsedFood < minFoodGrams ||
        parsedFood > maxFoodGrams ||
        parsedSleep < minSleepHours ||
        parsedSleep > maxSleepHours) {
      return null;
    }
    return HealthDietGoals(
      waterMl: parsedWater,
      foodGrams: parsedFood,
      sleepHours: parsedSleep,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HealthDietGoals &&
        other.waterMl == waterMl &&
        other.foodGrams == foodGrams &&
        other.sleepHours == sleepHours;
  }

  @override
  int get hashCode => Object.hash(waterMl, foodGrams, sleepHours);
}
