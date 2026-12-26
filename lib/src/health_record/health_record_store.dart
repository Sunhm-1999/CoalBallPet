import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'health_record_models.dart';

/// 「记数据」的本机缓存（`shared_preferences`）。
///
/// 用户口径 2026-11-25：这四项是用户**手动**记的数据，没有服务端接口可写，
/// 因此落盘就是唯一真源。缓存按**宠物**分档（`health_record.v1.<petId>`），
/// 存四项各自的记录数组；一只宠物一份，不跨账号 / 不跨宠物串数据。
///
/// 只保留最近 [retentionDays] 天：详情页只读「今天」，留一小段历史是为了跨天 /
/// 换时区时用户仍能回看昨天记了什么，缓存本身不会无限长。
final class HealthRecordStore {
  HealthRecordStore(this._preferences, {this.clock = DateTime.now});

  final Future<SharedPreferences> _preferences;

  /// 时钟：算「保留最近 N 天」的截点；预览 / 用例可注入固定时间。
  final DateTime Function() clock;

  /// 缓存键前缀；完整键 = 前缀 + petId。
  static const String keyPrefix = 'health_record.v1.';

  /// 保留天数（含今天）。
  static const int retentionDays = 31;

  /// 读取这只宠物的记录；没有缓存 / 坏数据时回退空表。
  Future<Map<HealthRecordKind, List<HealthRecordEntry>>> load(
    String petId,
  ) async {
    if (petId.isEmpty) {
      return const <HealthRecordKind, List<HealthRecordEntry>>{};
    }
    try {
      final prefs = await _preferences;
      final raw = prefs.getString('$keyPrefix$petId');
      if (raw == null || raw.isEmpty) {
        return const <HealthRecordKind, List<HealthRecordEntry>>{};
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return const <HealthRecordKind, List<HealthRecordEntry>>{};
      }
      final cutoff = clock().subtract(const Duration(days: retentionDays));
      final result = <HealthRecordKind, List<HealthRecordEntry>>{};
      for (final kind in HealthRecordKind.values) {
        final items = decoded[kind.name];
        if (items is! List) continue;
        final entries = <HealthRecordEntry>[];
        for (final item in items) {
          final entry = HealthRecordEntry.fromJson(item);
          if (entry == null || entry.at.isBefore(cutoff)) continue;
          entries.add(entry);
        }
        if (entries.isEmpty) continue;
        entries.sort((a, b) => b.at.compareTo(a.at));
        result[kind] = List<HealthRecordEntry>.unmodifiable(entries);
      }
      return Map<HealthRecordKind, List<HealthRecordEntry>>.unmodifiable(
        result,
      );
    } on Object {
      // 缓存读坏不阻断记录：当作没有历史，页面从空态开始。
      return const <HealthRecordKind, List<HealthRecordEntry>>{};
    }
  }

  /// 覆盖保存这只宠物的记录；失败静默（下次记录时再写一遍）。
  Future<void> save(
    String petId,
    Map<HealthRecordKind, List<HealthRecordEntry>> entries,
  ) async {
    if (petId.isEmpty) return;
    try {
      final prefs = await _preferences;
      final cutoff = clock().subtract(const Duration(days: retentionDays));
      final data = <String, Object?>{};
      for (final kind in HealthRecordKind.values) {
        final items = entries[kind];
        if (items == null || items.isEmpty) continue;
        final fresh = <Object?>[
          for (final entry in items)
            if (!entry.at.isBefore(cutoff)) entry.toJson(),
        ];
        if (fresh.isEmpty) continue;
        data[kind.name] = fresh;
      }
      await prefs.setString('$keyPrefix$petId', jsonEncode(data));
    } on Object {
      // 落盘失败不阻断 UI（与其它 prefs 偏好同一口径）。
    }
  }
}
