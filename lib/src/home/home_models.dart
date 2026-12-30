import '../data/pet_sex.dart';
import '../first_use/first_use_models.dart';
import 'pet_age_stage.dart';

enum HomePetSpecies { dog, cat, unknown }

/// 物种的**写接口机器码**（`POST /coalballpet/users/pets` 与
/// `POST /coalballpet/users/pets/{petId}` 的 `species`）。
///
/// 与 `home_api.dart` 的解析方向（机器码 → 枚举）是同一张表的两面；`unknown`
/// **没有对应机器码**，返回 `null` 表示「不下发这个字段」——服务端对缺失字段保持
/// 原值，客户端不该拿一个自造的枚举名去覆盖它。
extension HomePetSpeciesWire on HomePetSpecies {
  String? get wireValue => switch (this) {
    HomePetSpecies.dog => 'PET_SPECIES_DOG',
    HomePetSpecies.cat => 'PET_SPECIES_CAT',
    HomePetSpecies.unknown => null,
  };
}

enum HomeMetricKind { water, food }

enum HomePetRelationship { owner, caregiver, unknown }

enum HomeCareStatus {
  ready,
  noEvent,
  unconnected,
  waitingFirstEvent,
  cached,
  pendingValidation,
  error,
  unknown,
}

enum HomeVoiceBubbleMode {
  guide,
  waiting,
  translating,
  translated,
  locked,
  unclear,
  error,
  unknown,
}

enum HomeVoiceNextAction {
  purchase,
  orderDetail,
  bind,
  waitSync,
  troubleshoot,
  retry,
  unknown,
}

enum HomeMovementStatus { stable, attention, abnormal, unknown }

enum HomeRouteStatus {
  available,
  collecting,
  empty,
  permissionDenied,
  offline,
  insufficient,
  error,
  unknown,
}

enum HomeActivityIntensity { low, moderate, high, unknown }

enum HomeDeviceType {
  feeder,
  litterBox,
  collar,
  waterFountain,
  camera,
  unknown,
}

enum HomeDeviceBindingStatus { bound, unbound, unknown }

final class HomeDeviceCapability {
  HomeDeviceCapability({
    required this.deviceType,
    required this.bindingStatus,
    required List<String> capabilities,
    this.deviceId,
    this.deviceName,
    this.license,
  }) : capabilities = List<String>.unmodifiable(capabilities);

  final HomeDeviceType deviceType;
  final HomeDeviceBindingStatus bindingStatus;
  final String? deviceId;
  final String? deviceName;
  final String? license;
  final List<String> capabilities;

  bool get isBound => bindingStatus == HomeDeviceBindingStatus.bound;

  String? get homeDeviceId => switch (deviceType) {
    HomeDeviceType.feeder => 'feeder',
    HomeDeviceType.litterBox => 'litter',
    HomeDeviceType.collar => 'collar',
    HomeDeviceType.waterFountain => 'water',
    HomeDeviceType.camera => 'camera',
    HomeDeviceType.unknown => null,
  };
}

final class HomeDeviceCapabilities {
  HomeDeviceCapabilities({
    required this.petId,
    required List<HomeDeviceCapability> items,
  }) : items = List<HomeDeviceCapability>.unmodifiable(items);

  final String petId;
  final List<HomeDeviceCapability> items;

  Set<String> get connectedHomeDeviceIds => Set<String>.unmodifiable(
    items
        .where((item) => item.isBound)
        .map((item) => item.homeDeviceId)
        .nonNulls,
  );
}

final class HomePet {
  const HomePet({
    required this.petId,
    required this.name,
    required this.species,
    required this.relationship,
    this.birthDate,
    this.ageYears,
    this.ageMonths,
    this.avatarUrl,
    this.avatarObjectKey,
    this.breed,
    this.sharedByDisplayName,
    this.createdAt,
    this.sex = PetSex.unknown,
    this.weightKg,
    this.ageStage,
  });

