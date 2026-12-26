import '../auth/authenticated_api_client.dart';
import '../data/pet_sex.dart';
import '../network/api_timeouts.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';
import 'home_models.dart';
import 'pet_age_stage.dart';

final class HomeApi {
  const HomeApi(this._client);

  static const petsPath = '/furball_home/users/home/pets';
  static const careSummaryPath = '/furball_home/devices/home/care_summary';

  /// 宠物清单的单页大小：沿用首页原有口径（该值已在真机验证可用），
  /// 20 只以内的账号仍然只请求一次。
  static const petsPageSize = 20;

  /// **一次拉完账号下全部宠物**时用的单页大小：契约上限 50。
  ///
  /// 出处：`codex/api/service_gateway_api.md`「列表默认 `page=1`、`pageSize=20`，最大 50」。
  ///
  /// 为什么不用默认的 20（2026-11-11 真机日志）：宠物清单在本 App 里处处按**全量**使用，
  /// 20 只以上就必须多跑一个往返——同一账号 31 只宠物，第 2 页实测 295ms~**5004ms 超时**，
  /// 整次刷新会因为这一页被判失败。50 这一档下 31 只只需一次请求。
  /// 服务端若把 `pageSize` 截断，翻页循环用的是**回包里的** `pageSize`（见
  /// `RemoteHomeRepository._fetchAllPets`），行为与原来一致、不会漏拉。
  static const petsAllPageSize = 50;

  final AuthenticatedApiClient _client;

