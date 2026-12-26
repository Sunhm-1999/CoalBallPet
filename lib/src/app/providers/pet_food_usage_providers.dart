import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'device_ui_providers.dart';

/// 「能不能吃」页食物的**本机使用次数**：每点开一条食物的详情记一次。
///
/// 用户口径 2026-10-22：「把能不能吃里面的食品的展示顺序按照用户使用最高到最低排序」。
///
/// 口径与边界：
/// * 工程里没有全站埋点 / 服务端热度接口，这里只能记**本机**次数——换设备、清缓存会
///   归零，多人共用一台设备时按这台设备的总次数算；
/// * 列表排序：次数高的在前，次数相同（含从未点过）保持知识库的目录顺序，避免每次
///   打开都跳来跳去；
/// * 新用户没有任何记录时，列表与改动前逐条一致（稳定兜底）。
final petFoodUsageProvider =
    NotifierProvider<PetFoodUsageNotifier, Map<String, int>>(
      PetFoodUsageNotifier.new,
    );

class PetFoodUsageNotifier extends Notifier<Map<String, int>> {
  /// 本地存储键（JSON：`{食物 id: 次数}`）。
  static const String prefsKey = 'pet_food_usage_counts';

  @override
  Map<String, int> build() {
    // 恢复是异步的（§7.1 prefs 后置）：先给空表，恢复回来后合并，已有点击结果优先。
    unawaited(_restore());
    return const <String, int>{};
  }

  Future<void> _restore() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      final raw = prefs.getString(prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final restored = <String, int>{};
      decoded.forEach((key, value) {
        if (key is! String) return;
        if (value is int) {
          restored[key] = value;
        } else if (value is num) {
          restored[key] = value.toInt();
        }
      });
      if (restored.isEmpty) return;
      // 本次会话里已经点过的次数优先，不被旧记录覆盖。
      state = Map<String, int>.unmodifiable(<String, int>{
        ...restored,
        ...state,
      });
    } on Object {
      // 恢复失败不阻断页面；本次会话的点击照常累计。
    }
  }

  /// 记一次「点开了这条食物」。
  void record(String id) {
    if (id.isEmpty) return;
    state = Map<String, int>.unmodifiable(<String, int>{
      ...state,
      id: (state[id] ?? 0) + 1,
    });
    unawaited(_persist());
  }

  Future<void> _persist() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      await prefs.setString(prefsKey, jsonEncode(state));
    } on Object {
      // 落盘失败不阻断交互；下次点开仍会累计。
    }
  }
}
