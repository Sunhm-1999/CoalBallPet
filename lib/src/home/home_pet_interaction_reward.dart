// 宠物卡「互动」爱心值奖励的**本地日额度账本**。
//
// 口径（用户 2026-10-2x 拍板）：爱心值**只保留「双击卡片宠物形象」这一条来源**——
// 双击一次 +1 爱心值，**每只宠物每个 UTC 自然日最多
// [PetInteractionRewardEconomy.dailyCap] 点**，用完当天不再发。
//
// 原先还有第二条来源（动作弹层 / 手势里的互动动作），它与摸头 / 握手 / 撸狗那一整套
// 手势、互动目录、互动爱心结算一起删除，本账本因此只剩双击这一条调用方
// （`HomePlayCard._handleLikeAt`）。
//
// 为什么额度记在客户端：
// - 爱心值本身走既有**点赞链路**（`HomePetLikeControllerNotifier.like()` →
//   服务端 `POST /furball_home/orders/pet_like/submit`），因此依旧计入爱心等级 /
//   累计成就，并受服务端「每日爱心上限」约束——这条不需要改后端契约（submit
//   现有入参只有 petId + idempotencyKey，本次没有新增字段）。
// - 「互动最多 5 点/天」是**产品规则**，服务端契约里没有这个维度（它只认识
//   一次点赞），所以按 UTC 自然日在这里计数并持久化：每天一个键、跨天自然重置、
//   不做补算，与 `home_pet_like_notifier.dart` 的日键同一口径（自然日一律按 UTC，
//   与签到一致）。
//
// 键名：`home_pet_interaction_day_<yyyyMMdd>_<petId>` = 当日已发出的互动点数。
// 启动后由 `app/providers/ui_preferences_bootstrap.dart` 异步恢复（§7.1 prefs
// 后置：首帧先用空表上屏，prefs 到达后原位写回）。

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/providers/device_ui_providers.dart';
import 'home_pet_like_models.dart';

/// 互动爱心值口径。
abstract final class PetInteractionRewardEconomy {
  /// 每只宠物每个自然日可领的互动爱心值上限（1 次互动 = 1 点）。
  static const dailyCap = 5;
}

const _homePetInteractionDayPrefix = 'home_pet_interaction_day_';

/// 某自然日（UTC）的互动爱心点数键：
/// `home_pet_interaction_day_<yyyyMMdd>_<petId>`。
String homePetInteractionRewardDayPrefsKey(DateTime day, String petId) {
  final datePart =
      '${day.year.toString().padLeft(4, '0')}'
      '${day.month.toString().padLeft(2, '0')}'
      '${day.day.toString().padLeft(2, '0')}';
  return '$_homePetInteractionDayPrefix$datePart'
      '_'
      '$petId';
}

/// 从已打开的 [SharedPreferences] 恢复**今天**的互动爱心点数；
/// 只认识今天那一个键（跨天即失效，不做补算），脏数据（非整数、非正数）忽略。
Map<String, int> loadHomePetInteractionRewards(SharedPreferences prefs) {
  final today = petLikeUtcToday();
  final prefix = homePetInteractionRewardDayPrefsKey(today, '');
  final rewards = <String, int>{};
  for (final key in prefs.getKeys()) {
    if (!key.startsWith(prefix)) continue;
    final petId = key.substring(prefix.length);
    if (petId.isEmpty) continue;
    final value = prefs.get(key);
    if (value is! int || value <= 0) continue;
    rewards[petId] = value;
  }
  return rewards;
}

/// 每只宠物「今天已发出的互动爱心点数」。
///
/// 内存态即时、异步落盘（落盘失败不阻断互动体验）；跨天不需要清理——键里带日期，
/// 读的时候只认今天那一个键。
final class HomePetInteractionRewardNotifier
    extends Notifier<Map<String, int>> {
  HomePetInteractionRewardNotifier([
    Map<String, int> initialRewards = const <String, int>{},
  ]) : _initialRewards = Map<String, int>.unmodifiable(initialRewards);

  /// 启动时从本地恢复的今日点数；未持久化过则为空表。
  final Map<String, int> _initialRewards;

  @override
  Map<String, int> build() => _initialRewards;

  /// 今天已发给 [petId] 的互动爱心点数。
  int grantedToday(String petId) => state[petId] ?? 0;

  /// 今天还能发几点（0 表示额度用完）。
  int remainingFor(String petId) =>
      (PetInteractionRewardEconomy.dailyCap - grantedToday(petId)).clamp(
        0,
        PetInteractionRewardEconomy.dailyCap,
      );

  /// 为一次**双击宠物形象**发 1 点爱心值。
  ///
  /// 返回 false 表示**今天额度已用完**：调用方据此不发飞心动画、也不提交点赞
  /// （否则用户会看到「爱心飞过去但数字没动」）。
  bool tryAward(String petId) {
    if (petId.isEmpty) return false;
    final granted = grantedToday(petId);
    if (granted >= PetInteractionRewardEconomy.dailyCap) return false;
    final next = granted + 1;
    state = Map<String, int>.unmodifiable(<String, int>{...state, petId: next});
    unawaited(_persist(petId, next));
    return true;
  }

  /// 启动后异步恢复今日点数（§7.1 prefs 后置）：不落盘；
  /// 本次会话已发出的点数优先，恢复只补齐缺失的 petId。
  void restore(Map<String, int> rewards) {
    if (rewards.isEmpty) return;
    final merged = <String, int>{...rewards, ...state};
    if (merged.length == state.length) return;
    state = Map<String, int>.unmodifiable(merged);
  }

  Future<void> _persist(String petId, int count) async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      await prefs.setInt(
        homePetInteractionRewardDayPrefsKey(petLikeUtcToday(), petId),
        count,
      );
    } on Object {
      // 本地持久化失败不阻断互动（如测试环境无插件实现）。
    }
  }
}

/// 每只宠物今天的互动爱心点数（按 petId 聚合）。
final homePetInteractionRewardProvider =
    NotifierProvider<HomePetInteractionRewardNotifier, Map<String, int>>(
      HomePetInteractionRewardNotifier.new,
    );
