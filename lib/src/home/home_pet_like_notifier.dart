// 宠物卡双击点赞统计（本地缓存）。
//
// 每只宠物独立维护：累计有效爱心、今日爱心、连赞天数与最近点赞自然日，
// 经 shared_preferences 跨重启持久化；生产启动后由
// `app/providers/ui_preferences_bootstrap.dart` 异步恢复全部键（§7.1 prefs
// 后置：首帧先用空表上屏，prefs 到达后原位写回），点赞时内存态立即更新、
// 异步落盘，持久化失败不阻断体验。
//
// 自然日按 UTC 计算，与每日签到口径一致；每日爱心有上限（见
// `PetLikeEconomy.dailyHeartCap`），超出上限的点击只保留动效、不计成长。

import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/providers/device_ui_providers.dart';
import 'home_pet_like_config.dart';
import 'home_pet_like_models.dart';

/// 本地点赞统计的 shared_preferences 键前缀。
const homePetLikePrefsPrefix = 'home_pet_like_';

const _homePetLikeDayPrefix = 'home_pet_like_day_';
const _homePetLikeStreakPrefix = 'home_pet_like_streak_';

/// 累计有效爱心键：`home_pet_like_<petId>`（兼容旧版点赞数，字段含义不变）。
String homePetLikePrefsKey(String petId) => '$homePetLikePrefsPrefix$petId';

/// 某自然日（UTC）的有效爱心计数键：`home_pet_like_day_<yyyyMMdd>_<petId>`。
String homePetLikeDayPrefsKey(DateTime day, String petId) {
  final datePart =
      '${day.year.toString().padLeft(4, '0')}'
      '${day.month.toString().padLeft(2, '0')}'
      '${day.day.toString().padLeft(2, '0')}';
  return '$_homePetLikeDayPrefix$datePart'
      '_'
      '$petId';
}

/// 连赞记录键：`home_pet_like_streak_<petId>`，值为 JSON `{days,last}`。
String homePetLikeStreakPrefsKey(String petId) =>
    '$_homePetLikeStreakPrefix$petId';

