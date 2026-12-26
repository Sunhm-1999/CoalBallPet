import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/providers/device_ui_providers.dart';
import '../../domain/entities/daily_metrics.dart';

/// 用户设置过的每日目标（只存显式改过的项）。
///
/// 没设过的指标不落库，展示时取健康区间下限——这样「默认 = 下限」永远成立，
/// 也不会因为换成另一只宠物而留下不合适的旧目标。
final dailyGoalOverridesProvider =
    NotifierProvider<DailyGoalOverridesNotifier, Map<HealthMetric, double>>(
      DailyGoalOverridesNotifier.new,
    );

class DailyGoalOverridesNotifier extends Notifier<Map<HealthMetric, double>> {
  static const String storageKey = 'maoqiu.health.dailyGoals.v1';

  bool _disposed = false;

  /// 读档未回来时用户已经改过目标：以本次会话的修改为准，不让稍后的读档覆盖。
  bool _touched = false;

  @override
  Map<HealthMetric, double> build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    // 当前 App 的 sharedPreferences 是异步打开的：首帧先用「未设过」这一档，
    // 到达后原位写回。
    unawaited(_restore());
    return const <HealthMetric, double>{};
  }

  Future<void> _restore() async {
    try {
      final SharedPreferences prefs = await ref.read(sharedPreferencesProvider);
      if (_disposed || _touched) return;
      final String? raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return;
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      state = <HealthMetric, double>{
        for (final HealthMetric metric in HealthMetric.values)
          if (decoded[metric.name] case final num value)
            metric: value.toDouble(),
      };
    } catch (_) {
      // 缓存读坏不阻断目标设置：回到默认值。
    }
  }

  /// 设置某一项的目标；传 null 表示恢复「用健康区间下限」。
  Future<void> set(HealthMetric metric, double? value) async {
    _touched = true;
    final Map<HealthMetric, double> next = <HealthMetric, double>{...state};
    if (value == null) {
      next.remove(metric);
    } else {
      next[metric] = value;
    }
    state = next;
    try {
      final SharedPreferences prefs = await ref.read(sharedPreferencesProvider);
      await prefs.setString(
        storageKey,
        jsonEncode(<String, double>{
          for (final MapEntry<HealthMetric, double> entry in next.entries)
            entry.key.name: entry.value,
        }),
      );
    } catch (_) {
      // 持久化失败不阻断 UI：本次会话内仍然使用刚设置的目标。
    }
  }
}