  Future<HomeDeviceCapabilities> getDeviceCapabilities({
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '/furball_home/devices/pets/${Uri.encodeComponent(petId)}/capabilities',
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return HomeDeviceCapabilities(
      petId: reader.requiredString('petId'),
      items: reader.objectList('items').map(_parseDeviceCapability).toList(),
    );
  }

  /// 宠物清单的**单页**请求（`GET /furball_home/users/home/pets`）。
  ///
  /// 应用层要的是「账号下全部宠物」，逐页拉完由 `RemoteHomeRepository.getPets`
  /// 负责（与设备清单同一范式）；本方法只取指定页，并把 `total` / 实际 `pageSize`
  /// 一并交给上层做翻页收口。
  Future<HomePetPage> getPets({
    int page = 1,
    int pageSize = petsPageSize,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      petsPath,
      query: <String, String>{'page': '$page', 'pageSize': '$pageSize'},
      cancellation: cancellation,
      // 单页实测 4.2s~5.0s（2026-11-11 真机日志）：默认 5s 会把正常响应判成超时。
      // 见 [ApiTimeouts.homePetList] 的出处与取值理由。
      timeout: ApiTimeouts.homePetList,
    );
    final reader = _jsonReader(response);
    final pets = reader.objectList('pets').map(_parsePet).toList();
    reader.requiredInt('page');
    return HomePetPage(
      pets: List<HomePet>.unmodifiable(pets),
      total: reader.requiredInt64('total'),
      pageSize: reader.requiredInt('pageSize'),
    );
  }

  Future<void> selectCurrentPet({
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    await _client.postJson(
      '/furball_home/users/pets/${Uri.encodeComponent(petId)}/select',
      const <String, Object?>{},
      cancellation: cancellation,
    );
  }

  /// 删除一只**自有**宠物（`POST /furball_home/users/pets/{petId}/delete`）。
  ///
  /// 契约要点（2026-12-02 后端已上线）：
  /// * 固定 POST，**不是 HTTP DELETE**；body 是空对象，`petId` 只走 path；
  /// * 仅宠物所有者可调用，分享成员 / 非成员统一 `404 USER_PET_NOT_FOUND`；
  /// * 成功 `200`（统一响应 envelope 的 `code=OK`，`data={}`），客户端不依赖 data；
  /// * 天然幂等，**不生成 idempotencyKey**；网络超时 / 失败重试仍走传输层既有策略；
  /// * 成功只代表「从服务端可见列表移除、清理任务已入队」，真实档案 / 图片 /
  ///   时序数据由后端异步清理，客户端**不轮询、不展示进度**。
  Future<void> deletePet({
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    await _client.postJson(
      '/furball_home/users/pets/${Uri.encodeComponent(petId.trim())}/delete',
      const <String, Object?>{},
      cancellation: cancellation,
    );
  }

  Future<HomePetUpdate> updatePet(
    String petId,
    HomePetUpdateRequest request, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '/furball_home/users/pets/${Uri.encodeComponent(petId)}',
      request.toJson(),
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return HomePetUpdate(
      pet: _parsePet(reader.requiredObject('pet')),
      updatedAt: reader.requiredUnixDateTime('updatedAt'),
    );
  }

  /// 保存宠物**当前体重**（`POST /furball_home/users/pets/{petId}/weight`）。
  ///
  /// 2026-10-27 新增：体重已是服务端字段，不再写本机 SharedPreferences。
  /// 只带 `weightKg`，不用回传昵称 / 性别 / 生日——避免「只改体重」把别的设备刚改过的
  /// 档案字段用旧值覆盖。服务端只允许宠物所有者调用；分享宠物会得到 404。
  Future<HomePet> updatePetWeight(
    String petId,
    double weightKg, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '/furball_home/users/pets/${Uri.encodeComponent(petId)}/weight',
      <String, Object?>{'weightKg': weightKg},
      cancellation: cancellation,
    );
    return _parsePet(_jsonReader(response).requiredObject('pet'));
  }

  Future<HomeCareSummary> getCareSummary({
    required String petId,
    required String date,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      careSummaryPath,
      query: <String, String>{'petId': petId, 'date': date},
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return HomeCareSummary(
      petId: reader.requiredString('petId'),
      date: reader.requiredUnixDateTime('date'),
      water: _parseCareMetric(reader.requiredObject('water'), water: true),
      food: _parseCareMetric(reader.requiredObject('food'), water: false),
    );
  }

  Future<HomeVoiceBubble> getVoiceBubble({
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '/furball_home/devices/home/pets/${Uri.encodeComponent(petId)}/voice_bubble',
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    final bubble = _jsonReader(reader.requiredObject('bubble'));
    final quota = _jsonReader(reader.requiredObject('quota'));
    final pricing = _jsonReader(reader.requiredObject('pricing'));
    final wallet = _jsonReader(reader.requiredObject('wallet'));
    return HomeVoiceBubble(
      petId: reader.requiredString('petId'),
      mode: _voiceMode(bubble.requiredString('mode')),
      displayCode: bubble.optionalString('displayCode'),
      translation: bubble.optionalString('translation'),
      eventId: bubble.optionalString('eventId'),
      occurredAt: bubble.optionalUnixDateTime('occurredAt'),
      hasPlayableAudio: bubble.optionalBool('hasPlayableAudio') ?? false,
      audioUrl: bubble.optionalHttpsUri('audioUrl'),
      audioUrlExpiresAt: bubble.optionalUnixDateTime('audioUrlExpiresAt'),
      audioDuration: bubble.optionalDurationMs('audioDurationMs'),
      isNew: bubble.optionalBool('isNew') ?? false,
      quota: HomeVoiceQuota(
        dailyLimit: quota.requiredInt('dailyLimit'),
        used: quota.requiredInt('used'),
        remaining: quota.requiredInt('remaining'),
        resetsAt: quota.requiredUnixDateTime('resetsAt'),
      ),
      translationCost: pricing.requiredInt('translationCost'),
      walletBalance: wallet.requiredInt64('balance'),
      serverTime: reader.requiredUnixDateTime('serverTime'),
    );
  }

  Future<HomeVoiceResolution> resolveVoiceNextAction({
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '/furball_home/devices/pets/${Uri.encodeComponent(petId)}/voice_capability/resolve_next_action',
      const <String, Object?>{},
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return HomeVoiceResolution(
      action: _voiceNextAction(reader.requiredString('action')),
      route: reader.optionalString('route'),
      recommendedSkuIds: reader.stringList('recommendedSkuIds'),
      returnTo: reader.requiredString('returnTo'),
    );
  }

  Future<HomeMetricDetail> getMetricDetail({
    required String petId,
    required HomeMetricKind kind,
    required String date,
    required HomeMetricRange range,
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) async {
    final kindValue = kind == HomeMetricKind.water ? 'water' : 'food';
    final response = await _client.getJson(
      '/furball_home/devices/pets/${Uri.encodeComponent(petId)}/metrics/$kindValue',
      query: <String, String>{
        'date': date,
        'range': range.wireValue,
        'page': '$page',
        'pageSize': '$pageSize',
      },
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return HomeMetricDetail(
      petId: reader.requiredString('petId'),
      range: _metricRange(reader.requiredString('range')),
      summary: _parseCareMetric(
        reader.requiredObject('summary'),
        water: kind == HomeMetricKind.water,
      ),
      trend: reader.objectList('trend').map(_parseMetricTrend).toList(),
      events: reader
          .objectList('events')
          .map((item) => _parseMetricEvent(item, kind: kind))
          .toList(),
      total: reader.requiredInt64('total'),
      page: reader.requiredInt('page'),
      pageSize: reader.requiredInt('pageSize'),
    );
  }

  Future<HomeMovementOverview> getMovementOverview({
    required String petId,
    required String range,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '/furball_home/devices/pets/${Uri.encodeComponent(petId)}/movement_health/overview',
      query: <String, String>{'range': range},
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return HomeMovementOverview(
      summary: _parseMovementSummary(reader.requiredObject('summary')),
      trend: reader.objectList('trend').map(_parseMovementTrend).toList(),
      segments: reader.objectList('segments').map(_parseSegment).toList(),
    );
  }

  Future<HomeRouteDetail> getRouteDetail({
    required String petId,
    required String routeId,
    required bool thumbnail,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '/furball_home/devices/pets/${Uri.encodeComponent(petId)}/activity/routes/${Uri.encodeComponent(routeId)}',
      query: <String, String>{'detail': thumbnail ? 'thumbnail' : 'full'},
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    final route = _jsonReader(reader.requiredObject('route'));
    return HomeRouteDetail(
      petId: reader.requiredString('petId'),
      routeId: route.requiredString('routeId'),
      routeStatus: _routeStatus(route.requiredString('routeStatus')),
      startedAt: route.requiredUnixDateTime('startedAt'),
      endedAt: route.requiredUnixDateTime('endedAt'),
      distanceMeters: route.requiredInt('distanceM'),
      lastSyncedAt: route.requiredUnixDateTime('lastSyncedAt'),
      sourceDeviceIds: route.stringList('sourceDeviceIds'),
      points: reader.objectList('points').map(_parseGeoPoint).toList(),
      segments: reader.objectList('segments').map(_parseSegment).toList(),
    );
  }

  /// 获取宠物今日的 GPS 原始轨迹点。
  ///
  /// license 为项圈设备编号，后端未下发时可不传，由网关按宠物归集轨迹。
  Future<List<HomeGeoPoint>> getTodayGpsTrack({
    required String petId,
    required String date,
    String license = '',
    int page = 1,
    int pageSize = 5000,
    RequestCancellation? cancellation,
  }) async {
    final normalizedLicense = license.trim();
    final response = await _client.getJson(
      '/furball_home/devices/pets/${Uri.encodeComponent(petId)}/activity/gps_track',
      query: <String, String>{
        'date': date,
        'page': '$page',
        'pageSize': '$pageSize',
        if (normalizedLicense.isNotEmpty) 'license': normalizedLicense,
      },
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return reader
        .objectList('points')
        .map(_parseGeoPoint)
        .toList(growable: false);
  }

  /// 获取宠物某天的运动统计（项圈页面同款接口）。
  Future<HomeActivityStats> getActivityStats({
    required String petId,
    required String date,
    String license = '',
    RequestCancellation? cancellation,
  }) async {
    final normalizedLicense = license.trim();
    final response = await _client.getJson(
      '/furball_home/devices/pets/${Uri.encodeComponent(petId)}/activity/stats',
      query: <String, String>{
        'date': date,
        if (normalizedLicense.isNotEmpty) 'license': normalizedLicense,
      },
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return HomeActivityStats(
      petId: reader.requiredString('petId'),
      date: reader.requiredUnixDateTime('date'),
      durationMinutes: reader.requiredInt('durationMin'),
      durationChangeMinutes: reader.requiredInt('durationChangeMin'),
      distanceKm: reader.requiredDouble('distanceKm'),
      intensity: _activityIntensity(reader.optionalString('intensity') ?? ''),
      segmentCount: reader.optionalInt('segmentCount'),
      steps: reader.optionalInt('steps') ?? 0,
      goalSteps: reader.optionalInt('goalSteps') ?? 10000,
      calories: reader.optionalDouble('calories') ?? 0,
      hourlySteps: _hourlySteps(reader.source['hourlySteps']),
      startedAt: reader.optionalUnixDateTime('startedAt'),
      endedAt: reader.optionalUnixDateTime('endedAt'),
      lastSyncedAt: reader.optionalUnixDateTime('lastSyncedAt'),
    );
  }

  /// 获取指定项圈最近 N 天（7/15/30）的 GPS 公里数趋势。
  ///
  /// 窗口按账号业务时区计算并包含今天；服务端固定返回 [days] 个自然日点，
  /// 缺数据日期补 `distanceKm = 0`。`date` 为 UTC 零点毫秒的十进制字符串。
  Future<HomeGpsDistanceTrend> getGpsDistanceTrend({
    required String petId,
    required String license,
    required int days,
    RequestCancellation? cancellation,
  }) async {
    final normalizedLicense = license.trim();
    final response = await _client.getJson(
      '/furball_home/devices/pets/${Uri.encodeComponent(petId)}/activity/gps_distance_trend',
      query: <String, String>{
        if (normalizedLicense.isNotEmpty) 'license': normalizedLicense,
        'days': '$days',
      },
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return HomeGpsDistanceTrend(
      petId: reader.requiredString('petId'),
      license: reader.requiredString('license'),
      days: reader.requiredInt('days'),
      points: reader
          .objectList('points')
          .map((item) {
            final pointReader = _jsonReader(item);
            return HomeDailyDistancePoint(
              date: pointReader.requiredUnixDateTime('date'),
              distanceKm: pointReader.requiredDouble('distanceKm'),
            );
          })
          .toList(growable: false),
    );
  }
}

/// 解析 24 小时逐时步数；字段缺失、长度非 24 或含非法值时按无数据（空列表）处理。
List<int> _hourlySteps(Object? value) {
  if (value is! List || value.length != 24) return const <int>[];
  final result = <int>[];
  for (final item in value) {
    if (item is! int || item < 0) return const <int>[];
    result.add(item);
  }
  return List<int>.unmodifiable(result);
}

HomePet _parsePet(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return HomePet(
    petId: reader.requiredString('petId'),
    name: reader.requiredString('name'),
    // `species` 走**容错**解析，不做 `requiredString`：存量宠物里存在「物种未确权」的数据
    // （键缺失 / 空串 / `PET_SPECIES_UNSPECIFIED` / 脏值）。服务端对这类数据**不报错**，
    // 只是出片时按犬兜底（《给 App 的对接核对单 · 猫狗双物种》§三.1：species 空就是静默按犬），
    // 所以客户端也不该把整条响应判成契约错 —— 那会让这类宠物连列表都进不去，用户更没有
    // 机会补物种。未知一律收敛成 [HomePetSpecies.unknown]，由详情页放开物种选择器做一次性
    // 确权（见 `profile_page.dart` 的 `_petSpeciesUnconfirmed`）；用户可见的展示与业务分流
    // 各自按既有兜底口径处理（首页房间内容 / 知识问答等仍按犬兜底）。
    species: _petSpecies(reader.optionalString('species') ?? ''),
    relationship: _petRelationship(reader.requiredString('relationship')),
    birthDate: reader.optionalUnixDateTime('birthDate'),
    ageYears: reader.optionalInt('ageYears'),
    avatarUrl: reader.optionalHttpsUri('avatarUrl')?.toString(),
    avatarObjectKey: reader.optionalString('avatarObjectKey'),
    // 云端帧动画素材集 id（服务端按品种别名匹配后下发）；空表示回退包内素材。
    homeAnimationSetId: _optionalSetId(
      reader.optionalString('homeAnimationSetId'),
    ),
    breed: reader.optionalString('breed'),
    // 年龄阶段：服务端字段落地后回带机器码；缺失 / 脏值按未指定处理，不判整条失败。
    ageStage: PetAgeStage.fromWireValue(reader.optionalString('ageStage')),
    sex: PetSex.fromOptionalWireValue(reader.optionalString('sex')),
    // 体重是 optional double：未填写时服务端省略该键（nil），不是 0。
    weightKg: reader.optionalDouble('weightKg'),
    sharedByDisplayName: reader.optionalString('sharedByDisplayName'),
    createdAt: reader.optionalUnixDateTime('createdAt'),
  );
}

HomeDeviceCapability _parseDeviceCapability(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return HomeDeviceCapability(
    deviceType: _deviceType(reader.requiredString('deviceType')),
    bindingStatus: _deviceBindingStatus(reader.requiredString('bindingStatus')),
    deviceId: reader.optionalString('deviceId'),
    deviceName: reader.optionalString('deviceName'),
    license: reader.optionalString('license'),
    capabilities: reader.stringList('capabilities'),
  );
}

HomeCareMetric _parseCareMetric(
  Map<String, Object?> json, {
  required bool water,
}) {
  final reader = _jsonReader(json);
  return HomeCareMetric(
    status: _careStatus(reader.requiredString('status')),
    amount: reader.optionalInt(water ? 'amountMl' : 'amountG'),
    count: reader.optionalInt('count'),
    lastOccurredAt: reader.optionalUnixDateTime('lastOccurredAt'),
    lastSyncedAt: reader.optionalUnixDateTime('lastSyncedAt'),
    deviceName: reader.optionalString('deviceName'),
    pendingValidationCount: reader.optionalInt('pendingValidationCount') ?? 0,
  );
}

HomeMovementSummary _parseMovementSummary(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  final coverage = _jsonReader(reader.requiredObject('coverage'));
  final status = _movementStatus(reader.requiredString('status'));
  final asOf = reader.optionalUnixDateTime('asOf');
  final validUntil = reader.optionalUnixDateTime('validUntil');
  final ruleVersion = reader.optionalString('ruleVersion');
  if (status != HomeMovementStatus.unknown &&
      (asOf == null || validUntil == null || ruleVersion == null)) {
    throw const FormatException(
      'Evaluated movement health requires asOf, validUntil, and ruleVersion.',
    );
  }
  return HomeMovementSummary(
    petId: reader.requiredString('petId'),
    status: status,
    summaryCode: reader.requiredString('summaryCode'),
    asOf: asOf,
    validUntil: validUntil,
    coverageScore: coverage.requiredDouble('score'),
    coverageAvailable: coverage.stringList('available'),
    coverageMissing: coverage.stringList('missing'),
    activity: _parseMovementActivity(reader.requiredObject('activity')),
    signals: reader.objectList('signals').map(_parseSignal).toList(),
    ruleVersion: ruleVersion,
  );
}

HomeMovementActivity _parseMovementActivity(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return HomeMovementActivity(
    durationMinutes: reader.optionalInt('durationMin'),
    intensity: _activityIntensity(reader.optionalString('intensity') ?? ''),
    restChange: reader.optionalDouble('restChange'),
    segmentCount: reader.optionalInt('segmentCount'),
    routeStatus: _routeStatus(reader.requiredString('routeStatus')),
    routeId: reader.optionalString('routeId'),
    distanceMeters: reader.optionalInt('distanceM'),
    startedAt: reader.optionalUnixDateTime('startedAt'),
    endedAt: reader.optionalUnixDateTime('endedAt'),
    lastSyncedAt: reader.optionalUnixDateTime('lastSyncedAt'),
    sourceDeviceIds: reader.stringList('sourceDeviceIds'),
  );
}

HomeMovementSignal _parseSignal(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return HomeMovementSignal(
    type: reader.requiredString('type'),
    level: reader.requiredString('level'),
    value: reader.requiredDouble('value'),
    unit: reader.requiredString('unit'),
    occurredAt: reader.optionalUnixDateTime('occurredAt'),
  );
}

HomeMetricTrendPoint _parseMetricTrend(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  final count = reader.requiredInt('count');
  final amount = reader.optionalInt('amount');
  if (amount == null && count != 0) {
    throw const FormatException(
      'amount is required when a metric trend point has events.',
    );
  }
  return HomeMetricTrendPoint(
    date: reader.requiredUnixDateTime('date'),
    amount: amount ?? 0,
    count: count,
  );
}

HomeMetricEvent _parseMetricEvent(
  Map<String, Object?> json, {
  required HomeMetricKind kind,
}) {
  final reader = _jsonReader(json);
  return HomeMetricEvent(
    eventId: reader.requiredString('eventId'),
    petId: reader.optionalString('petId'),
    deviceId: reader.optionalString('deviceId'),
    amount: reader.requiredInt(
      kind == HomeMetricKind.water ? 'amountMl' : 'amountG',
    ),
    occurredAt: reader.requiredUnixDateTime('occurredAt'),
    uploadedAt: reader.optionalUnixDateTime('uploadedAt'),
    source: _metricSource(reader.optionalString('source') ?? ''),
    validation: _metricValidation(
      reader.optionalString('validationStatus') ?? '',
    ),
  );
}

HomeMovementTrendPoint _parseMovementTrend(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return HomeMovementTrendPoint(
    date: reader.requiredUnixDateTime('date'),
    durationMinutes: reader.requiredInt('durationMin'),
    distanceMeters: reader.requiredInt('distanceM'),
  );
}

HomeMovementSegment _parseSegment(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return HomeMovementSegment(
    segmentId: reader.requiredString('segmentId'),
    routeId: reader.optionalString('routeId'),
    startedAt: reader.requiredUnixDateTime('startedAt'),
    endedAt: reader.requiredUnixDateTime('endedAt'),
    durationMinutes: reader.requiredInt('durationMin'),
    distanceMeters: reader.optionalInt('distanceM') ?? 0,
    intensity: _activityIntensity(reader.optionalString('intensity') ?? ''),
    sourceDeviceId: reader.optionalString('sourceDeviceId'),
  );
}

HomeGeoPoint _parseGeoPoint(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  final latitude = reader.requiredDouble('latitude');
  final longitude = reader.requiredDouble('longitude');
  if (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) {
    throw const FormatException('Route point coordinates are out of range.');
  }
  return HomeGeoPoint(
    sequence: reader.requiredInt('sequence'),
    latitude: latitude,
    longitude: longitude,
    occurredAt: reader.requiredUnixDateTime('occurredAt'),
  );
}

HomeMetricRange _metricRange(String value) => switch (value) {
  'today' => HomeMetricRange.today,
  'yesterday' => HomeMetricRange.yesterday,
  '7d' => HomeMetricRange.sevenDays,
  _ => throw FormatException('Unsupported metric range: $value.'),
};

HomePetSpecies _petSpecies(String value) => switch (value) {
  'PET_SPECIES_DOG' => HomePetSpecies.dog,
  'PET_SPECIES_CAT' => HomePetSpecies.cat,
  _ => HomePetSpecies.unknown,
};

HomePetRelationship _petRelationship(String value) => switch (value) {
  'PET_RELATIONSHIP_OWNER' => HomePetRelationship.owner,
  'PET_RELATIONSHIP_CAREGIVER' => HomePetRelationship.caregiver,
  _ => HomePetRelationship.unknown,
};

HomeCareStatus _careStatus(String value) => switch (value) {
  'CARE_STATUS_READY' => HomeCareStatus.ready,
  'CARE_STATUS_NO_EVENT' => HomeCareStatus.noEvent,
  'CARE_STATUS_UNCONNECTED' => HomeCareStatus.unconnected,
  'CARE_STATUS_WAITING_FIRST_EVENT' => HomeCareStatus.waitingFirstEvent,
  'CARE_STATUS_CACHED' => HomeCareStatus.cached,
  'CARE_STATUS_PENDING_VALIDATION' => HomeCareStatus.pendingValidation,
  'CARE_STATUS_ERROR' => HomeCareStatus.error,
  _ => HomeCareStatus.unknown,
};

HomeVoiceBubbleMode _voiceMode(String value) => switch (value) {
  'VOICE_BUBBLE_MODE_GUIDE' => HomeVoiceBubbleMode.guide,
  'VOICE_BUBBLE_MODE_WAITING' => HomeVoiceBubbleMode.waiting,
  'VOICE_BUBBLE_MODE_TRANSLATING' => HomeVoiceBubbleMode.translating,
  'VOICE_BUBBLE_MODE_TRANSLATED' => HomeVoiceBubbleMode.translated,
  'VOICE_BUBBLE_MODE_LOCKED' => HomeVoiceBubbleMode.locked,
  'VOICE_BUBBLE_MODE_UNCLEAR' => HomeVoiceBubbleMode.unclear,
  'VOICE_BUBBLE_MODE_ERROR' => HomeVoiceBubbleMode.error,
  _ => HomeVoiceBubbleMode.unknown,
};

HomeVoiceNextAction _voiceNextAction(String value) => switch (value) {
  'VOICE_NEXT_ACTION_PURCHASE' => HomeVoiceNextAction.purchase,
  'VOICE_NEXT_ACTION_ORDER_DETAIL' => HomeVoiceNextAction.orderDetail,
  'VOICE_NEXT_ACTION_BIND' => HomeVoiceNextAction.bind,
  'VOICE_NEXT_ACTION_WAIT_SYNC' => HomeVoiceNextAction.waitSync,
  'VOICE_NEXT_ACTION_TROUBLESHOOT' => HomeVoiceNextAction.troubleshoot,
  'VOICE_NEXT_ACTION_RETRY' => HomeVoiceNextAction.retry,
  _ => HomeVoiceNextAction.unknown,
};

HomeMovementStatus _movementStatus(String value) => switch (value) {
  'MOVEMENT_HEALTH_STATUS_STABLE' => HomeMovementStatus.stable,
  'MOVEMENT_HEALTH_STATUS_ATTENTION' => HomeMovementStatus.attention,
  'MOVEMENT_HEALTH_STATUS_ABNORMAL' => HomeMovementStatus.abnormal,
  _ => HomeMovementStatus.unknown,
};

HomeRouteStatus _routeStatus(String value) => switch (value) {
  'ROUTE_STATUS_AVAILABLE' => HomeRouteStatus.available,
  'ROUTE_STATUS_COLLECTING' => HomeRouteStatus.collecting,
  'ROUTE_STATUS_EMPTY' => HomeRouteStatus.empty,
  'ROUTE_STATUS_PERMISSION_DENIED' => HomeRouteStatus.permissionDenied,
  'ROUTE_STATUS_OFFLINE' => HomeRouteStatus.offline,
  'ROUTE_STATUS_INSUFFICIENT' => HomeRouteStatus.insufficient,
  'ROUTE_STATUS_ERROR' => HomeRouteStatus.error,
  _ => HomeRouteStatus.unknown,
};

HomeActivityIntensity _activityIntensity(String value) => switch (value) {
  'ACTIVITY_INTENSITY_LOW' => HomeActivityIntensity.low,
  'ACTIVITY_INTENSITY_MODERATE' => HomeActivityIntensity.moderate,
  'ACTIVITY_INTENSITY_HIGH' => HomeActivityIntensity.high,
  _ => HomeActivityIntensity.unknown,
};

HomeMetricSource _metricSource(String value) => switch (value) {
  'METRIC_SOURCE_DEVICE' => HomeMetricSource.device,
  'METRIC_SOURCE_MANUAL' => HomeMetricSource.manual,
  _ => HomeMetricSource.unknown,
};

HomeMetricValidation _metricValidation(String value) => switch (value) {
  'METRIC_VALIDATION_STATUS_VALID' => HomeMetricValidation.valid,
  'METRIC_VALIDATION_STATUS_PENDING' => HomeMetricValidation.pending,
  'METRIC_VALIDATION_STATUS_INVALID' => HomeMetricValidation.invalid,
  _ => HomeMetricValidation.unknown,
};

HomeDeviceType _deviceType(String value) => switch (value) {
  'DEVICE_TYPE_FEEDER' => HomeDeviceType.feeder,
  'DEVICE_TYPE_LITTER_BOX' => HomeDeviceType.litterBox,
  'DEVICE_TYPE_COLLAR' => HomeDeviceType.collar,
  'DEVICE_TYPE_WATER_FOUNTAIN' => HomeDeviceType.waterFountain,
  'DEVICE_TYPE_CAMERA' => HomeDeviceType.camera,
  _ => HomeDeviceType.unknown,
};

HomeDeviceBindingStatus _deviceBindingStatus(String value) => switch (value) {
  'DEVICE_BINDING_STATUS_BOUND' => HomeDeviceBindingStatus.bound,
  'DEVICE_BINDING_STATUS_UNBOUND' => HomeDeviceBindingStatus.unbound,
  _ => HomeDeviceBindingStatus.unknown,
};

/// 本 feature 的 JSON 解析器（默认语义）。
JsonReader _jsonReader(Map<String, Object?> source) => JsonReader(source);

/// 素材集 id：只接受 `<字母/数字/下划线>` 的短标识（清单里的 setId 形态）。
///
/// 服务端下发的是 `generic_dog` / `hashiqi` 这类 id，会被拼进缓存文件名；
/// 非法字符（路径分隔符、空白、控制字符）一律当作「没有 setId」丢弃，
/// 宁可回退包内素材，也不把来路不明的字符串拼进本地路径。
String? _optionalSetId(String? raw) {
  final value = raw?.trim();
  if (value == null || value.isEmpty || value.length > 32) return null;
  return RegExp(r'^[A-Za-z0-9_]+$').hasMatch(value) ? value : null;
}