  final String petId;
  final String name;
  final HomePetSpecies species;
  final HomePetRelationship relationship;
  final DateTime? birthDate;
  final int? ageYears;
  final int? ageMonths;
  final String? avatarUrl;
  final String? avatarObjectKey;

  final String? breed;
  final String? sharedByDisplayName;
  final DateTime? createdAt;
  final PetSex sex;

  /// 宠物**当前体重**（kg，一位小数，0.1~150.0）；`null` = 服务端档案里未填写。
  ///
  /// 2026-10-27 起由服务端持久化并经 `HomePet.weightKg` 下发（此前只写本机
  /// SharedPreferences）。「能不能吃」页的份量计算与「我的-宠物详情」都读这一份；
  /// `null` 不是 0：页面按「未填写」展示，份量回退品种参考体重。
  final double? weightKg;

  /// 宠物档案上的**年龄阶段**（幼年 / 成年）；`null` = 未指定。
  ///
  /// 取值优先级（见 `pet_idle_animations.dart` 的 `petLifeStageForPet`）：
  /// 服务端回带的 `ageStage` → 本机 `PetAgeStageStore` 的建档兜底 → 老数据品种文案里的
  /// `-幼犬 / -幼猫` → 出生日期。
  ///
  /// 用户口径 2026-12-02：保存时是什么档位，之后宠物卡 / 小屋 / 详情就按什么档位取素材，
  /// 不再拿出生日期重推。
  final PetAgeStage? ageStage;

  /// 是否为「添加爱宠」首屏极速建档、尚未补完五项资料的宠物。
  ///
  /// 旧完整建档必须选品种，所以「没有品种」能区分这批未完善宠物，也不会把
  /// 历史上只是没上传头像的完整档案误判成待完善。
  bool get hasIncompleteProfile =>
      relationship == HomePetRelationship.owner &&
      (breed?.trim() ?? '').isEmpty;

  /// 复制一份并写入 [ageStage]（本机兜底合并用；其余字段原样保留）。
  HomePet withAgeStage(PetAgeStage stage) => HomePet(
    petId: petId,
    name: name,
    species: species,
    relationship: relationship,
    birthDate: birthDate,
    ageYears: ageYears,
    ageMonths: ageMonths,
    avatarUrl: avatarUrl,
    avatarObjectKey: avatarObjectKey,
    breed: breed,
    sharedByDisplayName: sharedByDisplayName,
    createdAt: createdAt,
    sex: sex,
    weightKg: weightKg,
    ageStage: stage,
  );

  /// 用 [known] 补齐本对象缺失的头像字段。
  ///
  /// 保存链路里「保存体重」等写接口的 `pet` 回包可能不回带头像（或只回带
  /// `avatarObjectKey`）：这类部分回包不能把已经拿到的新头像冲成 `null`，
  /// 否则首页顶栏、切换宠物弹层与宠物身份证卡会一起退回本地默认头像。
  HomePet withAvatarFallbackFrom(HomePet known) {
    final ownUrl = avatarUrl?.trim();
    final ownKey = avatarObjectKey?.trim();
    final knownUrl = known.avatarUrl?.trim();
    final knownKey = known.avatarObjectKey?.trim();
    final fillUrl =
        (ownUrl == null || ownUrl.isEmpty) &&
        knownUrl != null &&
        knownUrl.isNotEmpty;
    final fillKey =
        (ownKey == null || ownKey.isEmpty) &&
        knownKey != null &&
        knownKey.isNotEmpty;
    if (!fillUrl && !fillKey) return this;
    return HomePet(
      petId: petId,
      name: name,
      species: species,
      relationship: relationship,
      birthDate: birthDate,
      ageYears: ageYears,
      ageMonths: ageMonths,
      avatarUrl: fillUrl ? knownUrl : avatarUrl,
      avatarObjectKey: fillKey ? knownKey : avatarObjectKey,
      breed: breed,
      sharedByDisplayName: sharedByDisplayName,
      createdAt: createdAt,
      sex: sex,
      weightKg: weightKg,
      ageStage: ageStage,
    );
  }
}

