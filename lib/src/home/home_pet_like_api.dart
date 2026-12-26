import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';

/// 爱心成就类别（`achievements[].kind` / `newAchievements[].kind`）。
enum PetLikeAchievementKind { hearts, streak }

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

/// 累计爱心成就里程碑（`goal.heartMilestones[]`）。
final class PetLikeHeartMilestone {
  const PetLikeHeartMilestone({
    required this.code,
    required this.hearts,
    required this.rewardPoints,
  });

  final String code;
  final int hearts;
  final int rewardPoints;
}

/// 连赞成就里程碑（`goal.streakMilestones[]`，`days` 为 int32）。
final class PetLikeStreakMilestone {
  const PetLikeStreakMilestone({
    required this.code,
    required this.days,
    required this.rewardPoints,
  });

  final String code;
  final int days;
  final int rewardPoints;
}

/// 爱心点赞数值配置（快照 `goal` 块）。服务端下发为准，客户端不硬编码；
/// 本地 `PetLikeEconomy` 只作为服务端不可达时的离线兜底。
final class PetLikeGoal {
  PetLikeGoal({
    required this.dailyHeartCap,
    required this.redeemRatioHearts,
    required this.redeemPointsPerUnit,
    required this.monthlyRedeemHeartLimit,
    required this.makeUpCost,
    required this.makeUpWindowDays,
    required this.freezeCost,
    required this.freezeValidityDays,
    required List<PetLikeGoalLevel> levels,
    required List<PetLikeHeartMilestone> heartMilestones,
    required List<PetLikeStreakMilestone> streakMilestones,
    this.taskBonusDailyCap = 0,
    this.supplementHeartCount = 0,
    this.supplementHeartCost = 0,
    this.supplementDailyLimit = 0,
    this.supplementMonthlyLimit = 0,
    this.streakCapBonusDays7 = 0,
    this.streakCapBonusDays30 = 0,
    this.memberDailyCapBonus = 0,
    this.deviceFirstXp = 0,
    this.deviceFirstPoints = 0,
    this.deviceTypeAddXp = 0,
    this.deviceTypeAddPoints = 0,
    this.memberDailyClaimXp = 0,
  }) : levels = List<PetLikeGoalLevel>.unmodifiable(levels),
       heartMilestones = List<PetLikeHeartMilestone>.unmodifiable(
         heartMilestones,
       ),
       streakMilestones = List<PetLikeStreakMilestone>.unmodifiable(
         streakMilestones,
       );

  final int dailyHeartCap;
  final int redeemRatioHearts;
  final int redeemPointsPerUnit;
  final int monthlyRedeemHeartLimit;
  final int makeUpCost;
  final int makeUpWindowDays;
  final int freezeCost;
  final int freezeValidityDays;
  final List<PetLikeGoalLevel> levels;
  final List<PetLikeHeartMilestone> heartMilestones;
  final List<PetLikeStreakMilestone> streakMilestones;

  /// 每日任务补给可领取的成长爱心上限（Step 1，服务端 `goal` 下发）。
  final int taskBonusDailyCap;

  /// 成长爱心补给包每份爱心数（Step 2，服务端 `goal` 下发）。
  final int supplementHeartCount;

  /// 成长爱心补给包价格（毛球，Step 2）。
  final int supplementHeartCost;

  /// 成长爱心补给包每日限购份数（Step 2）。
  final int supplementDailyLimit;

  /// 成长爱心补给包每月限购份数（Step 2）。
  final int supplementMonthlyLimit;

  /// 连赞 ≥7 天时每日爱心上限加成（Step 1）。
  final int streakCapBonusDays7;

  /// 连赞 ≥30 天时每日爱心上限加成（Step 1）。
  final int streakCapBonusDays30;

  /// 会员每日爱心上限加成（Step 3）。
  final int memberDailyCapBonus;

  /// 已下线「添加第一台设备」任务；保留解析兼容旧后端下发。
  final int deviceFirstXp;