String _formatDate(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// 解析 `yyyy-MM-dd` 为 UTC 自然日；非法或不存在日期返回 null。
DateTime? _parseUtcDate(String value) {
  final parts = value.split('-');
  if (parts.length != 3) return null;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;
  final date = DateTime.utc(year, month, day);
  if (_formatDate(date) != value) return null;
  return date;
}

/// 从已打开的 [SharedPreferences] 恢复全部宠物点赞统计；
/// 忽略空键名、非整数、非正数、非法日期与非法 JSON 的脏数据。
Map<String, PetLikeStats> loadHomePetLikeStats(SharedPreferences prefs) {
  final today = petLikeUtcToday();
  final totals = <String, int>{};
  final todayCounts = <String, int>{};
  final streakDays = <String, int>{};
  final lastDates = <String, DateTime>{};

  for (final key in prefs.getKeys()) {
    if (key.startsWith(_homePetLikeDayPrefix)) {
      final rest = key.substring(_homePetLikeDayPrefix.length);
      final separator = rest.indexOf('_');
      if (separator <= 0) continue;
      final datePart = rest.substring(0, separator);
      final petId = rest.substring(separator + 1);
      if (petId.isEmpty || datePart.length != 8) continue;
      final value = prefs.get(key);
      if (value is! int || value <= 0) continue;
      final day = _parseUtcDate(
        '${datePart.substring(0, 4)}-'
        '${datePart.substring(4, 6)}-'
        '${datePart.substring(6, 8)}',
      );
      if (day != today) continue;
      todayCounts[petId] = value;
      continue;
    }
    if (key.startsWith(_homePetLikeStreakPrefix)) {
      final petId = key.substring(_homePetLikeStreakPrefix.length);
      if (petId.isEmpty) continue;
      final value = prefs.get(key);
      if (value is! String) continue;
      final Object? decoded;
      try {
        decoded = jsonDecode(value);
      } on FormatException {
        continue;
      }
      if (decoded is! Map<String, dynamic>) continue;
      final days = decoded['days'];
      final last = decoded['last'];
      if (days is! int || days <= 0 || last is! String) continue;
      final lastDate = _parseUtcDate(last);
      if (lastDate == null) continue;
      streakDays[petId] = days;
      lastDates[petId] = lastDate;
      continue;
    }
    if (key.startsWith(homePetLikePrefsPrefix)) {
      final petId = key.substring(homePetLikePrefsPrefix.length);
      if (petId.isEmpty) continue;
      final value = prefs.get(key);
      if (value is! int || value <= 0) continue;
      totals[petId] = value;
    }
  }

  final petIds = <String>{
    ...totals.keys,
    ...todayCounts.keys,
    ...streakDays.keys,
  };
  return <String, PetLikeStats>{
    for (final petId in petIds)
      petId: petLikeStatsEffective(
        PetLikeStats(
          totalHearts: totals[petId] ?? 0,
          todayHearts: todayCounts[petId] ?? 0,
          streakDays: streakDays[petId] ?? 0,
          lastLikeDate: lastDates[petId],
        ),
        today,
      ),
  };
}

/// 单次点赞的结果：是否计入成长，以及是否首次触顶需要提示。
enum HomePetLikeResult { added, capReached, alreadyCapped }

final class HomePetLikeStatsNotifier
    extends Notifier<Map<String, PetLikeStats>> {
  HomePetLikeStatsNotifier([
    Map<String, PetLikeStats> initialStats = const <String, PetLikeStats>{},
  ]) : _initialStats = Map<String, PetLikeStats>.unmodifiable(initialStats);

  /// 启动时从本地恢复的统计；未持久化过则为空表。
  final Map<String, PetLikeStats> _initialStats;

  /// 本会话内已提示过「今日爱心送满」的 petId 集合；只用于避免重复 toast，
  /// 不持久化，跨天/重启后自然重新提示。
  final Set<String> _capNotified = <String>{};

  @override
  Map<String, PetLikeStats> build() => _initialStats;

  /// 为 [petId] 记录一次点赞。有效爱心（未触顶）会计入累计、今日计数与
  /// 连赞天数；触顶后的点击返回 [HomePetLikeResult.capReached]（首次）或
  /// [HomePetLikeResult.alreadyCapped]（后续静默），不改变任何统计。
  HomePetLikeResult like(String petId) {
    final today = petLikeUtcToday();
    final current = petLikeStatsEffective(
      state[petId] ?? PetLikeStats.initial,
      today,
    );
    final isTodayLike = current.lastLikeDate == today;
    if (isTodayLike && current.todayHearts >= PetLikeEconomy.dailyHeartCap) {
      return _capNotified.add(petId)
          ? HomePetLikeResult.capReached
          : HomePetLikeResult.alreadyCapped;
    }
    _capNotified.remove(petId);
    final yesterday = DateTime.utc(today.year, today.month, today.day - 1);
    final nextStreak = isTodayLike
        ? current.streakDays
        : current.lastLikeDate == yesterday
        ? current.streakDays + 1
        : 1;
    final next = PetLikeStats(
      totalHearts: current.totalHearts + 1,
      todayHearts: current.todayHearts + 1,
      streakDays: nextStreak,
      lastLikeDate: today,
    );
    state = Map<String, PetLikeStats>.unmodifiable(<String, PetLikeStats>{
      ...state,
      petId: next,
    });
    unawaited(_persist(petId, next));
    return HomePetLikeResult.added;
  }

  /// 启动后异步恢复本地统计（§7.1 prefs 后置）：不落盘；
  /// 本次会话已产生的点赞结果优先，恢复只补齐缺失的 petId。
  void restore(Map<String, PetLikeStats> stats) {
    if (stats.isEmpty) return;
    final merged = <String, PetLikeStats>{...stats, ...state};
    // 无新增 petId 时内容与现值一致：不写 state，避免多余的监听通知。
    if (merged.length == state.length) return;
    state = Map<String, PetLikeStats>.unmodifiable(merged);
  }

  Future<void> _persist(String petId, PetLikeStats stats) async {
    final last = stats.lastLikeDate;
    if (last == null) return;
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      await prefs.setInt(homePetLikePrefsKey(petId), stats.totalHearts);
      await prefs.setInt(
        homePetLikeDayPrefsKey(last, petId),
        stats.todayHearts,
      );
      await prefs.setString(
        homePetLikeStreakPrefsKey(petId),
        jsonEncode(<String, Object>{
          'days': stats.streakDays,
          'last': _formatDate(last),
        }),
      );
    } on Object {
      // 本地持久化失败不阻断点赞体验（如测试环境无插件实现）。
    }
  }
}

/// 宠物卡双击点赞统计（按 petId 聚合，内存态即时、异步落盘）。
final homePetLikeStatsProvider =
    NotifierProvider<HomePetLikeStatsNotifier, Map<String, PetLikeStats>>(
      HomePetLikeStatsNotifier.new,
    );