/// 把建档接口返回的最小宠物转成首页使用的 [HomePet]。
///
/// 极速建档响应可以没有出生日期 / 年龄岁数 / 品种等字段，因此这里只做值搬运，
/// 不用首页兜底值把缺失资料伪装成已填写。
HomePet homePetFromFirstUse(FirstUsePet pet) => HomePet(
  petId: pet.petId,
  name: pet.name,
  species: pet.species == PetSpecies.cat
      ? HomePetSpecies.cat
      : HomePetSpecies.dog,
  relationship: pet.relationship == PetRelationship.caregiver
      ? HomePetRelationship.caregiver
      : HomePetRelationship.owner,
  birthDate: pet.birthDate,
  ageYears: pet.ageYears,
  ageMonths: pet.ageMonths,
  avatarUrl: pet.avatarUrl,
  breed: pet.breed,
  sharedByDisplayName: pet.sharedByDisplayName,
  createdAt: pet.createdAt,
  sex: pet.sex,
  ageStage: pet.ageStage,
);

/// `GET /coalballpet/users/home/pets` 的单页结果（分页元数据随包返回）。
///
/// 应用层要的是「账号下全部宠物」，逐页拉完的逻辑在 `RemoteHomeRepository.getPets`
/// （与设备清单 `_fetchAllDevices` 同一范式）；本类型只承载单页数据与翻页收口依据。
final class HomePetPage {
  const HomePetPage({
    required this.pets,
    required this.total,
    required this.pageSize,
  });

  final List<HomePet> pets;

  /// 服务端账号下的宠物总数（`total`，int64 字符串形态）。
  final int total;

  /// 服务端本次**实际生效**的每页条数：可能小于请求值（服务端截断），
  /// 翻页是否到底以它为准，避免把被截断的第一页当成最后一页而漏拉。
  final int pageSize;
}

final class HomePetUpdateRequest {
  const HomePetUpdateRequest({
    required this.name,
    required this.sex,
    required this.birthDate,
    this.species,
    this.breed,
    this.avatarObjectKey,
    required this.idempotencyKey,
  });

  final String name;
  final PetSex sex;
  final String birthDate;

  /// 物种（2026-10-19 起可改）：与建档接口同一个字段、同一套机器码。
  ///
  /// `null` / [HomePetSpecies.unknown] = **不下发**，服务端保持原值。详情页只在
  /// 用户真的在「物种与品种」选择器里选过时才带上它（只改昵称 / 性别 / 生日这条
  /// 老路径一个字节都不变）。
  final HomePetSpecies? species;

  /// 品种（2026-10-19 起可改）：与建档接口同一个字段、同一个落库值。
  ///
  /// `null` / 空串 = **不下发**，服务端保持原值——不能用一个空串把服务端已有的
  /// 品种冲掉；同理，客户端从展示数据推断出来的品种（详情页在 `pet.breed` 为空时
  /// 会从资料行兜底）也不该因为「只改了昵称」就被写回服务端。
  final String? breed;

  final String? avatarObjectKey;

  final String idempotencyKey;

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    'sex': sex.wireValue,
    'birthDate': birthDate,
    // `unknown` 物种没有机器码 → `species?.wireValue` 为 null → 整个键不下发。
    'species': ?species?.wireValue,
    if (breed?.trim() case final value? when value.isNotEmpty) 'breed': value,
    if (avatarObjectKey case final value? when value.isNotEmpty)
      'avatarObjectKey': value,
    'idempotencyKey': idempotencyKey,
  };
}

final class HomePetUpdate {
  const HomePetUpdate({required this.pet, required this.updatedAt});

  final HomePet pet;
  final DateTime updatedAt;
}

final class HomeCareMetric {
  const HomeCareMetric({
    required this.status,
    this.amount,
    this.count,
    this.lastOccurredAt,
    this.lastSyncedAt,
    this.deviceName,
    this.pendingValidationCount = 0,
  });

