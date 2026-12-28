import '../../home/home_models.dart';

/// 三环目标：三项独立编辑，每只宠物各自保存。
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