  /// 已下线「添加第一台设备」任务；保留解析兼容旧后端下发。
  final int deviceFirstPoints;

  /// 每类设备「首次添加」一次性任务奖励（成长经验）。
  final int deviceTypeAddXp;

  /// 每类设备「首次添加」一次性任务奖励（毛球积分）。
  final int deviceTypeAddPoints;

  /// 会员每日可领取的成长经验（爱心等级口径，每日 1 次）。
  final int memberDailyClaimXp;
}

/// 单个成就当前状态（`snapshot.achievements[]`）。
final class PetLikeServerAchievement {
  const PetLikeServerAchievement({
    required this.code,
    required this.kind,
    required this.threshold,
    required this.progress,
    required this.unlocked,
    required this.rewardGranted,
    this.grantedAtUtc,
  });

  final String code;
  final PetLikeAchievementKind kind;

  /// 门槛：hearts 成就为累计爱心数，streak 成就为连赞天数。
  /// 服务端所有成就门槛均为 int64 十进制字符串（与 `streakMilestones[].days`
  /// 的 int32 配置不同）。
  final int threshold;

  /// 当前进度：hearts 成就为累计爱心数，streak 成就为连赞天数。
  final int progress;
  final bool unlocked;
  final bool rewardGranted;

  /// 解锁时间；`"0"`（未解锁）时为 null。
  final DateTime? grantedAtUtc;
}

/// 本次提交新解锁的成就（submit 响应 `newAchievements[]`）。
final class PetLikeNewAchievement {
  const PetLikeNewAchievement({
    required this.code,
    required this.kind,
    required this.rewardPoints,
  });

  final String code;
  final PetLikeAchievementKind kind;
  final int rewardPoints;
}

/// 爱心点赞服务端快照（`snapshot`，所有接口均携带）。
///
/// 数值字段为 protobuf int64 的十进制字符串（`streakDays` 同样如此，前端
/// 按字符串解析后转 int），int32 字段为 JSON 数字；缺失时间字段为 `"0"`。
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
    required this.redeemableHearts,
    required this.redeemedHearts,
    required this.monthlyRedeemableHeartsRemaining,
    required this.activeFreezes,
    required this.balance,
    required this.goal,
    required List<PetLikeServerAchievement> achievements,
    this.lastLikeDateUtc,
    this.freezeExpiresAtUtc,
    this.todayBonusHearts = 0,
    this.growthOnlyHearts = 0,
    this.supplementPurchasedToday = 0,
    this.supplementPurchasedMonth = 0,
    this.capBonusFromStreak = 0,
    this.capBonusFromMember = 0,
    this.supplementEffectiveCost,
    this.memberDailyClaimedToday = false,
    List<String>? taskClaimsToday,
    List<String>? boundDeviceTypeCodes,
    List<String>? claimedDeviceTasks,
  }) : achievements = List<PetLikeServerAchievement>.unmodifiable(achievements),
       taskClaimsToday = List<String>.unmodifiable(
         taskClaimsToday ?? const <String>[],
       ),
       boundDeviceTypeCodes = List<String>.unmodifiable(
         boundDeviceTypeCodes ?? const <String>[],
       ),
       claimedDeviceTasks = List<String>.unmodifiable(
         claimedDeviceTasks ?? const <String>[],
       );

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
  final int redeemableHearts;
  final int redeemedHearts;
  final int monthlyRedeemableHeartsRemaining;
  final int activeFreezes;

  /// 最近一张未过期冻结卡的过期时刻；无冻结卡为 null。
  final DateTime? freezeExpiresAtUtc;
  final int balance;
  final PetLikeGoal goal;
  final List<PetLikeServerAchievement> achievements;

  /// 今日成长爱心数（任务补给 + 补给包；不可兑换口径）。
  final int todayBonusHearts;

  /// 累计成长爱心（不可兑换；`redeemableHearts` 已排除该池）。
  final int growthOnlyHearts;

  /// 今日已购买补给包份数（Step 2）。
  final int supplementPurchasedToday;

  /// 本月已购买补给包份数（Step 2）。
  final int supplementPurchasedMonth;

  /// 连赞带来的当日爱心上限加成（Step 1）。
  final int capBonusFromStreak;

  /// 会员带来的当日爱心上限加成（Step 3）。
  final int capBonusFromMember;

  /// 补给包实际售价（毛球）：会员折扣后价格；未下发时用 goal 原价。
  final int? supplementEffectiveCost;

  /// 今日是否已领取会员每日成长经验（会员每日 1 次）。
  final bool memberDailyClaimedToday;

  /// 今日已完成并领取的任务补给 code（Step 1，服务端记账）。
  final List<String> taskClaimsToday;

  /// 当前宠物已绑定/已添加的设备类型 code（`feeder/litter/collar/water/camera`，
  /// 由真实设备清单同步；客户端展示任务完成条件用）。
  final List<String> boundDeviceTypeCodes;

  /// 已领取过的一次性设备奖励任务 code（每类设备首次添加，永久记账）。
  final List<String> claimedDeviceTasks;

  bool get isMaxLevel => nextLevelThreshold <= 0;

  /// 今日剩余可送出的爱心；达到上限为 0。
  int get remainingToday =>
      (dailyHeartCap - todayHearts).clamp(0, dailyHeartCap);
}