  final HomeCareStatus status;
  final int? amount;
  final int? count;
  final DateTime? lastOccurredAt;
  final DateTime? lastSyncedAt;
  final String? deviceName;
  final int pendingValidationCount;
}

final class HomeCareSummary {
  const HomeCareSummary({
    required this.petId,
    required this.date,
    required this.water,
    required this.food,
  });

  final String petId;
  final DateTime date;
  final HomeCareMetric water;
  final HomeCareMetric food;
}

final class HomeVoiceQuota {
  const HomeVoiceQuota({
    required this.dailyLimit,
    required this.used,
    required this.remaining,
    required this.resetsAt,
  });

  final int dailyLimit;
  final int used;
  final int remaining;
  final DateTime resetsAt;
}

final class HomeVoiceBubble {
  const HomeVoiceBubble({
    required this.petId,
    required this.mode,
    required this.quota,
    required this.translationCost,
    required this.walletBalance,
    required this.serverTime,
    this.displayCode,
    this.translation,
    this.eventId,
    this.occurredAt,
    this.audioUrl,
    this.audioUrlExpiresAt,
    this.audioDuration,
    this.hasPlayableAudio = false,
    this.isNew = false,
  });

  final String petId;
  final HomeVoiceBubbleMode mode;
  final String? displayCode;
  final String? translation;
  final String? eventId;
  final DateTime? occurredAt;
  final bool hasPlayableAudio;
  final Uri? audioUrl;
  final DateTime? audioUrlExpiresAt;
  final Duration? audioDuration;
  final bool isNew;
  final HomeVoiceQuota quota;
  final int translationCost;
  final int walletBalance;
  final DateTime serverTime;
}

final class HomeVoiceResolution {
  const HomeVoiceResolution({
    required this.action,
    required this.recommendedSkuIds,
    required this.returnTo,
    this.route,
  });

  final HomeVoiceNextAction action;
  final String? route;
  final List<String> recommendedSkuIds;
  final String returnTo;
}

/// 首页轨迹点；对外契约统一为高德 GCJ-02。
final class HomeGeoPoint {
  const HomeGeoPoint({
    required this.sequence,
    required this.latitude,
    required this.longitude,
    required this.occurredAt,
  });

  final int sequence;
  final double latitude;
  final double longitude;
  final DateTime occurredAt;
}

final class HomeGeoFence {
  HomeGeoFence({
    required this.id,
    required this.name,
    required this.center,
    required this.radiusMeters,
    required List<HomeGeoPoint> points,
  }) : points = List<HomeGeoPoint>.unmodifiable(points);

  final String id;
  final String name;
  final HomeGeoPoint center;
  final double radiusMeters;
  final List<HomeGeoPoint> points;
}

final class HomeMovementActivity {
  HomeMovementActivity({
    required this.routeStatus,
    required List<String> sourceDeviceIds,
    this.durationMinutes,
    this.intensity = HomeActivityIntensity.unknown,
    this.restChange,
    this.segmentCount,
    this.routeId,
    this.distanceMeters,
    this.startedAt,
    this.endedAt,
    this.lastSyncedAt,
  }) : sourceDeviceIds = List<String>.unmodifiable(sourceDeviceIds);

  final int? durationMinutes;
  final HomeActivityIntensity intensity;
  final double? restChange;
  final int? segmentCount;
  final HomeRouteStatus routeStatus;
  final String? routeId;
  final int? distanceMeters;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final DateTime? lastSyncedAt;
  final List<String> sourceDeviceIds;
}

final class HomeMovementSignal {
  const HomeMovementSignal({
    required this.type,
    required this.level,
    required this.value,
    required this.unit,
    this.occurredAt,
  });

  final String type;
  final String level;
  final double value;
  final String unit;
  final DateTime? occurredAt;
}

