import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/device_ui_providers.dart';
import '../../../home/home_models.dart';
import '../../domain/health_goals.dart';

typedef HealthGoalsKey = ({String petId, HomePetSpecies species});

/// 健康三环目标（活动热量 / 运动距离 / 活动小时数）。
///
/// 每只宠物一份，按 `petId` 存进 shared_preferences。首帧先以物种默认值上屏，
/// 恢复成功且用户尚未编辑时再原位替换。目标只影响进度比例，不参与健康判断。
final healthGoalsProvider = NotifierProvider.autoDispose
    .family<HealthGoalsNotifier, HealthGoals, HealthGoalsKey>(
      HealthGoalsNotifier.new,
    );

/// 健康花瓣目标（饮水 / 进食 / 睡眠）。
///
/// 与三环目标分开存储，互不覆盖；其余恢复与保存语义和 [healthGoalsProvider] 一致。
final healthDietGoalsProvider = NotifierProvider.autoDispose
    .family<HealthDietGoalsNotifier, HealthDietGoals, HealthGoalsKey>(
      HealthDietGoalsNotifier.new,
    );

abstract base class _PersistedHealthGoalsNotifier<T> extends Notifier<T> {
  _PersistedHealthGoalsNotifier(this.key);

  final HealthGoalsKey key;

  bool _edited = false;

  String get _prefsKey;

  T get _defaultGoals;

  Map<String, Object> _encode(T goals);

  T? _decode(Object? raw);

  @override
  T build() {
    _edited = false;
    unawaited(_restore());
    return _defaultGoals;
  }

  Future<void> _restore() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      if (_edited || !ref.mounted) return;
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      final restored = _decode(decoded);
      if (restored == null) return;
      state = restored;
    } on Object {
      // 损坏的本地目标不阻断页面，继续使用当前物种的默认值。
    }
  }

  Future<void> save(T goals) async {
    _edited = true;
    if (state != goals) state = goals;
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      await prefs.setString(_prefsKey, jsonEncode(_encode(goals)));
    } on Object {
      // 落盘失败时本次会话仍使用新目标。
    }
  }
}

final class HealthGoalsNotifier
    extends _PersistedHealthGoalsNotifier<HealthGoals> {
  HealthGoalsNotifier(super.key);

  @override
  String get _prefsKey => 'health_goals_v2_${key.petId}';

  @override
  HealthGoals get _defaultGoals => HealthGoals.defaultsFor(key.species);

  @override
  Map<String, Object> _encode(HealthGoals goals) => goals.toJson();

  @override
  HealthGoals? _decode(Object? raw) => HealthGoals.tryFromJson(raw);
}

final class HealthDietGoalsNotifier
    extends _PersistedHealthGoalsNotifier<HealthDietGoals> {
  HealthDietGoalsNotifier(super.key);

  @override
  String get _prefsKey => 'health_diet_goals_v1_${key.petId}';

  @override
  HealthDietGoals get _defaultGoals => HealthDietGoals.defaultsFor(key.species);

  @override
  Map<String, Object> _encode(HealthDietGoals goals) => goals.toJson();

  @override
  HealthDietGoals? _decode(Object? raw) => HealthDietGoals.tryFromJson(raw);
}