/// `POST submit` 响应。
final class PetLikeSubmitResult {
  PetLikeSubmitResult({
    required this.accepted,
    required this.capReached,
    required this.todayHearts,
    required this.totalHearts,
    required this.creditedPoints,
    required this.balance,
    required this.snapshot,
    required List<PetLikeNewAchievement> newAchievements,
  }) : newAchievements = List<PetLikeNewAchievement>.unmodifiable(
         newAchievements,
       );

  final bool accepted;
  final bool capReached;
  final int todayHearts;
  final int totalHearts;
  final int creditedPoints;
  final int balance;
  final List<PetLikeNewAchievement> newAchievements;
  final PetLikeServerSnapshot snapshot;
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

/// `POST freeze` 响应。
final class PetLikeFreezeResult {
  const PetLikeFreezeResult({
    required this.deductedPoints,
    required this.balance,
    required this.activeFreezes,
    required this.snapshot,
    this.expiresAtUtc,
  });

  final int deductedPoints;
  final int balance;
  final int activeFreezes;
  final DateTime? expiresAtUtc;
  final PetLikeServerSnapshot snapshot;
}

/// `POST redeem` 响应。
final class PetLikeRedeemResult {
  const PetLikeRedeemResult({
    required this.redeemedHearts,
    required this.creditedPoints,
    required this.redeemableHearts,
    required this.monthlyRedeemableHeartsRemaining,
    required this.balance,
    required this.snapshot,
    this.redeemedAtUtc,
  });

  final int redeemedHearts;
  final int creditedPoints;
  final int redeemableHearts;
  final int monthlyRedeemableHeartsRemaining;
  final int balance;
  final DateTime? redeemedAtUtc;
  final PetLikeServerSnapshot snapshot;
}

/// `POST task_bonus` 领取任务补给响应（Step 1，契约草案，后端未实现）。
final class PetLikeTaskBonusResult {
  const PetLikeTaskBonusResult({
    required this.claimed,
    required this.reason,
    this.snapshot,
  });

  /// 是否成功领取（+1 成长爱心）。
  final bool claimed;

  /// 未领取时的原因；成功时为 [PetLikeBonusRejectReason.none]。
  final PetLikeBonusRejectReason reason;
  final PetLikeServerSnapshot? snapshot;
}

/// `POST member_daily` 领取会员每日成长经验响应（契约草案，后端未实现）。
///
/// 仅会员生效时可领取，每日每宠物 1 次；发放成长经验（爱心等级口径，
/// 不可兑换）。
final class PetLikeMemberDailyResult {
  const PetLikeMemberDailyResult({
    required this.claimed,
    required this.reason,
    this.xpAdded = 0,
    this.snapshot,
  });

