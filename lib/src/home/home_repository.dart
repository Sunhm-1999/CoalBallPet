import 'dart:async';

import '../auth/session_store.dart';
import '../data/pet_sex.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'home_failure_mapper.dart';
import 'home_api.dart';
import 'home_models.dart';
import 'pet_age_stage.dart';
import 'pet_age_stage_store.dart';

enum HomeFailureKind {
  unauthenticated,
  permissionDenied,
  notFound,
  validation,
  conflict,
  rateLimited,
  cancelled,
  timeout,
  connection,
  serviceUnavailable,
  contract,
  unsupportedPlatform,
  sessionStorage,

  /// **该环境没有部署这个功能**：网关侧路由未注册时给 `404`（新一代服务端口径，
  /// 旧版是 `503 + COMMON_UPSTREAM_UNAVAILABLE`）。
  ///
  /// 与 [notFound] 的区别是「资源不存在」还是「功能不存在」：前者要展示/退出，
  /// 后者要**隐藏入口、不弹错误**。是否可用由各 feature 自己判（例如宠物专属形象
  /// 把「404 + 非 SPINE_PET_ 码」判成这一档），不在通用映射里默认改口径。
  featureNotDeployed,
  unknown,
}

final class HomeFailure {
  const HomeFailure({
    required this.kind,
    this.serverCode,
    this.cause,
    this.stackTrace,
  });

  final HomeFailureKind kind;
  final String? serverCode;
  final Object? cause;
  final StackTrace? stackTrace;
}

sealed class HomeResult<T> {
  const HomeResult();
}

final class HomeSucceeded<T> extends HomeResult<T> {
  const HomeSucceeded(this.value);

  final T value;
}

final class HomeFailed<T> extends HomeResult<T> {
  const HomeFailed(this.failure);

  final HomeFailure failure;
}

abstract interface class HomeRepository {
  /// 账号下的**全部**宠物。
  ///
  /// 服务端是分页接口，实现需按页拉完（`RemoteHomeRepository._fetchAllPets`）：
  /// 首页宠物卡、切换宠物、我的-宠物、启动预取共用这一份，少拉一页就会让第 21 只
  /// 以后的宠物在所有入口消失。
  Future<HomeResult<List<HomePet>>> getPets({
    RequestCancellation? cancellation,
  });

  Future<HomeResult<void>> selectCurrentPet({
    required String petId,
    RequestCancellation? cancellation,
  });

  /// 更新宠物资料（`POST /furball_home/users/pets/{petId}`）。
  ///
  /// [avatarObjectKey] 是**头像覆盖值**：为空时沿用 [pet] 自带的头像（原语义，
  /// 例如「我的 · 宠物资料」改名字/性别/生日时把现有头像原样回传）；非空时用它
  /// 覆盖，用于「换一张照片当这只宠物的头像」这条链路（专属形象生成要先让服务端
  /// 拿这张照片当生成源——服务端按 `pet.avatar_object_key` 取源）。
  ///
  /// [species] / [breed] 是 2026-10-19 起可改的「物种与品种」，与建档接口同一套值；
  /// 两者都为空 = **不改身份**，服务端保持原值（老路径「只改昵称 / 性别 / 生日」
  /// 的请求体不变）。详情页的品种选择器一次性把两项一起给过来。
  Future<HomeResult<HomePet>> updatePet({
    required HomePet pet,
    required String name,
    required PetSex sex,
    required DateTime birthDate,
    String? avatarObjectKey,
    HomePetSpecies? species,
    String? breed,
    RequestCancellation? cancellation,
  });

  /// 保存宠物**当前体重**（`POST /furball_home/users/pets/{petId}/weight`）。
  ///
  /// 与 [updatePet] 分开：只带一个数值，不触碰昵称 / 性别 / 生日等档案字段；
  /// 服务端只允许所有者调用，分享宠物会返回 404（客户端在 UI 层就不展示编辑入口）。
  /// 成功后返回带最新 `weightKg` 的宠物，调用方用它刷新 `homePageStateProvider`。
  Future<HomeResult<HomePet>> updatePetWeight({
    required String petId,
    required double weightKg,
    RequestCancellation? cancellation,
  });

