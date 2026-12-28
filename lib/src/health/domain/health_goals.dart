import '../../home/home_models.dart';

/// 三环目标：三项独立编辑，每只宠物各自保存。
///
/// 目标只是用户自己的记录尺度，不参与健康状态判断。
final class HealthGoals {
  const HealthGoals({
    required this.steps,
    required this.distanceKm,
    required this.activeMinutes,
  });

  final int steps;
  final double distanceKm;
  final int activeMinutes;

  static HealthGoals defaultsFor(HomePetSpecies species) {
    if (species == HomePetSpecies.dog) {
      return const HealthGoals(steps: 10000, distanceKm: 4, activeMinutes: 60);
    }
    return const HealthGoals(steps: 8000, distanceKm: 1.5, activeMinutes: 45);
  }

  HealthGoals copyWith({int? steps, double? distanceKm, int? activeMinutes}) {
    return HealthGoals(
      steps: steps ?? this.steps,
      distanceKm: distanceKm ?? this.distanceKm,
      activeMinutes: activeMinutes ?? this.activeMinutes,
    );
  }

  Map<String, Object> toJson() => <String, Object>{
    'steps': steps,
    'distanceKm': distanceKm,
    'activeMinutes': activeMinutes,
  };

  /// 读取已保存目标；任一字段非法时整份回退，不使用半份脏数据。
  static HealthGoals? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final steps = raw['steps'];
    final distanceKm = raw['distanceKm'];
    final activeMinutes = raw['activeMinutes'];
    if (steps is! num || distanceKm is! num || activeMinutes is! num) {
      return null;
    }
    final parsedSteps = steps.toInt();
    final parsedDistance = distanceKm.toDouble();
    final parsedMinutes = activeMinutes.toInt();
    if (parsedSteps <= 0 ||
        parsedSteps > 1000000 ||
        parsedDistance <= 0 ||
        parsedDistance > 1000 ||
        parsedMinutes <= 0 ||
        parsedMinutes > 1440) {
      return null;
    }
    return HealthGoals(
      steps: parsedSteps,
      distanceKm: parsedDistance,
      activeMinutes: parsedMinutes,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HealthGoals &&
        other.steps == steps &&
        other.distanceKm == distanceKm &&
        other.activeMinutes == activeMinutes;
  }

  @override
  int get hashCode => Object.hash(steps, distanceKm, activeMinutes);
}
