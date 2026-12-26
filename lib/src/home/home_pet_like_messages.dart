import '../config/app_config.dart';
import 'home_pet_like_config.dart';

/// 爱心档案页与点赞玩法文案（中英双语）。
final class PetLikeMessageCatalog {
  const PetLikeMessageCatalog(this.language);

  const PetLikeMessageCatalog.chinese() : language = AppLanguage.chinese;

  const PetLikeMessageCatalog.english() : language = AppLanguage.english;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  String get pageTitle => _english ? 'Love Archive' : '爱心档案';

  /// 首页功能宫格与紧凑入口使用的短文案（卡片宽度足够放四字）。
  String get entryShortLabel => _english ? 'Love Archive' : '爱心档案';

  // ---- 首页入口卡（整宽指标卡）----

  // ---- 爱心档案页底部栏 ----
  String get archiveTabLabel => _english ? 'Profile' : '档案';

  String get todaySection => _english ? "Today's Hearts" : '今日爱心';

  String todayProgress(int count) =>
      _english ? '$count hearts today' : '今日送出 $count 个爱心';

  String get capReachedToast =>
      _english ? "Today's love is full. Come back tomorrow" : '今天的爱已送满，明天再来';

  String capReachedNearLevelToast(int remaining) => _english
      ? "Today's love is full. $remaining hearts to level up — come back tomorrow!"
      : '今天的爱已送满，还差 $remaining 个爱心升级，明天再来';

  String get frozenProtectionLabel => _english ? 'Frozen protection' : '冻结保护中';

  String frozenChip(int days) =>
      _english ? 'Frozen · $days-day streak' : '冻结保护中 · 连赞 $days 天';

  // ---- 爱心等级 Hero（等级是主角，进度条带数值） ----
  /// 宠物名下方的区块名；等级数字单独一行放大展示。
  String get loveLevelSectionLabel => _english ? 'Love level' : '爱心等级';

  /// 等级进度数值：`20 / 21`。
  ///
  /// 「累计爱心 N」不再用独立胶囊重复表达（同一信息全页只出现一次）。
  String levelProgressValue(int total, int next) => '$total / $next';

  /// 下一档升级奖励 chip：`升到 Lv4 领 5 毛球`。
  String nextLevelRewardChip(int level, int points) => _english
      ? 'Reach ${levelLabel(level)} for $points Furballs'
      : '升到${levelLabel(level)}领 $points 毛球';

  /// 下一档是里程碑档（每 10 级）时的 chip：`升到 Lv10 领 25 毛球`。
  /// 里程碑额外额度由 [nextLevelRewardMilestone] 追加。
  String nextLevelRewardMilestone(int points) =>
      _english ? 'incl. $points milestone' : '含里程碑 +$points';

  String get levelRewardTableLabel => _english ? 'Reward table' : '等级奖励表';

  // ---- 今日爱心主行动 ----
  /// 今日还能送出的爱心数（今日条下方一行）。
  String heartsLeftToday(int remaining) =>
      _english ? '$remaining hearts left today' : '今天还能送 $remaining 个';

  /// 今日爱心主按钮：`给哈士奇送 1 个爱心`；宠物名未知时退化为通用文案。
  String sendHeartCta(String? petName) {
    final name = (petName ?? '').trim();
    if (name.isEmpty) return _english ? 'Send 1 heart' : '送出 1 个爱心';
    return _english ? 'Send 1 heart to $name' : '给$name送 1 个爱心';
  }

  /// 今日已送满时的主按钮（禁用态）。
  String get todayCappedCta => _english ? 'Filled for today' : '今日已送满';

  /// 今日已送满的一行说明：`今天已送满 · 明天再送 1 个就升 Lv4`。
  String cappedUntilTomorrow(int remaining, int nextLevel) => _english
      ? 'Full today · $remaining more tomorrow to reach '
            '${levelLabel(nextLevel)}'
      : '今天已送满 · 明天再送 $remaining 个就升${levelLabel(nextLevel)}';

  // ---- 兑换口径（爱心值不可兑换，毛球可兑换） ----
  String freezeSummary(int count, DateTime expiresAtUtc) {
    final local = expiresAtUtc.toLocal();
    return _english
        ? 'Freeze cards ×$count, expires ${local.month}/${local.day}'
        : '冻结卡 ×$count · ${local.month}月${local.day}日到期';
  }

  String redeemableHearts(int count) =>
      _english ? 'Redeemable $count hearts' : '可兑换爱心 $count';

  String levelUpToast(int level) =>
      '${_english ? 'Love level up' : '爱心升级'} · ${levelLabel(level)}';

  // ---- 升级奖励（档案页手动领取） ----
  String get levelRewardSectionTitle => _english ? 'Level rewards' : '升级奖励';

  /// 待领取角标（有可领取额度时显示）。
  String get levelRewardPendingLabel => _english ? 'Ready' : '待领取';

  /// 主按钮短文案：额度已在标题行展示，按钮不重复数字。
  String get levelRewardClaimShortLabel => _english ? 'Claim' : '领取';

  String levelRewardClaimLabel(int points) =>
      _english ? 'Claim $points Furballs' : '领取 $points 毛球';

  String get levelRewardClaimedLabel => _english ? 'Claimed' : '已领取';

  String get levelRewardEmptyHint => _english
      ? 'Keep leveling up to accumulate Furball rewards'
      : '继续升级爱心等级，可累积升级毛球奖励';

