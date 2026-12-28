import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/device_ui_providers.dart';
import '../../../home/home_models.dart';
import '../../domain/health_goals.dart';

typedef HealthGoalsKey = ({String petId, HomePetSpecies species});

/// 健康三环目标。
///
/// 每只宠物一份，按 `petId` 存进 shared_preferences。首帧先以物种默认值上屏，
/// 恢复成功且用户尚未编辑时再原位替换。目标只影响进度比例，不参与健康判断。
final healthGoalsProvider = NotifierProvider.autoDispose
    .family<HealthGoalsNotifier, HealthGoals, HealthGoalsKey>(
      HealthGoalsNotifier.new,
    );

final class HealthGoalsNotifier extends Notifier<HealthGoals> {
  HealthGoalsNotifier(this.key);

  final HealthGoalsKey key;

  bool _edited = false;

  String get _prefsKey => 'health_goals_v2_${key.petId}';

  @override
  HealthGoals build() {
    _edited = false;
    unawaited(_restore());
    return HealthGoals.defaultsFor(key.species);
  }

  Future<void> _restore() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      if (_edited || !ref.mounted) return;
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      final restored = HealthGoals.tryFromJson(decoded);
      if (restored == null) return;
      state = restored;
    } on Object {
      // 损坏的本地目标不阻断页面，继续使用当前物种的默认值。
    }
  }

  Future<void> save(HealthGoals goals) async {
    _edited = true;
    if (state != goals) state = goals;
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      await prefs.setString(_prefsKey, jsonEncode(goals.toJson()));
    } on Object {
      // 落盘失败时本次会话仍使用新目标。
    }
  }
}
