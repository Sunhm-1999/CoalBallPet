import '../domain/entities/health_common.dart';
import '../domain/entities/health_report.dart';
import '../domain/entities/health_report_request.dart';
import '../../home/home_models.dart';
import 'providers/health_pet_provider.dart';

/// 把本地宠物档案 + 设备数映射成健康域的请求。
///
/// 放在 `src/pages` 这一侧，是为了让 features/health 不反向依赖档案模块；
/// 旧页面统一走这个入口，避免每个页面各写一份换算。
HealthReportRequest buildHealthReportRequest({
  required HomePet? profile,
  required int deviceCount,
  ReportKind kind = ReportKind.annual,
  DateTime? today,
  bool multiPet = false,
}) {
  final DateTime anchor = today ?? DateTime.now();
  final DateTime end = DateTime(anchor.year, anchor.month, anchor.day);
  return HealthReportRequest(
    species: healthQueryOf(profile).species,
    breedName: healthQueryOf(profile).breedName,
    ageYears: healthQueryOf(profile).ageYears,
    weightKg: healthQueryOf(profile).weightKg,
    deviceCount: deviceCount,
    multiPet: multiPet,
    kind: kind,
    periodStart: DateTime(anchor.year, 1, 1),
    periodEnd: end,
    today: end,
  );
}

/// 今日状态卡只关心「今天 + 前 7 天基线」，周期取近 8 天即可。
HealthReportRequest buildTodayRequest({
  required HomePet? profile,
  required int deviceCount,
  bool multiPet = false,
}) {
  final DateTime anchor = DateTime.now();
  return buildHealthReportRequest(
    profile: profile,
    deviceCount: deviceCount,
    kind: ReportKind.stage,
    multiPet: multiPet,
  ).copyWith(
    periodStart: DateTime(
      anchor.year,
      anchor.month,
      anchor.day,
    ).subtract(const Duration(days: 7)),
  );
}

/// 状态卡可信度：0 台设备 → 低，1 台 → 中，2 台及以上 → 高。
Confidence confidenceForDevices(int deviceCount) {
  if (deviceCount >= 2) return Confidence.high;
  if (deviceCount == 1) return Confidence.medium;
  return Confidence.low;
}
