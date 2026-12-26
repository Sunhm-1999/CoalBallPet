import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'home_pet_like_config.dart';

/// 单只宠物爱心点赞统计（不可变）。
///
/// [totalHearts] 为累计有效爱心（每日封顶内计入），决定等级与成就进度；
/// [todayHearts] 为今日已送出的有效爱心（自然日按 UTC，与签到一致）；
/// [streakDays] 为连续点赞天数（今天已点则含今天，断签清零）；
/// [lastLikeDate] 为最近一次有效点赞的自然日（UTC）。
final class PetLikeStats {
  const PetLikeStats({
    required this.totalHearts,
    required this.todayHearts,
    required this.streakDays,
    this.lastLikeDate,
  });

  static const initial = PetLikeStats(
    totalHearts: 0,
    todayHearts: 0,
    streakDays: 0,
  );

  final int totalHearts;
  final int todayHearts;
  final int streakDays;
  final DateTime? lastLikeDate;

  /// 今日剩余可用爱心；达到上限为 0。
  int get remainingToday => (PetLikeEconomy.dailyHeartCap - todayHearts).clamp(
    0,
    PetLikeEconomy.dailyHeartCap,
  );

  PetLikeLevelConfig get level => petLikeLevelFor(totalHearts);

  PetLikeLevelConfig? get nextLevel => petLikeNextLevel(totalHearts);

  /// 距下一级还差多少爱心；已是最高等级返回 0。
  int get heartsToNextLevel {
    final next = nextLevel;
    if (next == null) return 0;
    return (next.threshold - totalHearts).clamp(0, next.threshold);
  }
}

/// 当前 UTC 自然日（去掉时分秒），与签到自然日口径一致。
DateTime petLikeUtcToday() {
  final now = DateTime.now().toUtc();
  return DateTime.utc(now.year, now.month, now.day);
}

/// 将统计归一化到给定自然日 [today]（UTC）：
/// - 最近点赞早于今天 → 今日计数清零；
/// - 最近点赞早于昨天 → 连赞清零（断签）；
/// - 最近点赞是昨天 → 连赞保留（今天还没点，截止昨天）。
PetLikeStats petLikeStatsEffective(PetLikeStats stats, DateTime today) {
  final last = stats.lastLikeDate;
  if (last == null) {
    return PetLikeStats(
      totalHearts: stats.totalHearts,
      todayHearts: 0,
      streakDays: 0,
    );
  }
  if (last == today) return stats;
  final yesterday = DateTime.utc(today.year, today.month, today.day - 1);
  return PetLikeStats(
    totalHearts: stats.totalHearts,
    todayHearts: 0,
    streakDays: last == yesterday ? stats.streakDays : 0,
    lastLikeDate: last,
  );
}

/// 成就徽章类别。
enum PetLikeBadgeKind { hearts, streak }

/// 成就徽章定义：门槛为累计爱心数（hearts）或连赞天数（streak）。
///
/// 图标为占位资源：正式美术图由设计产出后，把 [assetPath] 指向
/// `assets/pet_app/` 下的图片并按 asset 替换，图标字段即可移除。
final class PetLikeBadge {
  const PetLikeBadge({
    required this.code,
    required this.kind,
    required this.threshold,
    required this.icon,
    required this.iconColor,
    this.assetPath,
  });

  final String code;
  final PetLikeBadgeKind kind;
  final int threshold;

  /// 占位图标；美术资源到位后优先使用 [assetPath]。
  final IconData icon;
  final Color iconColor;
  final String? assetPath;
}

/// 爱心成就徽章（累计有效爱心里程碑，升序）。
const List<PetLikeBadge> petLikeHeartBadges = <PetLikeBadge>[
  PetLikeBadge(
    code: 'hearts-10',
    kind: PetLikeBadgeKind.hearts,
    threshold: 10,
    icon: LucideIcons.leaf,
    iconColor: PetColors.success,
  ),
  PetLikeBadge(
    code: 'hearts-100',
    kind: PetLikeBadgeKind.hearts,
    threshold: 100,
    icon: LucideIcons.heart,
    iconColor: PetColors.likeHeart,
  ),
  PetLikeBadge(
    code: 'hearts-500',
    kind: PetLikeBadgeKind.hearts,
    threshold: 500,
    icon: LucideIcons.heartHandshake,
    iconColor: PetColors.furballDeep,
  ),
  PetLikeBadge(
    code: 'hearts-1000',
    kind: PetLikeBadgeKind.hearts,
    threshold: 1000,
    icon: LucideIcons.sparkles,
    iconColor: PetColors.honey,
  ),
  PetLikeBadge(
    code: 'hearts-5000',
    kind: PetLikeBadgeKind.hearts,
    threshold: 5000,
    icon: LucideIcons.award,
    iconColor: PetColors.warning,
  ),
  PetLikeBadge(
    code: 'hearts-10000',
    kind: PetLikeBadgeKind.hearts,
    threshold: 10000,
    icon: LucideIcons.medal,
    iconColor: PetColors.info,
  ),
];

/// 连赞成就徽章（连续点赞天数里程碑，升序）。
const List<PetLikeBadge> petLikeStreakBadges = <PetLikeBadge>[
  PetLikeBadge(
    code: 'streak-7',
    kind: PetLikeBadgeKind.streak,
    threshold: 7,
    icon: LucideIcons.flame,
    iconColor: PetColors.checkinAccent,
  ),
  PetLikeBadge(
    code: 'streak-14',
    kind: PetLikeBadgeKind.streak,
    threshold: 14,
    icon: LucideIcons.flame,
    iconColor: PetColors.coral,
  ),
  PetLikeBadge(
    code: 'streak-30',
    kind: PetLikeBadgeKind.streak,
    threshold: 30,
    icon: LucideIcons.partyPopper,
    iconColor: PetColors.honey,
  ),
  PetLikeBadge(
    code: 'streak-100',
    kind: PetLikeBadgeKind.streak,
    threshold: 100,
    icon: LucideIcons.trophy,
    iconColor: PetColors.furballRim,
  ),
];

/// 按徽章 code 查找占位图标/配色（爱心 + 连赞）；未知 code 返回 null，
/// 由调用方使用通用心形兜底。
PetLikeBadge? petLikeBadgeByCode(String code) {
  for (final badge in petLikeHeartBadges) {
    if (badge.code == code) return badge;
  }
  for (final badge in petLikeStreakBadges) {
    if (badge.code == code) return badge;
  }
  return null;
}

/// 单个徽章在档案页上的展示状态：进度值与是否已解锁。
final class PetLikeBadgeProgress {
  const PetLikeBadgeProgress({
    required this.badge,
    required this.progress,
    required this.unlocked,
  });

  final PetLikeBadge badge;

  /// 当前累计值（爱心数或连赞天数）。
  final int progress;
  final bool unlocked;
}

/// 由当前统计计算全部成就徽章进度（爱心 + 连赞）。
List<PetLikeBadgeProgress> petLikeBadgeProgress(PetLikeStats stats) {
  return <PetLikeBadgeProgress>[
    for (final badge in petLikeHeartBadges)
      PetLikeBadgeProgress(
        badge: badge,
        progress: stats.totalHearts,
        unlocked: stats.totalHearts >= badge.threshold,
      ),
    for (final badge in petLikeStreakBadges)
      PetLikeBadgeProgress(
        badge: badge,
        progress: stats.streakDays,
        unlocked: stats.streakDays >= badge.threshold,
      ),
  ];
}
