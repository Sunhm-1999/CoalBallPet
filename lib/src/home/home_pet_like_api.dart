import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';

/// 服务端爱心等级配置（`goal.levels[]`，int32 `level` + int64 字符串门槛）。
final class PetLikeGoalLevel {
  const PetLikeGoalLevel({
    required this.level,
    required this.threshold,
    required this.rewardPoints,
  });

  final int level;
  final int threshold;
  final int rewardPoints;
}

/// 补赞响应快照里仍会使用的数值配置。
final class PetLikeGoal {
  PetLikeGoal({
    required this.dailyHeartCap,
    required this.makeUpCost,
    required this.makeUpWindowDays,
    required List<PetLikeGoalLevel> levels,
  }) : levels = List<PetLikeGoalLevel>.unmodifiable(levels);

  final int dailyHeartCap;
  final int makeUpCost;
  final int makeUpWindowDays;
  final List<PetLikeGoalLevel> levels;
}

/// `POST make_up` 响应中的爱心快照。
///
/// 数值字段为 protobuf int64 的十进制字符串，int32 字段为 JSON 数字；缺失时间
/// 字段为 `"0"`。其余已下线玩法的响应字段由服务端保留在载荷中，客户端不再解析。
final class PetLikeServerSnapshot {
  PetLikeServerSnapshot({
    required this.petId,
    required this.serverTimeUtc,
    required this.todayUtc,
    required this.totalHearts,
    required this.todayHearts,
    required this.dailyHeartCap,
    required this.streakDays,
    required this.streakFrozen,
    required this.level,
    required this.currentLevelThreshold,
    required this.nextLevelThreshold,
    required this.balance,
    required this.goal,
    this.lastLikeDateUtc,
  });

  final String petId;

  /// 服务端当前时刻（对时用）。
  final DateTime serverTimeUtc;

  /// 当前 UTC 自然日零点。
  final DateTime todayUtc;
  final int totalHearts;
  final int todayHearts;
  final int dailyHeartCap;
  final int streakDays;
  final bool streakFrozen;

  /// 最近一次有效爱心（含补赞）的 UTC 自然日零点；从未有爱心为 null。
  final DateTime? lastLikeDateUtc;
  final int level;
  final int currentLevelThreshold;

  /// 下一级门槛；最高级时为 0。
  final int nextLevelThreshold;
  final int balance;
  final PetLikeGoal goal;

  bool get isMaxLevel => nextLevelThreshold <= 0;

  /// 今日剩余可送出的爱心；达到上限为 0。
  int get remainingToday =>
      (dailyHeartCap - todayHearts).clamp(0, dailyHeartCap);
}

/// `POST make_up` 响应。
final class PetLikeMakeUpResult {
  const PetLikeMakeUpResult({
    required this.deductedPoints,
    required this.balance,
    required this.alreadyMadeUp,
    required this.snapshot,
  });

  final int deductedPoints;
  final int balance;
  final bool alreadyMadeUp;
  final PetLikeServerSnapshot snapshot;
}

/// 爱心补赞网关契约（见 `codex/api/service_gateway_api.md` 第 8.20 节）。
///
/// 其它 `pet_like` 路由及其模型已删除；此处只保留 `POST make_up`。
final class PetLikeApi {
  const PetLikeApi(this._client);

  /// `POST /coalballpet/orders/pet_like/make_up`
  static const makeUpPath = '/coalballpet/orders/pet_like/make_up';

  final AuthenticatedApiClient _client;

  /// 补赞一个漏签的 UTC 自然日；`dateUtc` 为该日零点。
  Future<PetLikeMakeUpResult> makeUp({
    required String petId,
    required DateTime dateUtc,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(makeUpPath, <String, Object?>{
      'petId': petId,
      'dateUtcMs': '${dateUtc.millisecondsSinceEpoch}',
      'idempotencyKey': idempotencyKey,
    }, cancellation: cancellation);
    return parsePetLikeMakeUpResult(response);
  }
}

/// 解析 `make_up` 响应中的 `snapshot` 对象（契约见 8.20）。
PetLikeServerSnapshot parsePetLikeServerSnapshot(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return PetLikeServerSnapshot(
    petId: reader.requiredString('petId'),
    serverTimeUtc: _utcFromMs(reader.requiredInt64('serverTimeUtcMs')),
    todayUtc: _utcFromMs(reader.requiredInt64('todayUtcMs')),
    totalHearts: reader.requiredInt64('totalHearts'),
    todayHearts: reader.requiredInt64('todayHearts'),
    dailyHeartCap: reader.requiredInt64('dailyHeartCap'),
    streakDays: reader.requiredInt64('streakDays'),
    streakFrozen: reader.requiredBool('streakFrozen'),
    lastLikeDateUtc: _optionalUtcDate(reader, 'lastLikeDateUtcMs'),
    level: reader.requiredInt('level'),
    currentLevelThreshold: reader.requiredInt64('currentLevelThreshold'),
    nextLevelThreshold: reader.requiredInt64('nextLevelThreshold'),
    balance: reader.requiredInt64('balance'),
    goal: parsePetLikeGoal(reader.requiredObject('goal')),
  );
}

/// 解析快照中的 `goal` 对象：数值由服务端配置下发。
PetLikeGoal parsePetLikeGoal(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return PetLikeGoal(
    dailyHeartCap: reader.requiredInt64('dailyHeartCap'),
    makeUpCost: reader.requiredInt64('makeUpCost'),
    makeUpWindowDays: reader.requiredInt('makeUpWindowDays'),
    levels: reader
        .objectList('levels')
        .map(_parsePetLikeGoalLevel)
        .toList(growable: false),
  );
}

PetLikeGoalLevel _parsePetLikeGoalLevel(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return PetLikeGoalLevel(
    level: reader.requiredInt('level'),
    threshold: reader.requiredInt64('threshold'),
    rewardPoints: reader.requiredInt64('rewardPoints'),
  );
}

/// 解析 `make_up` 响应。
PetLikeMakeUpResult parsePetLikeMakeUpResult(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return PetLikeMakeUpResult(
    deductedPoints: reader.requiredInt64('deductedPoints'),
    balance: reader.requiredInt64('balance'),
    alreadyMadeUp: reader.requiredBool('alreadyMadeUp'),
    snapshot: parsePetLikeServerSnapshot(reader.requiredObject('snapshot')),
  );
}

/// 本 feature 的 JSON 解析配置：`"0"` 时间戳视为缺失而非 1970-01-01，
/// 空串保持原样由调用方决定语义。
JsonReader _jsonReader(Map<String, Object?> source) =>
    JsonReader(source, optionalStringEmptyToNull: false);

DateTime _utcFromMs(int ms) =>
    DateTime.utc(1970).add(Duration(milliseconds: ms));

DateTime? _optionalUtcDate(JsonReader reader, String key) {
  if (reader.source[key] == null) return null;
  final ms = reader.requiredInt64(key);
  return ms == 0 ? null : _utcFromMs(ms);
}
