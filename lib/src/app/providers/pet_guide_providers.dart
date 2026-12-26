// 新手指南的**已读标记**（犬版 / 猫版各自独立）。
//
// 为什么按物种分开：首页那枚「新手指南」入口的红点此前是**恒亮占位**（2026-10-16
// 只做了入口 UI，功能页还没接入）。接入之后红点必须变成真话——狗版看过就灭狗版的，
// 猫版没看过红点还在。合成一个「看过指南」的布尔值会让猫用户漏掉猫版内容。
//
// 持久化走 shared_preferences，与 `home_ui_providers.dart` 同一套写法：
// 首帧先用默认值（都没看过）上屏，启动后由 `ui_preferences_bootstrap.dart`
// 异步 `restore` 原位写回；恢复只写内存不落盘，且恢复到达前用户的主动标记优先。

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../pet_guide/pet_guide_models.dart';
import 'device_ui_providers.dart';

/// 新手指南已读标记的存储键。
///
/// value 为 JSON 字符串数组，元素是已看过的物种名（`dog` / `cat`），
/// 例：`["dog"]` 表示只看过犬版。
const petGuideSeenPrefsKey = 'pet_guide_seen_species_v1';

/// 一个物种的稳定存储名（**不要**用 `Enum.name` 之外的写法：它同时是落盘值）。
String petGuideSpeciesStorageKey(PetGuideSpecies species) =>
    species.isCat ? 'cat' : 'dog';

/// 启动时从本地读取的已读标记；结构异常 / 损坏一律回退空档。
Set<PetGuideSpecies> loadPetGuideSeenSpecies(SharedPreferences prefs) {
  final raw = prefs.getStringList(petGuideSeenPrefsKey);
  if (raw == null || raw.isEmpty) return const <PetGuideSpecies>{};
  final result = <PetGuideSpecies>{};
  for (final value in raw) {
    if (value == petGuideSpeciesStorageKey(PetGuideSpecies.cat)) {
      result.add(PetGuideSpecies.cat);
    } else if (value == petGuideSpeciesStorageKey(PetGuideSpecies.dog)) {
      result.add(PetGuideSpecies.dog);
    }
  }
  return Set<PetGuideSpecies>.unmodifiable(result);
}

/// 新手指南已读标记：按物种记录「这一版用户已经进来看过」。
final class PetGuideSeenNotifier extends Notifier<Set<PetGuideSpecies>> {
  PetGuideSeenNotifier([this.initialSeen = const <PetGuideSpecies>{}]);

  /// 启动时从本地恢复的记录。
  final Set<PetGuideSpecies> initialSeen;

  /// 初始值按不可变交出（§12）：[initialSeen] 由调用方注入，可能是可变集合。
  @override
  Set<PetGuideSpecies> build() =>
      Set<PetGuideSpecies>.unmodifiable(initialSeen);

  /// 标记某个物种的指南已看过（进页面即算，重复调用不产生多余通知）。
  void markSeen(PetGuideSpecies species) {
    if (state.contains(species)) return;
    state = Set<PetGuideSpecies>.unmodifiable({...state, species});
    unawaited(_persist());
  }

  /// 启动后异步恢复本地记录（§7.1 prefs 后置）：不落盘；
  /// 本次会话已经标记过的物种优先，恢复只补齐缺失的那些。
  void restore(Set<PetGuideSpecies> seen) {
    if (seen.isEmpty) return;
    final merged = <PetGuideSpecies>{...seen, ...state};
    // 无新增时内容与现值一致：不写 state，避免多余的监听通知。
    if (merged.length == state.length) return;
    state = Set<PetGuideSpecies>.unmodifiable(merged);
  }

  Future<void> _persist() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      await prefs.setStringList(
        petGuideSeenPrefsKey,
        state.map(petGuideSpeciesStorageKey).toList(growable: false),
      );
    } catch (_) {
      // 持久化失败不阻断 UI（如测试环境无插件实现）。
    }
  }
}

final petGuideSeenProvider =
    NotifierProvider<PetGuideSeenNotifier, Set<PetGuideSpecies>>(
      PetGuideSeenNotifier.new,
    );

/// 新手指南**会话内**的当前宠物（**不落盘**）。
///
/// 为什么需要它（2026-10-19 拆成「入口页 + 章节页」之后）：两张页面都要显示同一只
/// 宠物的版本，若各存一份本地 state，从章节页返回入口页就会退回上一只——iOS 侧滑返回
/// 不会带 pop 结果，靠返回值同步必然漏。按 AGENTS §16（跨页面状态收敛到单一 Provider）
/// 收成这一份：首页进入时按当前宠物打底（[reset]），页内「换宠物」改写（[select]），
/// 两张页面都只读它。
///
/// 2026-10-20 重构：从「按物种选择」升级为「按宠物主体选择」——物种只是主体的一部分，
/// 品种与 petId 决定追加哪一套品种专属卡（见 `pet_guide_breed_profile.dart`）。
///
/// 仍然是**会话内**的临时选择：不进 prefs，下次从首页进来会重新以当前宠物为准
/// （否则用户换成猫后再进来看到上一只猫的指南、而屋里站着狗，会产生「数据错了」的错觉）。
final class PetGuideSubjectSelectionNotifier
    extends Notifier<PetGuideSubject?> {
  /// `null` ＝ 本次会话还没打过底，页面回落到自己收到的初始宠物。
  @override
  PetGuideSubject? build() => null;

  /// 从首页进入时用**当前宠物**打底：每次进页面都会覆盖上一次的值。
  void reset(PetGuideSubject subject) {
    if (state == subject) return;
    state = subject;
  }

  /// 页内「换宠物」：切到账号下的另一只。
  void select(PetGuideSubject subject) {
    if (state == subject) return;
    state = subject;
  }
}

final petGuideSubjectSelectionProvider =
    NotifierProvider<PetGuideSubjectSelectionNotifier, PetGuideSubject?>(
      PetGuideSubjectSelectionNotifier.new,
    );
