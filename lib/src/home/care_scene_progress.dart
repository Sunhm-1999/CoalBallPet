/// 照护卡引导文案要用到的「进度事实」。
///
/// 有这些事实，依据那句才能从「建议」变成「按它自己的记录说话」：距上次多久、
/// 还差什么没做、解锁了哪些地方、已会什么本领。
///
/// **每一项都可以为空**：没有数据时对应那句自动退回不带数字的通用说法，
/// 不会出现「0 天」「未知」这类硬凑的字眼。
///
/// 数据来源（接真源时按这个填）：
/// - 洗澡 / 驱虫疫苗 → 到店服务台账的最近一次完成时间（`StoreTask.completedAtUtc`）
///   与疫苗本的下一次接种（需要后端补字段）；
/// - 健康小提醒 → 品种 / 季节规则（本地规则或服务端建议接口）；
/// - 解锁地点 → 宠物日记里带地点的动态（目前日记没有地点字段，需补）。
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
  );
}