  final bool claimed;

  /// 未领取时的原因；成功时为 [PetLikeBonusRejectReason.none]。
  final PetLikeBonusRejectReason reason;
  final int xpAdded;
  final PetLikeServerSnapshot? snapshot;
}

/// `POST device_task` 领取一次性设备奖励任务响应（契约草案，后端未实现）。
///
/// 任务：每类设备首次添加（`device_first` 已下线，保留解析兼容）；每个任务一次性、
/// 永久记账。成功发放 `xpAdded` 成长经验（计入爱心等级口径，不可兑换）与
/// `pointsAdded` 毛球积分（直接入钱包）。
final class PetLikeDeviceTaskResult {
  const PetLikeDeviceTaskResult({
    required this.claimed,
    required this.reason,
    this.xpAdded = 0,
    this.pointsAdded = 0,
    this.balance = 0,
    this.snapshot,
  });

  final bool claimed;

  /// 未领取时的原因；成功时为 [PetLikeBonusRejectReason.none]。
  final PetLikeBonusRejectReason reason;
  final int xpAdded;
  final int pointsAdded;
  final int balance;
  final PetLikeServerSnapshot? snapshot;
}

/// `POST supplement` 购买成长爱心补给包响应（Step 2，契约草案，后端未实现）。
final class PetLikeSupplementResult {
  const PetLikeSupplementResult({
    required this.accepted,
    required this.reason,
    required this.heartsAdded,
    required this.cost,
    required this.balance,
    this.snapshot,
  });

  final bool accepted;
  final PetLikeBonusRejectReason reason;
  final int heartsAdded;
  final int cost;
  final int balance;
  final PetLikeServerSnapshot? snapshot;
}

/// 任务补给 / 补给包被拒原因（客户端据此展示文案，失败不抛异常）。
enum PetLikeBonusRejectReason {
  none,
  alreadyClaimed,
  taskDailyLimit,
  notCompleted,
  insufficientBalance,
  supplementDailyLimit,
  supplementMonthlyLimit,
  other,
}

/// 爱心点赞网关契约（见 `codex/api/service_gateway_api.md` 第 8.20 节）。
///
/// 快照查询 + 提交点赞已接入首页宠物卡；补赞/冻结卡/爱心兑换的仓储与解析
/// 本期全部就绪，UI 入口由后续迭代接入。
final class PetLikeApi {
  const PetLikeApi(this._client);

  /// `GET /furball_home/orders/pet_like/snapshot`
  static const snapshotPath = '/furball_home/orders/pet_like/snapshot';

  /// `POST /furball_home/orders/pet_like/submit`
  static const submitPath = '/furball_home/orders/pet_like/submit';

  /// `POST /furball_home/orders/pet_like/make_up`
  static const makeUpPath = '/furball_home/orders/pet_like/make_up';

  /// `POST /furball_home/orders/pet_like/freeze`
  static const freezePath = '/furball_home/orders/pet_like/freeze';

  /// `POST /furball_home/orders/pet_like/redeem`
  static const redeemPath = '/furball_home/orders/pet_like/redeem';

  /// `POST /furball_home/orders/pet_like/task_bonus`（契约草案，后端未实现）。
  static const taskBonusPath = '/furball_home/orders/pet_like/task_bonus';

  /// `POST /furball_home/orders/pet_like/device_task`（契约草案，后端未实现）。
  static const deviceTaskPath = '/furball_home/orders/pet_like/device_task';

  /// `POST /furball_home/orders/pet_like/member_daily`（契约草案，后端未实现）。
  static const memberDailyPath = '/furball_home/orders/pet_like/member_daily';

  /// `POST /furball_home/orders/pet_like/supplement`（契约草案，后端未实现）。
  static const supplementPath = '/furball_home/orders/pet_like/supplement';

  final AuthenticatedApiClient _client;