  Future<HomeResult<HomeDashboardSnapshot>> getDashboard({
    required HomePet pet,
    required DateTime localDate,
    RequestCancellation? cancellation,
  });

  Future<HomeResult<HomeMetricDetail>> getMetricDetail({
    required String petId,
    required HomeMetricKind kind,
    required DateTime localDate,
    required HomeMetricRange range,
    RequestCancellation? cancellation,
  });

  Future<HomeResult<HomeMovementOverview>> getMovementOverview({
    required String petId,
    required String range,
    RequestCancellation? cancellation,
  });

  Future<HomeResult<HomeRouteDetail>> getRouteDetail({
    required String petId,
    required String routeId,
    required bool thumbnail,
    RequestCancellation? cancellation,
  });

  Future<HomeResult<List<HomeGeoPoint>>> getTodayGpsTrack({
    required String petId,
    required String license,
    required DateTime localDate,
    RequestCancellation? cancellation,
  });

  Future<HomeResult<HomeGpsDistanceTrend>> getGpsDistanceTrend({
    required String petId,
    required String license,
    required int days,
    RequestCancellation? cancellation,
  });

  Future<HomeResult<HomeVoiceResolution>> resolveVoiceNextAction({
    required String petId,
    RequestCancellation? cancellation,
  });
}

/// 「删除自有宠物」的写能力接口。
///
/// 与 [HomeRepository] 的读列表能力**分开**：删除是可选写能力，不是每个测试 / 预览
/// 替身都必须实现；页面按 `is PetDeletionRepository` 取用，生产与预览仓库实现它。
///
/// 契约（后端已上线）：固定 POST、body 是空对象、`petId` 只走 path；只有宠物
/// 所有者可调用，分享成员 / 非成员统一 `404 USER_PET_NOT_FOUND`；成功只代表
/// 「已从服务端可见列表移除、清理任务已入队」，档案 / 图片 / 时序数据由后端
/// **异步**清理。接口天然幂等，客户端不生成 `idempotencyKey`、不轮询进度。
abstract interface class PetDeletionRepository {
  Future<HomeResult<void>> deletePet({
    required String petId,
    RequestCancellation? cancellation,
  });
}

