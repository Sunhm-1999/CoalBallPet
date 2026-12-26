/// 照护卡引导文案要用到的「进度事实」。
///
/// 有这些事实，依据那句才能从「建议」变成「按它自己的记录说话」：距上次多久、
/// 还差什么没做、解锁了哪些地方、已会什么本领、下一场比赛是哪一场。
///
/// **每一项都可以为空**：没有数据时对应那句自动退回不带数字的通用说法，
/// 不会出现「0 天」「未知」这类硬凑的字眼。
///
/// 数据来源（接真源时按这个填）：
/// - 洗澡 / 驱虫疫苗 → 到店服务台账的最近一次完成时间（`StoreTask.completedAtUtc`）
///   与疫苗本的下一次接种（需要后端补字段）；
/// - 健康小提醒 → 品种 / 季节规则（本地规则或服务端建议接口）；
/// - 解锁地点 → 宠物日记里带地点的动态（目前日记没有地点字段，需补）；
/// - 本领 → 宠物学院技能点的通过状态；
/// - 比赛 → 萌宠擂台的本届报名与上届成绩（赛事入口已有报名状态与倒计时）。
final class CareSceneProgress {
  const CareSceneProgress({
    this.daysSinceBath,
    this.pendingVaccines,
    this.daysSinceDeworming,
    this.healthTip,
    this.unlockedPlaces = const <String>[],
    this.unlockedPlaceCount,
    this.lastPlaceName,
    this.lastPlaceMood,
    this.suggestedPlace,
    this.learningGoal,
    this.learnedSkills = const <String>[],
    this.remainingSkills,
    this.learningStandard,
    this.contestEntryCount,
    this.contestRecommendedGroup,
    this.contestLastResult,
    this.contestPrize,
  });

  // ---- 洗澡 ----
  /// 距上次洗澡多少天。
  final int? daysSinceBath;

  // ---- 看病 ----
  /// 还差几针疫苗没打。
  final int? pendingVaccines;

  /// 距上次驱虫多少天。
  final int? daysSinceDeworming;

  /// 一句健康小提醒（如「换毛期补点卵磷脂」）。
  final String? healthTip;

  // ---- 出门闯荡世界 ----
  /// 已解锁的地点（按解锁时间倒序，卡面只取前两个名字）。
  final List<String> unlockedPlaces;

  /// 已解锁地点总数（用于「等 5 处」）。
  final int? unlockedPlaceCount;

  /// 上次去的地方名（可选，用来串「上次玩疯了」）。
  final String? lastPlaceName;

  /// 上次游玩的状态词（如「玩疯了」）。
  final String? lastPlaceMood;

  /// 这次建议去的地方。
  final String? suggestedPlace;

  // ---- 本领 ----
  /// 正在练的目标动作（如「出门不爆冲」）。
  final String? learningGoal;

  /// 已经学会的动作（卡面只取前两个名字）。
  final List<String> learnedSkills;

  /// 还差几个动作。
  final int? remainingSkills;

  /// 达标后能拿到的说法（如「优秀小狗」）。
  final String? learningStandard;

  // ---- 比赛 ----
  /// 这是第几次参赛。
  final int? contestEntryCount;

  /// 推荐报名的组别（如「敏捷组」）。
  final String? contestRecommendedGroup;

  /// 上次参赛成绩（如「体验组第 2 名」）。
  final String? contestLastResult;

  /// 报名能拿到的奖励（如「报名有好礼」）。
  final String? contestPrize;

  /// **Mock 口径**：真源接上之前，用它把卡面文案跑成「有记录」的样子。
  ///
  /// 用户口径 2026-09-16：「现在我们其实就是没有数据的，我们先假装 mock」。
  /// 接真源时把 `home_page.dart` 里那个开关指向真实数据即可，卡面代码不用动。
  static const mock = CareSceneProgress(
    daysSinceBath: 28,
    pendingVaccines: 1,
    daysSinceDeworming: 62,
    healthTip: '换毛期补点卵磷脂',
    unlockedPlaces: <String>['泰山', '玄武湖'],
    unlockedPlaceCount: 5,
    lastPlaceName: '玄武湖',
    lastPlaceMood: '玩疯了',
    suggestedPlace: '老山森林公园',
    learningGoal: '出门不爆冲',
    learnedSkills: <String>['坐下', '握手'],
    remainingSkills: 2,
    learningStandard: '优秀小狗',
    contestEntryCount: 3,
    contestRecommendedGroup: '敏捷组',
    contestLastResult: '体验组第 2 名',
    contestPrize: '报名有好礼',
  );
}
