// 注册礼引导（新用户第一次进「毛球小屋」时的「恭喜获得注册礼」引导）
// 是否已经展示过。
//
// 需求方 2026-09-18 口径：这条引导**只弹一次**；用户卸载重装后本地标记随包
// 数据一起清空，所以会再弹一次——正因如此标记必须存在**本机**
// （shared_preferences），不上服务端、也不按账号记。
//
// 启动后由 `ui_preferences_bootstrap.dart` 异步恢复（§7.1 prefs 后置：
// 首帧先用默认值上屏，恢复只写内存不落盘，且不覆盖用户在恢复到达前的操作）。

import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'device_ui_providers.dart';

/// 注册礼引导「已展示」的存储键。
const newUserRegistrationGuideSeenPrefsKey =
    'new_user_registration_guide_seen_v1';

/// 从已打开的 [SharedPreferences] 恢复标记；未持久化过视为没弹过。
bool loadNewUserRegistrationGuideSeen(SharedPreferences prefs) =>
    prefs.getBool(newUserRegistrationGuideSeenPrefsKey) ?? false;

final class NewUserRegistrationGuideNotifier extends Notifier<bool> {
  NewUserRegistrationGuideNotifier([this.initialSeen = false]);

  /// 启动时从本地恢复的标记；未持久化过为 false（还会弹一次）。
  final bool initialSeen;

  /// 本次会话内是否已经弹过；弹过之后启动恢复不再把标记改回未弹。
  bool _claimed = false;

  @override
  bool build() => initialSeen;

  /// 记为已弹过（幂等：已记过不再重复落盘）。
  void markSeen() {
    if (state) return;
    _claimed = true;
    state = true;
    unawaited(_persist());
  }

  /// 启动后异步恢复本地标记（§7.1 prefs 后置）：不落盘；
  /// 本次会话已弹过时保持已弹，不被本地旧值覆盖。
  void restore(bool seen) {
    if (_claimed) return;
    state = seen;
  }

  Future<void> _persist() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      await prefs.setBool(newUserRegistrationGuideSeenPrefsKey, true);
    } catch (_) {
      // 持久化失败不阻断 UI（如测试环境无插件实现）；本次会话内仍算已展示。
    }
  }
}

/// 注册礼引导是否已经弹过（默认没弹过）。
final newUserRegistrationGuideSeenProvider =
    NotifierProvider<NewUserRegistrationGuideNotifier, bool>(
      NewUserRegistrationGuideNotifier.new,
    );

/// 本次进入「无宠物毛球小屋」是不是**普通登录 / 会话恢复**（不是刚注册落进来的）。
///
/// 用户口径 2026-09-30：注册礼引导**只在刚注册完那一次弹**；此前只看「本机没弹过 +
/// 账号还没宠物」，于是**普通登录一个无宠物账号也会弹**。置位点：
/// · 登录成功进 `/home` → 无宠物重定向 `/new-user-home`（`home_page.dart`）→ 置 true；
/// · 会话恢复直接落到 `/new-user-home`（`splash_gate.dart`）→ 置 true；
/// · **注册成功**导航去 `/new-user-home` 之前复位 false（`auth_page.dart`）。
///
/// 只存内存：每次落 `/new-user-home` 之前都会被显式置位，冷启动走的是会话恢复那条
/// （置 true），所以不需要落盘；与「注册礼已弹过」标记
/// （[newUserRegistrationGuideSeenProvider]）一起构成「两个条件都满足才弹」。
final class OrdinaryLoginEntryNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool ordinaryLogin) => state = ordinaryLogin;
}

/// 本次进入无宠物毛球小屋是不是普通登录 / 会话恢复（true＝注册礼引导不再弹）。
final ordinaryLoginEntryProvider =
    NotifierProvider<OrdinaryLoginEntryNotifier, bool>(
      OrdinaryLoginEntryNotifier.new,
    );