  /// 拉取单只宠物的爱心快照。
  Future<PetLikeServerSnapshot> fetchSnapshot({
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      snapshotPath,
      query: <String, String>{'petId': petId},
      cancellation: cancellation,
    );
    return parsePetLikeServerSnapshot(
      _jsonReader(response).requiredObject('snapshot'),
    );
  }

  /// 提交一次点赞；`idempotencyKey` 每次双击一个 UUID v7，
  /// 网络重试与离线补发必须复用首次的键。
  Future<PetLikeSubmitResult> submitLike({
    required String petId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(submitPath, <String, Object?>{
      'petId': petId,
      'idempotencyKey': idempotencyKey,
    }, cancellation: cancellation);
    return parsePetLikeSubmitResult(response);
  }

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

  /// 购买一张冻结卡。
  Future<PetLikeFreezeResult> freeze({
    required String petId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(freezePath, <String, Object?>{
      'petId': petId,
      'idempotencyKey': idempotencyKey,
    }, cancellation: cancellation);
    return parsePetLikeFreezeResult(response);
  }

  /// 把爱心兑换为毛球；`heartsToRedeem` 必须为
  /// `goal.redeemRatioHearts` 的正整数倍。
  Future<PetLikeRedeemResult> redeem({
    required String petId,
    required int heartsToRedeem,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(redeemPath, <String, Object?>{
      'petId': petId,
      // int64 按本仓库既有 Gateway 约定以十进制字符串提交
      // （对齐签到补签 `dateUtcMs` 的写法）。
      'heartsToRedeem': '$heartsToRedeem',
      'idempotencyKey': idempotencyKey,
    }, cancellation: cancellation);
    return parsePetLikeRedeemResult(response);
  }

  /// 领取一条任务补给（Step 1；真实后端落地后启用）。
  Future<PetLikeTaskBonusResult> claimTaskBonus({
    required String petId,
    required String taskCode,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(taskBonusPath, <String, Object?>{
      'petId': petId,
      'taskCode': taskCode,
      'idempotencyKey': idempotencyKey,
    }, cancellation: cancellation);
    return parsePetLikeTaskBonusResult(response);
  }

  /// 领取一条一次性设备奖励任务（每类设备首次添加；真实后端落地后启用）。
  Future<PetLikeDeviceTaskResult> claimDeviceTask({
    required String petId,
    required String taskCode,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(deviceTaskPath, <String, Object?>{
      'petId': petId,
      'taskCode': taskCode,
      'idempotencyKey': idempotencyKey,
    }, cancellation: cancellation);
    return parsePetLikeDeviceTaskResult(response);
  }

  /// 领取会员每日成长经验（真实后端落地后启用）。
  Future<PetLikeMemberDailyResult> claimMemberDaily({
    required String petId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(memberDailyPath, <String, Object?>{
      'petId': petId,
      'idempotencyKey': idempotencyKey,
    }, cancellation: cancellation);
    return parsePetLikeMemberDailyResult(response);
  }

  /// 购买成长爱心补给包（Step 2；真实后端落地后启用）。
  Future<PetLikeSupplementResult> purchaseSupplement({
    required String petId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(supplementPath, <String, Object?>{
      'petId': petId,
      'idempotencyKey': idempotencyKey,
    }, cancellation: cancellation);
    return parsePetLikeSupplementResult(response);
  }
}

/// 解析 GET 响应中的 `snapshot` 对象（契约见 8.20）。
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
    redeemableHearts: reader.requiredInt64('redeemableHearts'),
    redeemedHearts: reader.requiredInt64('redeemedHearts'),
    monthlyRedeemableHeartsRemaining: reader.requiredInt64(
      'monthlyRedeemableHeartsRemaining',
    ),
    activeFreezes: reader.requiredInt('activeFreezes'),
    freezeExpiresAtUtc: _optionalUtcDate(reader, 'freezeExpiresAtUtcMs'),
    balance: reader.requiredInt64('balance'),
    goal: parsePetLikeGoal(reader.requiredObject('goal')),
    todayBonusHearts: reader.optionalInt('todayBonusHearts') ?? 0,
    growthOnlyHearts: reader.optionalInt64('growthOnlyHearts') ?? 0,
    supplementPurchasedToday:
        reader.optionalInt('supplementPurchasedToday') ?? 0,
    supplementPurchasedMonth:
        reader.optionalInt('supplementPurchasedMonth') ?? 0,
    capBonusFromStreak: reader.optionalInt('capBonusFromStreak') ?? 0,
    capBonusFromMember: reader.optionalInt('capBonusFromMember') ?? 0,
    supplementEffectiveCost: reader.optionalInt('supplementEffectiveCost'),
    memberDailyClaimedToday:
        reader.optionalBool('memberDailyClaimedToday') ?? false,
    taskClaimsToday: _optionalStringList(reader, 'taskClaimsToday'),
    boundDeviceTypeCodes: _optionalStringList(reader, 'boundDeviceTypeCodes'),
    claimedDeviceTasks: _optionalStringList(reader, 'claimedDeviceTasks'),
    achievements: reader
        .objectList('achievements')
        .map(_parsePetLikeServerAchievement)
        .toList(growable: false),
  );
}

/// 解析快照中的 `goal` 对象：数值全部由服务端配置下发。
PetLikeGoal parsePetLikeGoal(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return PetLikeGoal(
    dailyHeartCap: reader.requiredInt64('dailyHeartCap'),
    redeemRatioHearts: reader.requiredInt('redeemRatioHearts'),
    redeemPointsPerUnit: reader.requiredInt64('redeemPointsPerUnit'),
    monthlyRedeemHeartLimit: reader.requiredInt64('monthlyRedeemHeartLimit'),
    makeUpCost: reader.requiredInt64('makeUpCost'),
    makeUpWindowDays: reader.requiredInt('makeUpWindowDays'),
    freezeCost: reader.requiredInt64('freezeCost'),
    freezeValidityDays: reader.requiredInt('freezeValidityDays'),
    levels: reader
        .objectList('levels')
        .map(_parsePetLikeGoalLevel)
        .toList(growable: false),
    heartMilestones: reader
        .objectList('heartMilestones')
        .map(_parsePetLikeHeartMilestone)
        .toList(growable: false),
    streakMilestones: reader
        .objectList('streakMilestones')
        .map(_parsePetLikeStreakMilestone)
        .toList(growable: false),
    taskBonusDailyCap: reader.optionalInt('taskBonusDailyCap') ?? 0,
    supplementHeartCount: reader.optionalInt('supplementHeartCount') ?? 0,
    supplementHeartCost: reader.optionalInt64('supplementHeartCost') ?? 0,
    supplementDailyLimit: reader.optionalInt('supplementDailyLimit') ?? 0,
    supplementMonthlyLimit: reader.optionalInt('supplementMonthlyLimit') ?? 0,
    streakCapBonusDays7: reader.optionalInt('streakCapBonusDays7') ?? 0,
    streakCapBonusDays30: reader.optionalInt('streakCapBonusDays30') ?? 0,
    memberDailyCapBonus: reader.optionalInt('memberDailyCapBonus') ?? 0,
    deviceFirstXp: reader.optionalInt('deviceFirstXp') ?? 0,
    deviceFirstPoints: reader.optionalInt64('deviceFirstPoints') ?? 0,
    deviceTypeAddXp: reader.optionalInt('deviceTypeAddXp') ?? 0,
    deviceTypeAddPoints: reader.optionalInt64('deviceTypeAddPoints') ?? 0,
    memberDailyClaimXp: reader.optionalInt('memberDailyClaimXp') ?? 0,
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

PetLikeHeartMilestone _parsePetLikeHeartMilestone(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return PetLikeHeartMilestone(
    code: reader.requiredString('code'),
    hearts: reader.requiredInt64('hearts'),
    rewardPoints: reader.requiredInt64('rewardPoints'),
  );
}

PetLikeStreakMilestone _parsePetLikeStreakMilestone(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return PetLikeStreakMilestone(
    code: reader.requiredString('code'),
    days: reader.requiredInt('days'),
    rewardPoints: reader.requiredInt64('rewardPoints'),
  );
}

PetLikeServerAchievement _parsePetLikeServerAchievement(
  Map<String, Object?> json,
) {
  final reader = _jsonReader(json);
  final kind = _parseKind(reader.requiredString('kind'));
  return PetLikeServerAchievement(
    code: reader.requiredString('code'),
    kind: kind,
    // 实际服务端把 achievements[].threshold 一律输出为十进制字符串
    // （如 `"7"`），与 goal 里 `streakMilestones[].days` 的 int32 不同。
    threshold: reader.requiredInt64('threshold'),
    progress: reader.requiredInt64('progress'),
    unlocked: reader.requiredBool('unlocked'),
    rewardGranted: reader.requiredBool('rewardGranted'),
    grantedAtUtc: _optionalUtcDate(reader, 'grantedAtUtcMs'),
  );
}

/// 解析 submit 响应。
PetLikeSubmitResult parsePetLikeSubmitResult(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return PetLikeSubmitResult(
    accepted: reader.requiredBool('accepted'),
    capReached: reader.requiredBool('capReached'),
    todayHearts: reader.requiredInt64('todayHearts'),
    totalHearts: reader.requiredInt64('totalHearts'),
    creditedPoints: reader.requiredInt64('creditedPoints'),
    balance: reader.requiredInt64('balance'),
    newAchievements: reader
        .objectList('newAchievements')
        .map(_parsePetLikeNewAchievement)
        .toList(growable: false),
    snapshot: parsePetLikeServerSnapshot(reader.requiredObject('snapshot')),
  );
}

PetLikeNewAchievement _parsePetLikeNewAchievement(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return PetLikeNewAchievement(
    code: reader.requiredString('code'),
    kind: _parseKind(reader.requiredString('kind')),
    rewardPoints: reader.requiredInt64('rewardPoints'),
  );
}

/// 解析 make_up 响应。
PetLikeMakeUpResult parsePetLikeMakeUpResult(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return PetLikeMakeUpResult(
    deductedPoints: reader.requiredInt64('deductedPoints'),
    balance: reader.requiredInt64('balance'),
    alreadyMadeUp: reader.requiredBool('alreadyMadeUp'),
    snapshot: parsePetLikeServerSnapshot(reader.requiredObject('snapshot')),
  );
}

/// 解析 freeze 响应。
PetLikeFreezeResult parsePetLikeFreezeResult(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return PetLikeFreezeResult(
    deductedPoints: reader.requiredInt64('deductedPoints'),
    balance: reader.requiredInt64('balance'),
    activeFreezes: reader.requiredInt('activeFreezes'),
    expiresAtUtc: _optionalUtcDate(reader, 'expiresAtUtcMs'),
    snapshot: parsePetLikeServerSnapshot(reader.requiredObject('snapshot')),
  );
}

/// 解析 redeem 响应。
PetLikeRedeemResult parsePetLikeRedeemResult(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return PetLikeRedeemResult(
    redeemedHearts: reader.requiredInt64('redeemedHearts'),
    creditedPoints: reader.requiredInt64('creditedPoints'),
    redeemableHearts: reader.requiredInt64('redeemableHearts'),
    monthlyRedeemableHeartsRemaining: reader.requiredInt64(
      'monthlyRedeemableHeartsRemaining',
    ),
    balance: reader.requiredInt64('balance'),
    redeemedAtUtc: _optionalUtcDate(reader, 'redeemedAtUtcMs'),
    snapshot: parsePetLikeServerSnapshot(reader.requiredObject('snapshot')),
  );
}

/// 解析 task_bonus 领取响应（契约草案字段）。
PetLikeTaskBonusResult parsePetLikeTaskBonusResult(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  final rawReason = reader.optionalString('reason');
  return PetLikeTaskBonusResult(
    claimed: reader.requiredBool('claimed'),
    reason: rawReason == null || rawReason.isEmpty
        ? PetLikeBonusRejectReason.none
        : _parseBonusRejectReason(rawReason),
    snapshot: parsePetLikeServerSnapshot(reader.requiredObject('snapshot')),
  );
}

/// 解析 device_task 领取响应（契约草案字段）。
PetLikeDeviceTaskResult parsePetLikeDeviceTaskResult(
  Map<String, Object?> json,
) {
  final reader = _jsonReader(json);
  final rawReason = reader.optionalString('reason');
  return PetLikeDeviceTaskResult(
    claimed: reader.requiredBool('claimed'),
    reason: rawReason == null || rawReason.isEmpty
        ? PetLikeBonusRejectReason.none
        : _parseBonusRejectReason(rawReason),
    xpAdded: reader.optionalInt('xpAdded') ?? 0,
    pointsAdded: reader.optionalInt64('pointsAdded') ?? 0,
    balance: reader.optionalInt64('balance') ?? 0,
    snapshot: parsePetLikeServerSnapshot(reader.requiredObject('snapshot')),
  );
}

/// 解析 member_daily 领取响应（契约草案字段）。
PetLikeMemberDailyResult parsePetLikeMemberDailyResult(
  Map<String, Object?> json,
) {
  final reader = _jsonReader(json);
  final rawReason = reader.optionalString('reason');
  return PetLikeMemberDailyResult(
    claimed: reader.requiredBool('claimed'),
    reason: rawReason == null || rawReason.isEmpty
        ? PetLikeBonusRejectReason.none
        : _parseBonusRejectReason(rawReason),
    xpAdded: reader.optionalInt('xpAdded') ?? 0,
    snapshot: parsePetLikeServerSnapshot(reader.requiredObject('snapshot')),
  );
}

/// 解析 supplement 购买响应（契约草案字段）。
PetLikeSupplementResult parsePetLikeSupplementResult(
  Map<String, Object?> json,
) {
  final reader = _jsonReader(json);
  final rawReason = reader.optionalString('reason');
  return PetLikeSupplementResult(
    accepted: reader.requiredBool('accepted'),
    reason: rawReason == null || rawReason.isEmpty
        ? PetLikeBonusRejectReason.none
        : _parseBonusRejectReason(rawReason),
    heartsAdded: reader.optionalInt('heartsAdded') ?? 0,
    cost: reader.optionalInt64('cost') ?? 0,
    balance: reader.optionalInt64('balance') ?? 0,
    snapshot: parsePetLikeServerSnapshot(reader.requiredObject('snapshot')),
  );
}

PetLikeBonusRejectReason _parseBonusRejectReason(String value) =>
    switch (value) {
      'ALREADY_CLAIMED' => PetLikeBonusRejectReason.alreadyClaimed,
      'TASK_DAILY_LIMIT' => PetLikeBonusRejectReason.taskDailyLimit,
      'TASK_NOT_COMPLETED' => PetLikeBonusRejectReason.notCompleted,
      'INSUFFICIENT_BALANCE' => PetLikeBonusRejectReason.insufficientBalance,
      'SUPPLEMENT_DAILY_LIMIT' => PetLikeBonusRejectReason.supplementDailyLimit,
      'SUPPLEMENT_MONTHLY_LIMIT' =>
        PetLikeBonusRejectReason.supplementMonthlyLimit,
      _ => PetLikeBonusRejectReason.other,
    };

List<String>? _optionalStringList(JsonReader reader, String key) {
  final raw = reader.source[key];
  if (raw is! List) return null;
  final result = <String>[];
  for (final item in raw) {
    if (item is String) result.add(item);
  }
  return result;
}

PetLikeAchievementKind _parseKind(String value) => switch (value) {
  'hearts' => PetLikeAchievementKind.hearts,
  'streak' => PetLikeAchievementKind.streak,
  _ => throw FormatException('unknown achievement kind: $value'),
};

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
