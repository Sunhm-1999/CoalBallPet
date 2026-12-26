/// 爱心点赞本地兜底数值（对齐签到 `CheckInEconomy` 的既有模式）。
///
/// 线上数值以服务端快照 `goal` 下发为准；此处仅保留预览/测试与服务端不可达
/// 时的本地兜底值。
abstract final class PetLikeEconomy {
  /// 每只宠物每日有效爱心上限；超出只播点赞动效、不计成长与兑换。
  static const dailyHeartCap = 20;

  /// 连赞每日爱心上限加成的起始天数（连赞满 7 天起加成）。
  ///
  /// 仅用于爱心档案「爱心权益」格子展示进度（`N / 7`）；真实加成数值仍以
  /// 服务端 `goal.streakCapBonusDays7` 为准。
  static const streakCapBonusMinDays = 7;

  /// 连赞里程碑与对应一次性毛球奖励（Phase 2 领取链路 / Phase 3 经济线接入
  /// 钱包后发放；按 1 元 = 100 毛球口径调低，控制免费产出上限）。
  static const streakRewardPoints = <int, int>{7: 5, 14: 10, 30: 20, 100: 50};

  /// 累计爱心成就里程碑与对应一次性毛球奖励（同上，Phase 1 仅展示）。
  /// 「初体验」10 爱心为新用户首个低门槛成就。
  static const heartsRewardPoints = <int, int>{
    10: 5,
    100: 10,
    500: 20,
    1000: 50,
    5000: 100,
    10000: 200,
  };

  /// 设备奖励任务数值（本地 MVP 待确认稿，服务端 `goal` 下发为准）。
  ///
  /// 爱心值口径与成长爱心一致（计入爱心等级/累计成就，不可兑换）；
  /// 毛球奖励仍按到账口径展示（接入待兑换后统一进待兑换台账）。
  /// - [deviceTypeAddXp]/[deviceTypeAddPoints]：每类设备「首次添加」的
  ///   一次性奖励（新增任意新类型设备同样发放本档）。
  static const deviceTypeAddXp = 10;
  static const deviceTypeAddPoints = 20;

  /// 会员每日可领取的成长经验（爱心等级口径，不可兑换；每日 1 次）。
  static const memberDailyClaimXp = 5;

  /// 每升 1 级的基础毛球奖励（服务端自动发放后落钱包）。
  static const levelUpBaseReward = 5;

  /// 里程碑档位间隔：每升 [levelMilestoneEvery] 级额外发放里程碑礼包。
  static const levelMilestoneEvery = 10;
}

/// 每日任务 code（契约层，服务端按当日行为记录校验；顺序即任务区展示顺序）。
const List<String> petLikeTaskBonusTaskCodes = <String>[
  'daily_login',
  'daily_feed',
  'daily_water',
  'daily_like_full',
  'daily_activity',
];

/// 设备类型 code（对齐首页宠物卡设备条与设备清单的 `homeDeviceId`）。
const List<String> petLikeDeviceTypeCodes = <String>[
  'feeder',
  'litter',
  'collar',
  'water',
  'camera',
];

/// 每类设备「首次添加」任务的 code（`device_<typeCode>`）。
final List<String> petLikeDeviceTypeTaskCodes = <String>[
  for (final type in petLikeDeviceTypeCodes) 'device_$type',
];

/// 全部设备奖励任务 code：每类设备首次添加（不再单设「添加第一台设备」）。
final List<String> petLikeDeviceTaskCodes = petLikeDeviceTypeTaskCodes;

/// 由任务 code 取设备类型 code；未知 code 返回 null。
String? petLikeDeviceTaskTypeOf(String taskCode) {
  const prefix = 'device_';
  if (!taskCode.startsWith(prefix)) return null;
  final type = taskCode.substring(prefix.length);
  return petLikeDeviceTypeCodes.contains(type) ? type : null;
}

/// 单只宠物爱心等级定义：累计有效爱心达到 [threshold] 时升到本级。
///
/// 等级名称属于用户可见文案，放在 `PetLikeMessageCatalog.levelTitle`，
/// 本处只保存数值与升级一次性毛球奖励（对齐签到里程碑「数值服务端下发、
/// 文案客户端本地化」的分工）。
final class PetLikeLevelConfig {
  const PetLikeLevelConfig({
    required this.level,
    required this.threshold,
    required this.rewardPoints,
  });

  final int level;

  /// 达到该等级所需累计有效爱心（含本级门槛值）。
  final int threshold;

  /// 升到本级的一次性毛球奖励；Phase 3 经济线接入钱包后发放。
  final int rewardPoints;
}

/// 本地兜底等级表的覆盖上限（仅决定离线/测试时的最高可展示等级；
/// 服务端 `goal.levels[]` 下发更长时以服务端为准）。
const int petLikeFallbackMaxLevel = 500;

/// 升到 [level] 的累计经验门槛 = (level - 1) × (level + 10) / 2。
///
/// 从 LvN 升到 LvN+1 约需 N + 5 经验，越到后期每级越慢但不封顶；
/// 按每天 25 经验（20 爱心 + 5 任务成长）约 3 个月到 Lv62、之后继续向
/// Lv99+ 延伸。
int petLikeLevelThreshold(int level) {
  if (level <= 1) return 0;
  return ((level - 1) * (level + 10)) ~/ 2;
}

/// 升到 [level] 的毛球奖励：每级基础 [PetLikeEconomy.levelUpBaseReward]，
/// 逢 10 级额外里程碑礼包（Lv10 20、Lv20 30……Lv90 100、Lv100 120，
/// 100 级后按每 10 级继续递增）。
int petLikeLevelReward(int level) {
  if (level < 2) return 0;
  var points = PetLikeEconomy.levelUpBaseReward;
  if (level % PetLikeEconomy.levelMilestoneEvery == 0) {
    final decade = level ~/ PetLikeEconomy.levelMilestoneEvery;
    points += 10 * (decade + 1) + (level >= 100 ? 10 : 0);
  }
  return points;
}

/// 爱心等级表（升序）：本地离线/测试兜底，按公式生成到
/// [petLikeFallbackMaxLevel]；服务端快照 `goal.levels[]` 下发为准。
final List<PetLikeLevelConfig> petLikeLevels =
    List<PetLikeLevelConfig>.unmodifiable(<PetLikeLevelConfig>[
      for (var level = 1; level <= petLikeFallbackMaxLevel; level++)
        PetLikeLevelConfig(
          level: level,
          threshold: petLikeLevelThreshold(level),
          rewardPoints: petLikeLevelReward(level),
        ),
    ]);

/// 根据累计有效爱心返回当前等级配置；阈值取「最后一个门槛 ≤ 爱心数」的等级。
PetLikeLevelConfig petLikeLevelFor(int totalHearts) {
  var current = petLikeLevels.first;
  for (final level in petLikeLevels) {
    if (totalHearts >= level.threshold) {
      current = level;
    } else {
      break;
    }
  }
  return current;
}

/// 下一等级配置；已是最高等级时返回 null。
PetLikeLevelConfig? petLikeNextLevel(int totalHearts) {
  final current = petLikeLevelFor(totalHearts);
  for (final level in petLikeLevels) {
    if (level.level == current.level + 1) return level;
  }
  return null;
}
