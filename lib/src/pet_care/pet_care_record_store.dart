import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'pet_care_models.dart';

abstract interface class PetCareRecordStore {
  Future<List<PetCareRecord>> load(String petId);

  Future<void> save(PetCareRecord record);
}

final class SharedPreferencesPetCareRecordStore implements PetCareRecordStore {
  const SharedPreferencesPetCareRecordStore(this._preferences);

  final Future<SharedPreferences> _preferences;

  static String _key(String petId, PetCareKind kind) =>
      'pet_care_record.${Uri.encodeComponent(petId)}.${kind.name}';

  @override
  Future<List<PetCareRecord>> load(String petId) async {
    final preferences = await _preferences;
    final records = <PetCareRecord>[];
    for (final kind in PetCareKind.values) {
      final raw = preferences.getString(_key(petId, kind));
      if (raw == null) continue;
      records.addAll(_parse(petId, kind, raw));
    }
    return List<PetCareRecord>.unmodifiable(records);
  }

  @override
  Future<void> save(PetCareRecord record) async {
    final preferences = await _preferences;
    final key = _key(record.petId, record.kind);
    final raw = preferences.getString(key);
    final records = raw == null
        ? <PetCareRecord>[]
        : List<PetCareRecord>.of(_parse(record.petId, record.kind, raw));
    records
      ..removeWhere(
        (item) => item.occurredAtUtc.isAtSameMomentAs(record.occurredAtUtc),
      )
      ..add(record)
      ..sort((a, b) => b.occurredAtUtc.compareTo(a.occurredAtUtc));
    await preferences.setString(
      key,
      jsonEncode(<String, Object?>{
        'v': 3,
        'records': records.map(_encode).toList(growable: false),
      }),
    );
  }

  /// 解析某个护理项的本机记录。
  ///
  /// 兼容三代格式：
  /// - v3（当前）：`{"v":3,"records":[{source,at,store,rating,note},…]}`；
  /// - v2（历史）：`{"v":2,"source":…,"at":…,"store":…,"rating":…,"note":…}`；
  /// - v1（历史）：`"<source>|<milliseconds>"`，只有来源与时间。
  ///
  /// 老记录照常读出，不会因为升级而丢失「上次护理」时间。
  static List<PetCareRecord> _parse(
    String petId,
    PetCareKind kind,
    String raw,
  ) {
    if (raw.startsWith('{')) {
      final Object? decoded;
      try {
        decoded = jsonDecode(raw);
      } on FormatException {
        return const <PetCareRecord>[];
      }
      if (decoded is! Map) return const <PetCareRecord>[];
      final json = Map<String, Object?>.from(decoded);
      final versionedRecords = json['records'];
      if (versionedRecords is List) {
        final records = <PetCareRecord>[];
        for (final item in versionedRecords) {
          if (item is! Map) continue;
          final record = _decodeRecord(
            petId,
            kind,
            Map<String, Object?>.from(item),
          );
          if (record != null) records.add(record);
        }
        return List<PetCareRecord>.unmodifiable(records);
      }
      final legacy = _decodeRecord(petId, kind, json);
      return legacy == null
          ? const <PetCareRecord>[]
          : List<PetCareRecord>.unmodifiable([legacy]);
    }
    final separator = raw.indexOf('|');
    if (separator <= 0) return const <PetCareRecord>[];
    final sourceName = raw.substring(0, separator);
    final milliseconds = int.tryParse(raw.substring(separator + 1));
    if (milliseconds == null) return const <PetCareRecord>[];
    final source = PetCareRecordSource.values.where(
      (value) => value.name == sourceName,
    );
    if (source.isEmpty) return const <PetCareRecord>[];
    return List<PetCareRecord>.unmodifiable([
      PetCareRecord(
        petId: petId,
        kind: kind,
        occurredAtUtc: DateTime.fromMillisecondsSinceEpoch(
          milliseconds,
          isUtc: true,
        ),
        source: source.first,
      ),
    ]);
  }

  static PetCareRecord? _decodeRecord(
    String petId,
    PetCareKind kind,
    Map<String, Object?> json,
  ) {
    final source = PetCareRecordSource.values
        .asNameMap()[json['source']?.toString() ?? ''];
    final milliseconds = (json['at'] as num?)?.toInt();
    if (source == null || milliseconds == null) return null;
    return PetCareRecord(
      petId: petId,
      kind: kind,
      occurredAtUtc: DateTime.fromMillisecondsSinceEpoch(
        milliseconds,
        isUtc: true,
      ),
      source: source,
      storeName: json['store']?.toString() ?? '',
      rating: (json['rating'] as num?)?.toInt(),
      note: json['note']?.toString() ?? '',
    );
  }

  static Map<String, Object?> _encode(PetCareRecord record) {
    return <String, Object?>{
      'source': record.source.name,
      'at': record.occurredAtUtc.millisecondsSinceEpoch,
      if (record.storeName.isNotEmpty) 'store': record.storeName,
      if (record.rating != null) 'rating': record.rating,
      if (record.note.isNotEmpty) 'note': record.note,
    };
  }
}