final class HomeMovementSummary {
  HomeMovementSummary({
    required this.petId,
    required this.status,
    required this.summaryCode,
    required this.asOf,
    required this.validUntil,
    required this.coverageScore,
    required List<String> coverageAvailable,
    required List<String> coverageMissing,
    required this.activity,
    required List<HomeMovementSignal> signals,
    required this.ruleVersion,
    List<HomeGeoPoint> routePoints = const <HomeGeoPoint>[],
  }) : coverageAvailable = List<String>.unmodifiable(coverageAvailable),
       coverageMissing = List<String>.unmodifiable(coverageMissing),
       signals = List<HomeMovementSignal>.unmodifiable(signals),
       routePoints = List<HomeGeoPoint>.unmodifiable(routePoints);

  final String petId;
  final HomeMovementStatus status;
  final String summaryCode;
  final DateTime? asOf;
  final DateTime? validUntil;
  final double coverageScore;
  final List<String> coverageAvailable;
  final List<String> coverageMissing;
  final HomeMovementActivity activity;
  final List<HomeMovementSignal> signals;
  final String? ruleVersion;
  final List<HomeGeoPoint> routePoints;
}

final class HomeDashboardSnapshot {
  const HomeDashboardSnapshot({
    required this.pet,
    required this.deviceCapabilities,
    required this.care,
    required this.voice,
    this.activityStats,
  });

  final HomePet pet;
  final HomeDeviceCapabilities deviceCapabilities;
  final HomeCareSummary care;
  final HomeVoiceBubble voice;
  final HomeActivityStats? activityStats;
}

/// 项圈运动统计（`GET .../activity/stats`）。
final class HomeActivityStats {
  const HomeActivityStats({
    required this.petId,
    required this.date,
    required this.durationMinutes,
    required this.durationChangeMinutes,
    required this.distanceKm,
    this.intensity = HomeActivityIntensity.unknown,
    this.segmentCount,
    this.steps = 0,
    this.goalSteps = 10000,
    this.calories = 0,
    this.hourlySteps = const <int>[],
    this.startedAt,
    this.endedAt,
    this.lastSyncedAt,
  });

  final String petId;
  final DateTime date;
  final int durationMinutes;
  final int durationChangeMinutes;
  final double distanceKm;
  final HomeActivityIntensity intensity;
  final int? segmentCount;

  /// 当日累计步数（待后端补充字段；缺失时按 0 渲染）。
  final int steps;

  /// 当日目标步数（待后端补充字段；缺失时默认 10000）。
  final int goalSteps;

  /// 当日消耗卡路里（待后端补充字段；缺失时按 0 渲染）。
  final double calories;

  /// 当日 24 小时逐时步数（待后端补充字段；缺失或长度非 24 时按无数据渲染）。
  final List<int> hourlySteps;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final DateTime? lastSyncedAt;
}

/// 项圈 GPS 公里数趋势（`GET .../activity/gps_distance_trend`）。
///
/// 按自然日返回最近 N 天（7/15/30）的 GPS 总公里数，每天一个统计点，
/// 缺数据日期由服务端补 `distanceKm = 0`。
final class HomeGpsDistanceTrend {
  HomeGpsDistanceTrend({
    required this.petId,
    required this.license,
    required this.days,
    required List<HomeDailyDistancePoint> points,
  }) : points = List<HomeDailyDistancePoint>.unmodifiable(points);

  final String petId;
  final String license;
  final int days;
  final List<HomeDailyDistancePoint> points;
}

final class HomeDailyDistancePoint {
  const HomeDailyDistancePoint({required this.date, required this.distanceKm});

  /// 自然日 UTC 零点；展示时需转本地日期。
  final DateTime date;
  final double distanceKm;
}

/// 饮水 / 进食明细的统计档位。
enum HomeMetricRange {
  today,
  yesterday,
  sevenDays;

  /// 接口查询值与详情页 tab 标识（`today` / `yesterday` / `7d`）。
  ///
  /// 服务端会在响应里回显同一取值，客户端据此判断一份明细属于哪个档位
  /// （见 `HomeDailyDetailState.currentDetail`）：档位取值口径只此一处，
  /// 接口查询参数与档位比对都从这里取。
  String get wireValue => switch (this) {
    HomeMetricRange.today => 'today',
    HomeMetricRange.yesterday => 'yesterday',
    HomeMetricRange.sevenDays => '7d',
  };
}

