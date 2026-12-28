import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../device/device_list_controller_notifier.dart';
import '../../../device/device_models.dart';
import '../../../home/home_controller_notifier.dart';
import '../../domain/health_models.dart';
import 'health_pet_provider.dart';

/// 当前宠物的健康概览。
///
/// 这里只搬运现有数据源已经给出的实际值：
/// - 今日活动来自首页 dashboard 的 `activityStats`；
/// - 今日进食 / 饮水来自首页 dashboard 的 `care`；
/// - 体重在存在猫窝 / 狗窝设备时沿用宠物档案体重；
/// - 尚未有客户端聚合接口的领域保留 0，不伪造数值。
///
/// 当前首页 dashboard 只提供“今日”活动与饮食值；睡眠、如厕、跛行、摄像头
/// 行为和跨日历史快照仍需后端聚合接口。这里先把这些位置按 0 上屏，等接口
/// 接通后直接在此 Provider 换成各自最后一次上报值，页面组件无需再改。
///
/// 设备有没有以账号设备清单为准；清单还在首次加载时不会提前切成宣传占位。
final healthOverviewProvider = Provider.autoDispose<HealthOverview>((ref) {
  final pet = ref.watch(healthPetProvider);
  if (pet == null) return HealthOverview.empty;

  final homeSnapshot = ref.watch(
    homePageStateProvider.select((state) => state.snapshot),
  );
  final deviceState = ref.watch(deviceListStateProvider);
  final devices = _availabilityFrom(deviceState.devices);
  final availabilityKnown =
      deviceState.phase != DeviceListPhase.initialLoading &&
      deviceState.phase != DeviceListPhase.blockingError;

  final matchesPet = homeSnapshot?.pet.petId == pet.petId;
  final activity = matchesPet ? homeSnapshot?.activityStats : null;
  final care = matchesPet ? homeSnapshot?.care : null;

  final steps = activity?.steps ?? 0;
  final distanceKm = activity?.distanceKm ?? 0;
  final activeMinutes = activity?.durationMinutes ?? 0;
  final foodGrams = care?.food.amount?.toDouble() ?? 0;
  final waterMl = care?.water.amount ?? 0;
  final exerciseReportedAt =
      activity?.lastSyncedAt ?? activity?.endedAt ?? activity?.startedAt;
  final feedingReportedAt =
      care?.food.lastSyncedAt ??
      care?.food.lastOccurredAt ??
      care?.water.lastSyncedAt ??
      care?.water.lastOccurredAt;

  return HealthOverview(
    today: HealthTodayMetrics(
      steps: steps,
      distanceKm: distanceKm,
      activeMinutes: activeMinutes,
      calories: activity?.calories ?? 0,
      foodGrams: foodGrams,
      waterMl: waterMl,
      sleepMinutes: 0,
    ),
    devices: devices,
    deviceAvailabilityKnown: availabilityKnown,
    exercise: HealthExerciseSnapshot(
      distanceKm: distanceKm,
      steps: steps,
      activeMinutes: activeMinutes,
      calories: activity?.calories ?? 0,
      lastReportedAt: exerciseReportedAt,
    ),
    feeding: HealthFeedingSnapshot(
      foodGrams: foodGrams,
      waterMl: waterMl,
      mealCount: care?.food.count ?? 0,
      lastReportedAt: feedingReportedAt,
    ),
    sleep: HealthSleepSnapshot.zero,
    weight: HealthWeightSnapshot(
      weightKg: devices.hasBed ? (pet.weightKg ?? 0) : 0,
    ),
    temperature: HealthTemperatureSnapshot.zero,
    toilet: HealthToiletSnapshot.zero,
    camera: HealthCameraSnapshot.zero,
    gait: HealthGaitSnapshot.zero,
  );
});

HealthDeviceAvailability _availabilityFrom(List<DeviceSummary> devices) {
  var hasCollar = false;
  var hasFeeder = false;
  var hasBed = false;
  var hasLitterBox = false;
  var hasCamera = false;

  for (final device in devices) {
    switch (device.type) {
      case DeviceType.collar:
        hasCollar = true;
      case DeviceType.feeder:
        hasFeeder = true;
      case DeviceType.litterBox:
        hasLitterBox = true;
      case DeviceType.camera:
        hasCamera = true;
      case DeviceType.unknown:
        if (_looksLikeBed(device)) hasBed = true;
      case DeviceType.waterFountain:
        break;
    }
  }

  return HealthDeviceAvailability(
    hasCollar: hasCollar,
    hasFeeder: hasFeeder,
    hasBed: hasBed,
    hasLitterBox: hasLitterBox,
    hasCamera: hasCamera,
  );
}

bool _looksLikeBed(DeviceSummary device) {
  final code = device.serverTypeCode.toUpperCase();
  final name = device.name.toLowerCase();
  final product = (device.productId ?? '').toUpperCase();
  return code.contains('BED') ||
      product.contains('BED') ||
      name.contains('猫窝') ||
      name.contains('狗窝') ||
      name.contains('pet bed');
}
