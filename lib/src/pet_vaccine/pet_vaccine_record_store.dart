import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'pet_vaccine_models.dart';

/// 疫苗本的持久化接口（按宠物分档）。
///
/// 只存「哪一支、哪一天」，不存医院、批号与照片——用户口径 2026-10-28 要的是
/// 「接种过的可以记录」，不是完整病历；医院信息在护理记录 / 档案提醒里有自己的位置。
abstract interface class PetVaccineRecordStore {
  Future<List<PetVaccineRecord>> load(String petId);

  /// 写入一条；同一支疫苗同一天重复提交按同一次处理（不会堆出两条）。
  Future<void> save(PetVaccineRecord record);

  Future<void> remove(PetVaccineRecord record);
}

/// 本机实现（SharedPreferences）。
///
/// 为什么是本机：服务端护理记录契约（`codex/api/service_gateway_api.md` 8.29）的
/// `kind` 只有洗澡 / 梳毛 / 耳部 / 口腔 / 指甲 / 驱虫六个枚举值，疫苗没有位置；
/// 在服务端补字段之前，先按「一只宠物一份疫苗本、跟着设备走」落本地，不发明接口。
final class SharedPreferencesPetVaccineRecordStore
    implements PetVaccineRecordStore {
  const SharedPreferencesPetVaccineRecordStore(this._preferences);

  final Future<SharedPreferences> _preferences;

  static String _key(String petId) =>
      'pet_vaccine_records.${Uri.encodeComponent(petId)}';

  @override
  Future<List<PetVaccineRecord>> load(String petId) async {
    if (petId.isEmpty) return const <PetVaccineRecord>[];
    final preferences = await _preferences;
    final raw = preferences.getString(_key(petId));
    if (raw == null) return const <PetVaccineRecord>[];
    return _parse(petId, raw);
  }

  @override
  Future<void> save(PetVaccineRecord record) async {
    if (record.petId.isEmpty) return;
    final preferences = await _preferences;
    final records = List<PetVaccineRecord>.of(await load(record.petId))
      ..removeWhere(record.isSameDose)
      ..add(record)
      ..sort(_newestFirst);
    await preferences.setString(_key(record.petId), _encode(records));
  }

  @override
  Future<void> remove(PetVaccineRecord record) async {
    if (record.petId.isEmpty) return;
    final preferences = await _preferences;
    final records = List<PetVaccineRecord>.of(await load(record.petId))
      ..removeWhere(record.isSameDose)
      ..sort(_newestFirst);
    await preferences.setString(_key(record.petId), _encode(records));
  }

  static int _newestFirst(PetVaccineRecord a, PetVaccineRecord b) =>
      b.givenAtUtc.compareTo(a.givenAtUtc);

  /// 解析一只宠物的疫苗本。
  ///
  /// 版本号只为以后扩容留位：当前只有 v1（`{"v":1,"records":[{"key":…,"at":…}]}`），
  /// 认不出的条目单条跳过，不因为一条脏数据丢掉整本记录。
  static List<PetVaccineRecord> _parse(String petId, String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return const <PetVaccineRecord>[];
    }
    if (decoded is! Map) return const <PetVaccineRecord>[];
    final list = Map<String, Object?>.from(decoded)['records'];
    if (list is! List) return const <PetVaccineRecord>[];
    final records = <PetVaccineRecord>[];
    for (final item in list) {
      if (item is! Map) continue;
      final record = PetVaccineRecord.fromJson(
        petId,
        Map<String, Object?>.from(item),
      );
      if (record != null) records.add(record);
    }
    records.sort(_newestFirst);
    return List<PetVaccineRecord>.unmodifiable(records);
  }

  static String _encode(List<PetVaccineRecord> records) =>
      jsonEncode(<String, Object?>{
        'v': 1,
        'records': <Map<String, Object?>>[
          for (final record in records) record.toJson(),
        ],
      });
}
