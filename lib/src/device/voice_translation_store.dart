// 项圈「宠物在说话」的本地译文缓存。
//
// 用户 2026-12-01 口径：「如果翻译过了，就要把宠物翻译过的文案一直显示在语音
// 下面，不要让用户每次进入后都重新翻译一遍。」
//
// 只缓存**翻译成功且有正文**的那一条：翻译中 / 没结果都不落盘——「无法识别翻译」
// 是一个结论，不能当成译文长期展示。按账号隔离（与其它本地缓存同一口径），键为
// 声音事件的 `eventId`（UUID，跨翻页 / 下拉刷新稳定）。
//
// 原声地址是 COS 短期签名地址（约 1 小时），只在内存里用、不持久化；译文是纯
// 文本，可以长期保留。条数封顶，避免本地无限膨胀；解析时跳过任何字段缺失 /
// 类型不对的脏数据，不影响整份缓存。

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 一条本地缓存的宠物语译文。
final class VoiceTranslationRecord {
  const VoiceTranslationRecord({
    required this.eventId,
    required this.petId,
    required this.text,
    required this.translatedAtMs,
  });

  /// 对应声音事件的 eventId（缓存 key）。
  final String eventId;

  /// 来源宠物 ID（随译文留一份）。
  final String petId;

  /// 翻译正文（后端 `text`，已 trim；空正文不缓存）。
  final String text;

  /// 翻译成功时刻（Unix 毫秒），落盘时按它倒序封顶。
  final int translatedAtMs;

  Map<String, Object?> toJson() => <String, Object?>{
    'eventId': eventId,
    'petId': petId,
    'text': text,
    'translatedAt': translatedAtMs,
  };

  /// 解析一条缓存；eventId / 正文缺失或非法时返回 null（整份缓存跳过这一条）。
  static VoiceTranslationRecord? fromJson(Object? value) {
    if (value is! Map) return null;
    final eventId = _readString(value['eventId']).trim();
    final text = _readString(value['text']).trim();
    if (eventId.isEmpty || text.isEmpty) return null;
    return VoiceTranslationRecord(
      eventId: eventId,
      petId: _readString(value['petId']).trim(),
      text: text,
      translatedAtMs: _readInt(value['translatedAt']),
    );
  }
}

String _readString(Object? value) => value is String ? value : '';

/// 兼容 JSON 解出来的 int / double / 十进制字符串；其它一律按 0。
int _readInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

/// 本地译文的 `shared_preferences` 持久化。
///
/// 每次读 / 写都现取 [SharedPreferences] 实例；读写失败一律静默返回空 / 放弃
/// 落盘——本地缓存不能阻断声音页主流程。
final class VoiceTranslationStore {
  const VoiceTranslationStore(this._preferences);

  /// 存储键前缀；完整键 = 前缀 + 账号标识（未登录为 `anonymous`）。
  static const String prefsKeyPrefix = 'collar_voice_translations_v1.';

  /// 单个账号最多保留的译文条数：超出后丢弃最旧的，避免本地无限膨胀。
  static const int maxEntries = 300;

  final Future<SharedPreferences> _preferences;

  static String prefsKey(String accountKey) {
    final key = accountKey.trim();
    return '$prefsKeyPrefix${key.isEmpty ? 'anonymous' : key}';
  }

  /// 读取某个账号的译文缓存（eventId → 记录）；解析失败的条目跳过。
  Future<Map<String, VoiceTranslationRecord>> load(String accountKey) async {
    try {
      final preferences = await _preferences;
      final raw = preferences.getString(prefsKey(accountKey));
      if (raw == null || raw.isEmpty) {
        return const <String, VoiceTranslationRecord>{};
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <String, VoiceTranslationRecord>{};
      final records = <String, VoiceTranslationRecord>{};
      for (final value in decoded) {
        final record = VoiceTranslationRecord.fromJson(value);
        if (record == null) continue;
        records.putIfAbsent(record.eventId, () => record);
        if (records.length >= maxEntries) break;
      }
      return records;
    } catch (_) {
      return const <String, VoiceTranslationRecord>{};
    }
  }

  /// 覆盖写入某个账号的译文缓存；按翻译时刻倒序封顶，失败静默（下次进页面再读旧值）。
  Future<void> save(
    String accountKey,
    Iterable<VoiceTranslationRecord> records,
  ) async {
    try {
      final preferences = await _preferences;
      final sorted = <VoiceTranslationRecord>[...records]
        ..sort((a, b) => b.translatedAtMs.compareTo(a.translatedAtMs));
      final capped = sorted.length > maxEntries
          ? sorted.sublist(0, maxEntries)
          : sorted;
      await preferences.setString(
        prefsKey(accountKey),
        jsonEncode(<Object?>[for (final record in capped) record.toJson()]),
      );
    } catch (_) {
      // 本地缓存落盘失败不阻断 UI。
    }
  }
}