final class RemoteHomeRepository
    implements HomeRepository, PetDeletionRepository {
  const RemoteHomeRepository(
    this._api,
    this._idempotencyKeyFactory, {
    this.ageStageStore,
  });

  /// 宠物清单翻页次数兜底（`HomeApi.petsAllPageSize` × 50 = 2500 只；服务端把
  /// `pageSize` 截断到 20 时仍是 1000 只），避免服务端分页异常时无限请求。
  static const _petsMaxPages = 50;

  final HomeApi _api;
  final String Function() _idempotencyKeyFactory;

  /// 年龄阶段的本机兜底（过渡期，见 [PetAgeStageStore]）。
  ///
  /// 服务端 `pet` 档案上还没有 `ageStage`；建档时写下的档位从这份本机存储补进来，
  /// 服务端将来回带 `ageStage` 时**服务端值优先**（`pet.ageStage ?? local`）。
  final PetAgeStageStore? ageStageStore;

  @override
  Future<HomeResult<List<HomePet>>> getPets({
    RequestCancellation? cancellation,
  }) => _perform(() => _fetchAllPets(cancellation));

  /// 服务端没给 `ageStage` 时补上本机建档兜底；服务端给了就原样返回。
  Future<HomePet> _withLocalAgeStage(HomePet pet) async {
    if (pet.ageStage != null) return pet;
    final stage = (await ageStageStore?.readAll())?[pet.petId];
    return stage == null ? pet : pet.withAgeStage(stage);
  }

  /// 逐页拉完账号下的全部宠物。
  ///
  /// 该接口是分页的（`pets,total,page,pageSize`），而宠物清单在本 App 里处处被当作
  /// 全量使用：首页宠物卡与切换宠物、我的-宠物、启动预取共用这一份。只取第一页时，
  /// 第 21 只以后的宠物会在所有入口集体消失——新建宠物后首页按 `preferredPetId`
  /// 找不到它，就静默回退到 `pets.first`，现象是「建档成功却没反应、新宠物看不到」
  /// （2026-10-02 真机日志：账号 21 只宠物，新建的比格排在第 22 条，首页随即切到了
  /// 列表第一只哈士奇）。
  ///
  /// 单页大小用契约上限 [HomeApi.petsAllPageSize]（50）而不是默认的 20：20 只以上的
  /// 账号因此少一个往返（真机日志：31 只宠物的第 2 页 295ms~5s 不等，一超时整次刷新
  /// 就失败）。服务端截断 `pageSize` 时按**回包值**继续翻页，语义不变。
  ///
  /// 收口条件（任一命中即停，保证请求有界）：
  /// - 已取条数 ≥ 服务端 `total`；
  /// - 本页不足一页——按**服务端回包的** `pageSize` 判断，服务端截断 pageSize 时不会漏拉；
  /// - 本页没有新增宠物——服务端忽略 `page` 重复返回同一批时的兜底。
  ///
  /// 后两种异常收口返回**已取到的部分**（重复项按 `petId` 丢弃，列表不会出现重复
  /// 卡片）：这份清单是首页首屏的硬依赖，服务端分页异常时给到已有数据优于整页报错；
  /// 传输层错误（某页 4xx/5xx、超时、取消）仍按原语义整次失败。
  Future<List<HomePet>> _fetchAllPets(RequestCancellation? cancellation) async {
    final pets = <HomePet>[];
    final seenPetIds = <String>{};
    // 本机年龄阶段兜底只读一次，避免每页 / 每只宠物各读一遍 SharedPreferences。
    final localAgeStages =
        await ageStageStore?.readAll() ?? const <String, PetAgeStage>{};
    for (var page = 1; page <= _petsMaxPages; page += 1) {
      final result = await _api.getPets(
        page: page,
        pageSize: HomeApi.petsAllPageSize,
        cancellation: cancellation,
      );
      var added = 0;
      for (final pet in result.pets) {
        if (seenPetIds.add(pet.petId)) {
          // 服务端回带的 ageStage 优先；没给（字段尚未落地 / 老服务端）才用本机兜底。
          final localStage = localAgeStages[pet.petId];
          pets.add(
            pet.ageStage == null && localStage != null
                ? pet.withAgeStage(localStage)
                : pet,
          );
          added += 1;
        }
      }
      if (added == 0) break;
      if (pets.length >= result.total) break;
      if (result.pets.length < result.pageSize) break;
    }
    return List<HomePet>.unmodifiable(pets);
  }

  @override
  Future<HomeResult<void>> selectCurrentPet({
    required String petId,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.selectCurrentPet(petId: petId, cancellation: cancellation),
  );

  @override
  Future<HomeResult<void>> deletePet({
    required String petId,
    RequestCancellation? cancellation,
  }) =>
      _perform(() => _api.deletePet(petId: petId, cancellation: cancellation));

  @override
  Future<HomeResult<HomePet>> updatePet({
    required HomePet pet,
    required String name,
    required PetSex sex,
    required DateTime birthDate,
    String? avatarObjectKey,
    HomePetSpecies? species,
    String? breed,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    // 头像：显式覆盖优先，其次沿用宠物自带的头像（原本的语义）。
    final avatar = (avatarObjectKey ?? pet.avatarObjectKey)?.trim();
    final update = await _api.updatePet(
      pet.petId,
      HomePetUpdateRequest(
        name: name.trim(),
        sex: sex,
        birthDate: _requestDate(birthDate),
        avatarObjectKey: avatar == null || avatar.isEmpty ? null : avatar,
        species: species,
        breed: breed,
        idempotencyKey: _idempotencyKeyFactory(),
      ),
      cancellation: cancellation,
    );
    return _withLocalAgeStage(update.pet);
  });

  @override
  Future<HomeResult<HomePet>> updatePetWeight({
    required String petId,
    required double weightKg,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    final pet = await _api.updatePetWeight(
      petId.trim(),
      weightKg,
      cancellation: cancellation,
    );
    return _withLocalAgeStage(pet);
  });

  @override
  Future<HomeResult<HomeDashboardSnapshot>> getDashboard({
    required HomePet pet,
    required DateTime localDate,
    RequestCancellation? cancellation,
  }) {
    return _perform(() async {
      final date = _requestDate(localDate);
      final dashboardParts = await Future.wait<Object?>(<Future<Object?>>[
        _api.getDeviceCapabilities(
          petId: pet.petId,
          cancellation: cancellation,
        ),
        _api.getCareSummary(
          petId: pet.petId,
          date: date,
          cancellation: cancellation,
        ),
        _api.getVoiceBubble(petId: pet.petId, cancellation: cancellation),
      ], eagerError: true);
      final capabilities = dashboardParts[0] as HomeDeviceCapabilities;
      final license = _collarLicense(capabilities);
      final activityStats = await _loadActivityStats(
        petId: pet.petId,
        date: date,
        license: license,
        cancellation: cancellation,
      );
      return HomeDashboardSnapshot(
        pet: pet,
        deviceCapabilities: capabilities,
        care: dashboardParts[1] as HomeCareSummary,
        voice: dashboardParts[2] as HomeVoiceBubble,
        activityStats: activityStats,
      );
    });
  }

  String _collarLicense(HomeDeviceCapabilities capabilities) {
    for (final item in capabilities.items) {
      if (item.deviceType == HomeDeviceType.collar) {
        final license = item.license?.trim();
        if (license != null && license.isNotEmpty) return license;
      }
    }
    return '';
  }

  /// 加载运动统计；无 license 或接口失败时返回 null，不影响首页快照。
  Future<HomeActivityStats?> _loadActivityStats({
    required String petId,
    required String date,
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (license.isEmpty) return null;
    try {
      return await _api.getActivityStats(
        petId: petId,
        date: date,
        license: license,
        cancellation: cancellation,
      );
    } on Object {
      return null;
    }
  }

  @override
  Future<HomeResult<HomeMetricDetail>> getMetricDetail({
    required String petId,
    required HomeMetricKind kind,
    required DateTime localDate,
    required HomeMetricRange range,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getMetricDetail(
      petId: petId,
      kind: kind,
      date: _requestDate(localDate),
      range: range,
      cancellation: cancellation,
    ),
  );

  @override
  Future<HomeResult<HomeMovementOverview>> getMovementOverview({
    required String petId,
    required String range,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getMovementOverview(
      petId: petId,
      range: range,
      cancellation: cancellation,
    ),
  );

  @override
  Future<HomeResult<HomeRouteDetail>> getRouteDetail({
    required String petId,
    required String routeId,
    required bool thumbnail,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getRouteDetail(
      petId: petId,
      routeId: routeId,
      thumbnail: thumbnail,
      cancellation: cancellation,
    ),
  );

  @override
  Future<HomeResult<List<HomeGeoPoint>>> getTodayGpsTrack({
    required String petId,
    required String license,
    required DateTime localDate,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getTodayGpsTrack(
      petId: petId,
      date: _requestDate(localDate),
      license: license,
      cancellation: cancellation,
    ),
  );

  @override
  Future<HomeResult<HomeGpsDistanceTrend>> getGpsDistanceTrend({
    required String petId,
    required String license,
    required int days,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getGpsDistanceTrend(
      petId: petId,
      license: license,
      days: days,
      cancellation: cancellation,
    ),
  );

  @override
  Future<HomeResult<HomeVoiceResolution>> resolveVoiceNextAction({
    required String petId,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.resolveVoiceNextAction(petId: petId, cancellation: cancellation),
  );

  Future<HomeResult<T>> _perform<T>(Future<T> Function() request) async {
    try {
      return HomeSucceeded<T>(await request());
    } on ApiException catch (error, stackTrace) {
      return HomeFailed<T>(mapApiFailureToHomeFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return HomeFailed<T>(
        HomeFailure(
          kind: HomeFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on SessionStoreException catch (error) {
      return HomeFailed<T>(
        HomeFailure(
          kind: HomeFailureKind.sessionStorage,
          cause: error.cause,
          stackTrace: error.stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return HomeFailed<T>(
        HomeFailure(
          kind: HomeFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}

String _requestDate(DateTime localDate) {
  final year = localDate.year.toString().padLeft(4, '0');
  final month = localDate.month.toString().padLeft(2, '0');
  final day = localDate.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

/// Explicit deterministic data for widget previews and visual regression.
/// Production assembly always uses [RemoteHomeRepository].
/// 预览 / 出图模式下的删除接口结果（只用于本地演示，不接生产）。
///
/// 生产走 [RemoteHomeRepository]；这里给三种可切换结果，覆盖成功、`404` 与
/// `500` 三条 UI 分支，避免预览 / 出图时只能看到成功态。
enum PreviewPetDeleteOutcome { success, notFound, serviceUnavailable }

final class PreviewHomeRepository
    implements HomeRepository, PetDeletionRepository {
  const PreviewHomeRepository({
    this.initialPet,
    this.petDeleteOutcome = PreviewPetDeleteOutcome.success,
  });

  final HomePet? initialPet;
  final PreviewPetDeleteOutcome petDeleteOutcome;

  static final _date = DateTime.utc(2026, 7, 23);
  static const _pet = HomePet(
    petId: 'pet-mq',
    name: '毛球',
    species: HomePetSpecies.dog,
    relationship: HomePetRelationship.owner,
    ageYears: 2,
    breed: '萨摩耶',
    sex: PetSex.male,
  );
  static const _secondPet = HomePet(
    petId: 'pet-ng',
    name: '年糕',
    species: HomePetSpecies.cat,
    relationship: HomePetRelationship.owner,
    ageYears: 0,
    breed: '英短',
    sex: PetSex.female,
  );

  @override
  Future<HomeResult<List<HomePet>>> getPets({
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    final preferred = initialPet;
    return HomeSucceeded<List<HomePet>>(<HomePet>[
      ?preferred,
      if (preferred?.petId != _pet.petId) _pet,
      if (preferred?.petId != _secondPet.petId) _secondPet,
    ]);
  }

  @override
  Future<HomeResult<void>> selectCurrentPet({
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return const HomeSucceeded<void>(null);
  }

  @override
  Future<HomeResult<void>> deletePet({
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return switch (petDeleteOutcome) {
      PreviewPetDeleteOutcome.success => const HomeSucceeded<void>(null),
      PreviewPetDeleteOutcome.notFound => const HomeFailed<void>(
        HomeFailure(
          kind: HomeFailureKind.notFound,
          serverCode: 'USER_PET_NOT_FOUND',
        ),
      ),
      PreviewPetDeleteOutcome.serviceUnavailable => const HomeFailed<void>(
        HomeFailure(
          kind: HomeFailureKind.serviceUnavailable,
          serverCode: 'INTERNAL_ERROR',
        ),
      ),
    };
  }

  @override
  Future<HomeResult<HomePet>> updatePet({
    required HomePet pet,
    required String name,
    required PetSex sex,
    required DateTime birthDate,
    String? avatarObjectKey,
    HomePetSpecies? species,
    String? breed,
    RequestCancellation? cancellation,
  }) async => const HomeFailed<HomePet>(
    HomeFailure(kind: HomeFailureKind.unsupportedPlatform),
  );

  @override
  Future<HomeResult<HomePet>> updatePetWeight({
    required String petId,
    required double weightKg,
    RequestCancellation? cancellation,
  }) async => const HomeFailed<HomePet>(
    HomeFailure(kind: HomeFailureKind.unsupportedPlatform),
  );

  @override
  Future<HomeResult<HomeDashboardSnapshot>> getDashboard({
    required HomePet pet,
    required DateTime localDate,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return HomeSucceeded<HomeDashboardSnapshot>(_dashboard(pet));
  }

  HomeDashboardSnapshot _dashboard(HomePet pet) {
    final now = DateTime.utc(2026, 7, 23, 10, 32);
    return HomeDashboardSnapshot(
      pet: pet,
      deviceCapabilities: HomeDeviceCapabilities(
        petId: pet.petId,
        items: <HomeDeviceCapability>[
          HomeDeviceCapability(
            deviceType: HomeDeviceType.camera,
            bindingStatus: HomeDeviceBindingStatus.bound,
            deviceId: 'device-camera-01',
            deviceName: '客厅摄像机',
            license: 'MQ-PREVIEW-CAM-001',
            capabilities: <String>['media'],
          ),
          HomeDeviceCapability(
            deviceType: HomeDeviceType.feeder,
            bindingStatus: HomeDeviceBindingStatus.bound,
            deviceId: 'device-feeder-01',
            deviceName: '厨房喂食器',
            capabilities: <String>['food'],
          ),
          HomeDeviceCapability(
            deviceType: HomeDeviceType.litterBox,
            bindingStatus: HomeDeviceBindingStatus.bound,
            deviceId: 'device-litter-01',
            deviceName: '客厅猫砂盆',
            capabilities: <String>['litter'],
          ),
          HomeDeviceCapability(
            deviceType: HomeDeviceType.collar,
            bindingStatus: HomeDeviceBindingStatus.bound,
            deviceId: 'device-collar-01',
            deviceName: '毛球智能项圈',
            license: 'MQ-PREVIEW-001',
            capabilities: <String>['activity'],
          ),
          HomeDeviceCapability(
            deviceType: HomeDeviceType.waterFountain,
            bindingStatus: HomeDeviceBindingStatus.bound,
            deviceId: 'device-water-01',
            deviceName: '客厅饮水机',
            capabilities: <String>['water'],
          ),
        ],
      ),
      care: HomeCareSummary(
        petId: pet.petId,
        date: _date,
        water: HomeCareMetric(
          status: HomeCareStatus.ready,
          amount: pet.petId == _pet.petId ? 680 : 210,
          count: pet.petId == _pet.petId ? 4 : 5,
          lastOccurredAt: DateTime.utc(2026, 7, 23, 10, 24),
          lastSyncedAt: DateTime.utc(2026, 7, 23, 10, 25),
          deviceName: '客厅饮水机',
        ),
        food: HomeCareMetric(
          status: HomeCareStatus.ready,
          amount: pet.petId == _pet.petId ? 85 : 72,
          count: pet.petId == _pet.petId ? 2 : 3,
          lastOccurredAt: DateTime.utc(2026, 7, 23, 12, 10),
          lastSyncedAt: DateTime.utc(2026, 7, 23, 12, 11),
          deviceName: '厨房喂食器',
        ),
      ),
      voice: HomeVoiceBubble(
        petId: pet.petId,
        mode: HomeVoiceBubbleMode.translated,
        translation: '主人，陪我玩一会儿',
        eventId: 'voice-1001',
        occurredAt: now,
        hasPlayableAudio: true,
        audioDuration: const Duration(milliseconds: 4200),
        quota: HomeVoiceQuota(
          dailyLimit: 50,
          used: 1,
          remaining: 49,
          resetsAt: DateTime.utc(2026, 7, 24),
        ),
        translationCost: 3,
        walletBalance: 1280,
        serverTime: now,
      ),
      activityStats: HomeActivityStats(
        petId: pet.petId,
        date: _date,
        durationMinutes: 68,
        durationChangeMinutes: 12,
        distanceKm: 1.84,
        intensity: HomeActivityIntensity.moderate,
        segmentCount: 2,
        // 与「毛球运动健康 · 模拟」演示数据保持一致，供预览/视觉测试使用。
        steps: 2680,
        goalSteps: 10000,
        calories: 180,
        hourlySteps: const <int>[
          0,
          0,
          0,
          0,
          0,
          0,
          80,
          240,
          420,
          360,
          180,
          90,
          60,
          50,
          70,
          160,
          320,
          380,
          220,
          50,
          0,
          0,
          0,
          0,
        ],
        startedAt: DateTime.utc(2026, 7, 23, 7, 12),
        endedAt: DateTime.utc(2026, 7, 23, 8, 20),
        lastSyncedAt: now,
      ),
    );
  }

  @override
  Future<HomeResult<HomeMetricDetail>> getMetricDetail({
    required String petId,
    required HomeMetricKind kind,
    required DateTime localDate,
    required HomeMetricRange range,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    final water = kind == HomeMetricKind.water;
    final baseAmount = water ? 680 : 85;
    final baseCount = water ? 4 : 2;
    final amount = switch (range) {
      HomeMetricRange.yesterday => (baseAmount * .88).round(),
      HomeMetricRange.sevenDays => (baseAmount * 6.4).round(),
      HomeMetricRange.today => baseAmount,
    };
    final count = switch (range) {
      HomeMetricRange.yesterday => baseCount - 1,
      HomeMetricRange.sevenDays => baseCount * 6,
      HomeMetricRange.today => baseCount,
    };
    final events = range == HomeMetricRange.today
        ? (water
              ? <HomeMetricEvent>[
                  _event('water-1', 180, 8, 6),
                  _event('water-2', 160, 9, 12),
                  _event('water-3', 170, 9, 48),
                  _event('water-4', 170, 10, 24),
                ]
              : <HomeMetricEvent>[
                  _event('food-1', 40, 8, 15),
                  _event('food-2', 45, 12, 10),
                ])
        : const <HomeMetricEvent>[];
    return HomeSucceeded<HomeMetricDetail>(
      HomeMetricDetail(
        petId: petId,
        range: range,
        summary: HomeCareMetric(
          status: HomeCareStatus.ready,
          amount: amount,
          count: count,
          lastOccurredAt: range == HomeMetricRange.today
              ? DateTime.utc(2026, 7, 23, water ? 10 : 12, water ? 24 : 10)
              : null,
          lastSyncedAt: DateTime.utc(
            2026,
            7,
            23,
            water ? 10 : 12,
            water ? 25 : 11,
          ),
          deviceName: water ? '客厅饮水机' : '厨房喂食器',
        ),
        trend: List<HomeMetricTrendPoint>.generate(
          7,
          (index) => HomeMetricTrendPoint(
            date: _date.subtract(Duration(days: 6 - index)),
            amount: (baseAmount * (.72 + index * .04)).round(),
            count: baseCount,
          ),
        ),
        events: events,
        total: events.length,
        page: 1,
        pageSize: 20,
      ),
    );
  }

  HomeMetricEvent _event(String id, int amount, int hour, int minute) {
    return HomeMetricEvent(
      eventId: id,
      amount: amount,
      occurredAt: DateTime.utc(2026, 7, 23, hour, minute),
      source: HomeMetricSource.device,
      validation: HomeMetricValidation.valid,
      deviceId: 'device-preview',
    );
  }

  @override
  Future<HomeResult<HomeMovementOverview>> getMovementOverview({
    required String petId,
    required String range,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    // Preview has no movement data; cancelled-style failure keeps the detail
    // page in a quiet empty state instead of surfacing a misleading error.
    return const HomeFailed<HomeMovementOverview>(
      HomeFailure(kind: HomeFailureKind.cancelled),
    );
  }

  @override
  Future<HomeResult<HomeRouteDetail>> getRouteDetail({
    required String petId,
    required String routeId,
    required bool thumbnail,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return const HomeFailed<HomeRouteDetail>(
      HomeFailure(kind: HomeFailureKind.cancelled),
    );
  }

  @override
  Future<HomeResult<List<HomeGeoPoint>>> getTodayGpsTrack({
    required String petId,
    required String license,
    required DateTime localDate,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    // Preview 不提供轨迹数据，保持空态。
    return const HomeSucceeded<List<HomeGeoPoint>>(<HomeGeoPoint>[]);
  }

  @override
  Future<HomeResult<HomeGpsDistanceTrend>> getGpsDistanceTrend({
    required String petId,
    required String license,
    required int days,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    const previewValues = <double>[0.0, 0.42, 0.68, 1.05, 0.9, 1.25, 1.84];
    final points = List<HomeDailyDistancePoint>.generate(
      days,
      (index) => HomeDailyDistancePoint(
        date: _date.subtract(Duration(days: days - 1 - index)),
        distanceKm: previewValues[index % previewValues.length],
      ),
    );
    return HomeSucceeded<HomeGpsDistanceTrend>(
      HomeGpsDistanceTrend(
        petId: petId,
        license: license,
        days: days,
        points: points,
      ),
    );
  }

  @override
  Future<HomeResult<HomeVoiceResolution>> resolveVoiceNextAction({
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return const HomeSucceeded<HomeVoiceResolution>(
      HomeVoiceResolution(
        action: HomeVoiceNextAction.purchase,
        route: '/devices/recommendations?context=voice',
        recommendedSkuIds: <String>['sku-collar-voice-01'],
        returnTo: 'home_pet_voice',
      ),
    );
  }

  HomeFailed<T> _cancelled<T>() =>
      HomeFailed<T>(const HomeFailure(kind: HomeFailureKind.cancelled));
}