enum HomeMetricSource { device, manual, unknown }

enum HomeMetricValidation { valid, pending, invalid, unknown }

final class HomeMetricTrendPoint {
  const HomeMetricTrendPoint({
    required this.date,
    required this.amount,
    required this.count,
  });

  final DateTime date;
  final int amount;
  final int count;
}

final class HomeMetricEvent {
  const HomeMetricEvent({
    required this.eventId,
    required this.amount,
    required this.occurredAt,
    required this.source,
    required this.validation,
    this.petId,
    this.deviceId,
    this.uploadedAt,
  });

  final String eventId;
  final String? petId;
  final String? deviceId;
  final int amount;
  final DateTime occurredAt;
  final DateTime? uploadedAt;
  final HomeMetricSource source;
  final HomeMetricValidation validation;
}

final class HomeMetricDetail {
  HomeMetricDetail({
    required this.petId,
    required this.range,
    required this.summary,
    required List<HomeMetricTrendPoint> trend,
    required List<HomeMetricEvent> events,
    required this.total,
    required this.page,
    required this.pageSize,
  }) : trend = List<HomeMetricTrendPoint>.unmodifiable(trend),
       events = List<HomeMetricEvent>.unmodifiable(events);

  final String petId;
  final HomeMetricRange range;
  final HomeCareMetric summary;
  final List<HomeMetricTrendPoint> trend;
  final List<HomeMetricEvent> events;
  final int total;
  final int page;
  final int pageSize;
}

final class HomeMovementTrendPoint {
  const HomeMovementTrendPoint({
    required this.date,
    required this.durationMinutes,
    required this.distanceMeters,
  });

  final DateTime date;
  final int durationMinutes;
  final int distanceMeters;
}

final class HomeMovementSegment {
  const HomeMovementSegment({
    required this.segmentId,
    required this.startedAt,
    required this.endedAt,
    required this.durationMinutes,
    required this.distanceMeters,
    this.routeId,
    this.intensity = HomeActivityIntensity.unknown,
    this.sourceDeviceId,
  });

  final String segmentId;
  final String? routeId;
  final DateTime startedAt;
  final DateTime endedAt;
  final int durationMinutes;
  final int distanceMeters;
  final HomeActivityIntensity intensity;
  final String? sourceDeviceId;
}

final class HomeMovementOverview {
  HomeMovementOverview({
    required this.summary,
    required List<HomeMovementTrendPoint> trend,
    required List<HomeMovementSegment> segments,
  }) : trend = List<HomeMovementTrendPoint>.unmodifiable(trend),
       segments = List<HomeMovementSegment>.unmodifiable(segments);

  final HomeMovementSummary summary;
  final List<HomeMovementTrendPoint> trend;
  final List<HomeMovementSegment> segments;
}

final class HomeRouteDetail {
  HomeRouteDetail({
    required this.petId,
    required this.routeId,
    required this.routeStatus,
    required this.startedAt,
    required this.endedAt,
    required this.distanceMeters,
    required this.lastSyncedAt,
    required List<String> sourceDeviceIds,
    required List<HomeGeoPoint> points,
    required List<HomeMovementSegment> segments,
  }) : sourceDeviceIds = List<String>.unmodifiable(sourceDeviceIds),
       points = List<HomeGeoPoint>.unmodifiable(points),
       segments = List<HomeMovementSegment>.unmodifiable(segments);

  final String petId;
  final String routeId;
  final HomeRouteStatus routeStatus;
  final DateTime startedAt;
  final DateTime endedAt;
  final int distanceMeters;
  final DateTime lastSyncedAt;
  final List<String> sourceDeviceIds;
  final List<HomeGeoPoint> points;
  final List<HomeMovementSegment> segments;
}
