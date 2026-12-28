import '../../home/home_models.dart';
import '../domain/health_models.dart';

/// 健康页数据入口。
///
/// 当前后端没有健康概览聚合接口，页面默认注入 [MockHealthRepository]，
/// 由它模拟今日指标、三环 / 花瓣数据和各领域最后一次上报快照。
/// 真实接口就绪后替换 `healthRepositoryProvider` 的装配即可，页面无需改动。
abstract interface class HealthRepository {
  Future<HealthOverview> fetchOverview({
    required String petId,
    required HomePetSpecies species,
    double? weightKg,
  });
}

/// 仅用于界面演示的内存 mock 后端。
///
/// 返回按物种区分的一组固定口径数据，并按 petId 做轻微浮动，切换宠物时
/// 能看到不同数值。所有设备可用性标记为 true，保证 8 张领域卡都展示数据。
final class MockHealthRepository implements HealthRepository {
  MockHealthRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  @override
  Future<HealthOverview> fetchOverview({
    required String petId,
    required HomePetSpecies species,
    double? weightKg,
  }) async {
    final now = _clock();
    final isDog = species == HomePetSpecies.dog;
    final offset = _petOffset(petId);
    final activityScale = 0.92 + offset * 0.04;

    final distanceKm = _round1((isDog ? 2.8 : 0.9) * activityScale);
    final activeMinutes = ((isDog ? 66 : 32) * activityScale).round();
    final calories = _round1((isDog ? 286.5 : 96) * activityScale);
    final steps = ((isDog ? 5230 : 1840) * activityScale).round();
    final foodGrams = _round1((isDog ? 186 : 92) * activityScale);
    final waterMl = ((isDog ? 540 : 320) * activityScale).round();
    final sleepMinutes = (isDog ? 486 : 612) + offset * 6;

    return HealthOverview(
      today: HealthTodayMetrics(
        steps: steps,
        distanceKm: distanceKm,
        activeMinutes: activeMinutes,
        calories: calories,
        foodGrams: foodGrams,
        waterMl: waterMl,
        sleepMinutes: sleepMinutes,
      ),
      // mock 阶段假设全部设备都已绑定，让所有领域卡都能走数据态。
      devices: const HealthDeviceAvailability(
        hasCollar: true,
        hasFeeder: true,
        hasBed: true,
        hasLitterBox: true,
        hasCamera: true,
      ),
      deviceAvailabilityKnown: true,
      exercise: HealthExerciseSnapshot(
        distanceKm: distanceKm,
        steps: steps,
        activeMinutes: activeMinutes,
        calories: calories,
        lastReportedAt: now.subtract(const Duration(minutes: 25)),
      ),
      feeding: HealthFeedingSnapshot(
        foodGrams: foodGrams,
        waterMl: waterMl,
        mealCount: isDog ? 3 : 4,
        speedGramsPerMinute: isDog ? 18.5 : 11.2,
        lastReportedAt: now.subtract(const Duration(hours: 1, minutes: 10)),
      ),
      sleep: HealthSleepSnapshot(
        durationMinutes: sleepMinutes,
        awakenings: isDog ? 2 : 1,
        lastReportedAt: now.subtract(const Duration(hours: 3)),
      ),
      weight: HealthWeightSnapshot(
        weightKg: weightKg != null && weightKg > 0
            ? weightKg
            : (isDog ? 12.6 : 4.8),
        lastReportedAt: now.subtract(const Duration(hours: 6)),
      ),
      temperature: HealthTemperatureSnapshot(
        celsius: isDog ? 38.5 : 38.3,
        lastReportedAt: now.subtract(const Duration(minutes: 20)),
      ),
      toilet: HealthToiletSnapshot(
        boxUses: isDog ? 4 : 5,
        dwellMinutes: isDog ? 12 : 9,
        urineClumps: isDog ? 3 : 4,
        bowelMovements: isDog ? 1 : 2,
        lastReportedAt: now.subtract(const Duration(minutes: 40)),
      ),
      camera: HealthCameraSnapshot(
        vocalizations: isDog ? 7 : 12,
        scratchingMinutes: isDog ? 14 : 8,
        vomitingCount: 0,
        softStoolCount: 0,
        lastReportedAt: now.subtract(const Duration(minutes: 15)),
      ),
      gait: HealthGaitSnapshot(
        symmetryPercent: isDog ? 92 : 88,
        lastReportedAt: now.subtract(const Duration(minutes: 30)),
      ),
    );
  }

  int _petOffset(String petId) {
    var hash = 0;
    for (final code in petId.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    return hash % 5;
  }

  double _round1(num value) => double.parse(value.toStringAsFixed(1));
}