  /// 下一档预览：`下一档 Lv4 +5 · 逢 10 级额外 +20`。
  ///
  /// [milestone] > 0 时追加里程碑额度，与 Hero 卡的下一档 chip 同源。
  String levelRewardUpcomingLine(int level, int points, int milestone) {
    final base = _english
        ? 'Next ${levelLabel(level)} +$points'
        : '下一档 ${levelLabel(level)} +$points';
    if (milestone <= 0) return base;
    return _english
        ? '$base · +$milestone every 10 levels'
        : '$base · 逢 10 级额外 +$milestone';
  }

  // ---- 爱心权益（抖音「我的权益」对应物；一期由已有能力驱动） ----
  String get perksTitle => _english ? 'Heart perks' : '爱心权益';

  String get perksAllLabel => _english ? 'All' : '全部';

  String get perkStreakTitle => _english ? 'Streak bonus' : '连赞加成';

  String perkStreakSub(int bonus) =>
      _english ? 'Daily cap +$bonus' : '爱心上限 +$bonus';

  /// 服务端尚未下发连赞加成数值时的兜底说明（不假装已生效）。
  String get perkStreakSubPending =>
      _english ? 'From a 7-day streak' : '连赞 7 天起加成';

  String perkStreakProgress(int days, int target) => '$days / $target';

  String get perkStreakActiveState => _english ? 'Active' : '已生效';

  String get perkMemberTitle => _english ? 'Member hearts' : '会员爱心';

  String perkMemberSub(int xp) => _english ? '+$xp hearts daily' : '每日 +$xp 爱心';

  String get perkMemberLockedState => _english ? 'Join' : '去开通';

  String get perkMemberActiveState => _english ? 'Active' : '已生效';

  String get perkExchangeTitle => _english ? 'Furball store' : '毛球兑换';

  String get perkExchangeSub => _english ? 'More pet essentials' : '换好物';

  String get perkExchangeState => _english ? 'Redeem' : '去兑换';

  /// 权益弹层各条说明（弹层里给一句「这东西怎么拿到/怎么用」）。
  String get perkStreakSheetHint => _english
      ? 'Keep a 7-day streak for +5 daily cap; a missed day resets progress.'
      : '连赞满 7 天起每日爱心上限 +5；断签后进度重算。';

  String perkMemberSheetHint(int xp) => _english
      ? 'Membership grants +$xp hearts daily plus a higher daily cap.'
      : '开通会员后每日可领爱心值 +$xp，并享每日爱心上限加成。';

  String get perkExchangeSheetHint =>
      _english ? 'Spend Furballs on Cloud Playback and more.' : '用毛球兑换云回看等好物。';

  // ---- 等级奖励表弹层 ----
  String get rewardSheetTitle => _english ? 'Level rewards' : '等级奖励表';

  String get rewardSheetRuleLine => _english
      ? 'Every level pays ${PetLikeEconomy.levelUpBaseReward} Furballs; every 10th level adds a milestone gift.'
      : '每升 1 级 +${PetLikeEconomy.levelUpBaseReward} 毛球；逢 10 级额外领里程碑礼包。';

  String pointsDelta(int points) =>
      _english ? '+$points Furballs' : '+$points 毛球';

  String get rewardSheetCurrentLabel => _english ? 'Now' : '当前';

  String rewardSheetRemainingLine(int remaining) =>
      _english ? '$remaining hearts to go' : '还差 $remaining 个爱心';

  String get rewardSheetMilestoneLabel => _english ? 'Milestone gift' : '里程碑礼包';

  String achievementsUnlocked(List<String> names) => _english
      ? 'Achievement unlocked: ${names.join(' · ')}'
      : '解锁成就：${names.join(' · ')}';

  String levelLabel(int level) => _english ? 'Lv $level' : 'Lv$level';

  String heartsToNextLevel(int remaining) =>
      _english ? '$remaining more hearts to level up' : '还差 $remaining 个爱心升级';

  String get maxLevelLabel => _english ? 'Highest level reached' : '已达最高等级';

  String streakLabel(int days) => _english ? '$days-day streak' : '连赞 $days 天';

  /// 点赞里程碑的称号（只用于点赞结果提示「解锁成就：…」）。
  ///
  /// 档案页的勋章墙不再挂这些里程碑（用户口径 2026-09-24：点赞成就不需要了），
  /// 服务端仍按里程碑发毛球，所以提示保留。
  String badgeName(String code) => switch (code) {
    'hearts-10' => _english ? 'First Heart' : '初体验',
    'hearts-100' => _english ? 'First Spark' : '心意初萌',
    'hearts-500' => _english ? 'Devoted' : '情有独钟',
    'hearts-1000' => _english ? 'Steadfast' : '矢志不渝',
    'hearts-5000' => _english ? 'Ocean Deep' : '情深似海',
    'hearts-10000' => _english ? 'Forever' : '白首同心',
    'streak-7' => _english ? 'Week Pal' : '一周挚友',
    'streak-14' => _english ? 'Half Moon' : '半月知心',
    'streak-30' => _english ? 'Monthly Pal' : '月度挚友',
    'streak-100' => _english ? '100-Day Love' : '百日长情',
    _ => code,
  };

  // ---- 上限加成说明 ----
  String capBonusSummary(int streakBonus, int memberBonus) {
    final parts = <String>[];
    if (streakBonus > 0) {
      parts.add(_english ? 'streak +$streakBonus' : '连赞 +$streakBonus');
    }
    if (memberBonus > 0) {
      parts.add(_english ? 'member +$memberBonus' : '会员 +$memberBonus');
    }
    if (parts.isEmpty) return '';
    return _english
        ? 'Today’s cap boosted: ${parts.join(' · ')}'
        : '今日爱心上限已加成：${parts.join(' · ')}';
  }

  String todayBonusHeartsLine(int count) =>
      _english ? '$count hearts today (not redeemable)' : '其中爱心值 $count（不可兑换）';
}
