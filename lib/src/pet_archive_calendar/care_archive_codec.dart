import 'care_archive_models.dart';

/// 本机 JSON 编解码：数据模型与 SharedPreferences 之间的唯一格式边界。
///
/// 日期只存本地日历日（yyyy-MM-dd）与分钟数，不存 UTC 时刻：预约是「当地几月几日
/// 几点」的墙上时间，跨时区 / 夏令时后按本地日历重算才符合照护日程的直觉。

Map<String, Object?> careArchiveDataToJson(CareArchiveData data) {
  return <String, Object?>{
    'version': 5,
    'entries': [for (final entry in data.entries) careEntryToJson(entry)],
    'series': [for (final series in data.series) careSeriesToJson(series)],
    'neuters': <String, Object?>{
      for (final item in data.neuters.entries)
        item.key: <String, Object?>{
          'status': item.value.status.wireName,
          if (item.value.date != null) 'date': _encodeDate(item.value.date!),
        },
    },
    'customTypes': <Object?>[
      for (final type in data.customTypes)
        <String, Object?>{'id': type.id, 'name': type.name},
    ],
  };
}

CareArchiveData careArchiveDataFromJson(Object? raw) {
  if (raw is! Map) {
    throw const FormatException('Care archive is not an object.');
  }
  final map = raw.cast<String, Object?>();
  final version = _intValue(map['version']) ?? 1;
  if (version < 1 || version > 5) {
    throw FormatException('Unsupported care archive version: $version');
  }
  final entries = <CareEntry>[];
  final rawEntries = map['entries'];
  if (rawEntries is List) {
    for (final item in rawEntries) {
      final entry = careEntryFromJson(item);
      if (entry != null) entries.add(entry);
    }
  }
  final series = <CareSeries>[];
  final rawSeries = map['series'];
  if (rawSeries is List) {
    for (final item in rawSeries) {
      series.add(careSeriesFromJson(item));
    }
  }
  final neuters = <String, PetNeuterInfo>{};
  final rawNeuters = map['neuters'];
  if (rawNeuters is Map) {
    for (final item in rawNeuters.entries) {
      final value = item.value;
      if (value is! Map) continue;
      final record = value.cast<String, Object?>();
      neuters['${item.key}'] = PetNeuterInfo(
        status: CareNeuterStatus.fromWireName(_stringValue(record['status'])),
        date: _decodeDate(record['date']),
      );
    }
  }
  final customTypes = <CareCustomType>[];
  final rawCustomTypes = map['customTypes'];
  if (rawCustomTypes is List) {
    final seenIds = <String>{};
    for (final item in rawCustomTypes) {
      if (item is! Map) continue;
      final record = item.cast<String, Object?>();
      final id = _stringValue(record['id']).trim();
      final name = _stringValue(record['name']).trim();
      if (id.isEmpty || name.isEmpty || !seenIds.add(id)) continue;
      customTypes.add(CareCustomType(id: id, name: name));
    }
  }
  return CareArchiveData(
    entries: entries,
    series: series,
    neuters: neuters,
    customTypes: customTypes,
  );
}

Map<String, Object?> careEntryToJson(CareEntry entry) {
  return <String, Object?>{
    'id': entry.id,
    'petIds': entry.petIds,
    'type': entry.type.wireName,
    if (entry.quickTypeId != null) 'quickTypeId': entry.quickTypeId,
    if (entry.quickTypeLabel != null) 'quickTypeLabel': entry.quickTypeLabel,
    if (entry.plannedDate != null)
      'plannedDate': _encodeDate(entry.plannedDate!),
    if (entry.plannedMinutes != null) 'plannedMinutes': entry.plannedMinutes,
    if (entry.actualDate != null) 'actualDate': _encodeDate(entry.actualDate!),
    if (entry.actualMinutes != null) 'actualMinutes': entry.actualMinutes,
    if (entry.endMinutes != null) 'endMinutes': entry.endMinutes,
    if (entry.seriesId != null) 'seriesId': entry.seriesId,
    if (entry.seriesIndex != null) 'seriesIndex': entry.seriesIndex,
    'details': careDetailsToJson(entry.details),
    'remindersEnabled': entry.remindersEnabled,
    'reminderMinutesBefore': entry.reminderMinutesBefore,
    'createdAtMs': entry.createdAt.millisecondsSinceEpoch,
    'updatedAtMs': entry.updatedAt.millisecondsSinceEpoch,
    if (entry.completedAt != null)
      'completedAtMs': entry.completedAt!.millisecondsSinceEpoch,
  };
}

CareEntry? careEntryFromJson(Object? raw) {
  if (raw is! Map) throw const FormatException('Care entry is not an object.');
  final map = raw.cast<String, Object?>();
  final id = _stringValue(map['id']).trim();
  final type = CareEntryType.fromWireName(_stringValue(map['type']));
  if (id.isEmpty || type == null) {
    throw const FormatException('Care entry has missing required fields.');
  }
  // 旧版本用 state 区分待处理 / 已完成 / 已取消；新版本不维护状态。
  // 旧数据里被取消（含跳过本次）的事项原本就不展示，读取时直接丢弃。
  if (_stringValue(map['state']) == 'cancelled') return null;
  final petIds = _stringList(map['petIds']);
  final legacyPetId = _stringValue(map['petId']).trim();
  if (petIds.isEmpty && legacyPetId.isNotEmpty) {
    petIds.add(legacyPetId);
  }
  final created = _intValue(map['createdAtMs']) ?? 0;
  final updated = _intValue(map['updatedAtMs']) ?? created;
  final reminderMinutes = _intList(map['reminderMinutesBefore']);
  return CareEntry(
    id: id,
    petIds: petIds,
    type: type,
    plannedDate: _decodeDate(map['plannedDate']),
    plannedMinutes: normalizeMinuteOfDay(_intValue(map['plannedMinutes'])),
    actualDate: _decodeDate(map['actualDate']),
    actualMinutes: normalizeMinuteOfDay(_intValue(map['actualMinutes'])),
    endMinutes: normalizeMinuteOfDay(_intValue(map['endMinutes'])),
    seriesId: _nullableString(map['seriesId']),
    seriesIndex: _intValue(map['seriesIndex']),
    details: careDetailsFromJson(map['details']),
    remindersEnabled: map['remindersEnabled'] == true,
    reminderMinutesBefore: [
      for (final item in reminderMinutes)
        if (item >= 0) item,
    ],
    createdAt: DateTime.fromMillisecondsSinceEpoch(created),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(updated),
    completedAt: _decodeTimestamp(map['completedAtMs']),
    quickTypeId: _nullableString(map['quickTypeId']),
    quickTypeLabel: _nullableString(map['quickTypeLabel']),
  );
}

Map<String, Object?> careSeriesToJson(CareSeries series) {
  return <String, Object?>{
    'id': series.id,
    'petIds': series.petIds,
    'type': series.type.wireName,
    'recurrence': series.recurrence.wireName,
    'intervalDays': series.intervalDays,
    'anchorDate': _encodeDate(series.anchorDate),
    'anchorIndex': series.anchorIndex,
    'nextIndex': series.nextIndex,
    if (series.endDate != null) 'endDate': _encodeDate(series.endDate!),
    if (series.timeMinutes != null) 'timeMinutes': series.timeMinutes,
    if (series.endMinutes != null) 'endMinutes': series.endMinutes,
    'details': careDetailsToJson(series.details),
    'remindersEnabled': series.remindersEnabled,
    'reminderMinutesBefore': series.reminderMinutesBefore,
    'createdAtMs': series.createdAt.millisecondsSinceEpoch,
    'updatedAtMs': series.updatedAt.millisecondsSinceEpoch,
    'active': series.active,
    if (series.endedAtIndex != null) 'endedAtIndex': series.endedAtIndex,
  };
}

CareSeries careSeriesFromJson(Object? raw) {
  if (raw is! Map) throw const FormatException('Care series is not an object.');
  final map = raw.cast<String, Object?>();
  final id = _stringValue(map['id']).trim();
  final type = CareEntryType.fromWireName(_stringValue(map['type']));
  final anchorDate = _decodeDate(map['anchorDate']);
  if (id.isEmpty || type == null || anchorDate == null) {
    throw const FormatException('Care series has missing required fields.');
  }
  final petIds = _stringList(map['petIds']);
  final legacyPetId = _stringValue(map['petId']).trim();
  if (petIds.isEmpty && legacyPetId.isNotEmpty) petIds.add(legacyPetId);
  final created = _intValue(map['createdAtMs']) ?? 0;
  final updated = _intValue(map['updatedAtMs']) ?? created;
  return CareSeries(
    id: id,
    petIds: petIds,
    type: type,
    recurrence: CareRecurrenceKind.fromWireName(
      _stringValue(map['recurrence']),
    ),
    intervalDays: (_intValue(map['intervalDays']) ?? 1).clamp(1, 365),
    anchorDate: anchorDate,
    anchorIndex: _intValue(map['anchorIndex']) ?? 0,
    nextIndex: _intValue(map['nextIndex']) ?? 0,
    endDate: _decodeDate(map['endDate']),
    timeMinutes: normalizeMinuteOfDay(_intValue(map['timeMinutes'])),
    endMinutes: normalizeMinuteOfDay(_intValue(map['endMinutes'])),
    details: careDetailsFromJson(map['details']),
    remindersEnabled: map['remindersEnabled'] == true,
    reminderMinutesBefore: _intList(map['reminderMinutesBefore']),
    createdAt: DateTime.fromMillisecondsSinceEpoch(created),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(updated),
    active: map['active'] != false,
    endedAtIndex: _intValue(map['endedAtIndex']),
  );
}

Map<String, Object?> careDetailsToJson(CareEntryDetails details) {
  return <String, Object?>{
    if (details.vaccineName.isNotEmpty) 'vaccineName': details.vaccineName,
    if (details.doseNumber.isNotEmpty) 'doseNumber': details.doseNumber,
    if (details.clinic.isNotEmpty) 'clinic': details.clinic,
    if (details.batchNumber.isNotEmpty) 'batchNumber': details.batchNumber,
    if (details.dewormingKind != null)
      'dewormingKind': details.dewormingKind!.wireName,
    if (details.medicineName.isNotEmpty) 'medicineName': details.medicineName,
    if (details.dosage.isNotEmpty) 'dosage': details.dosage,
    if (details.doctor.isNotEmpty) 'doctor': details.doctor,
    if (details.complaint.isNotEmpty) 'complaint': details.complaint,
    if (details.diagnosis.isNotEmpty) 'diagnosis': details.diagnosis,
    if (details.prescription.isNotEmpty) 'prescription': details.prescription,
    if (details.usage.isNotEmpty) 'usage': details.usage,
    if (details.cost != null) 'cost': details.cost,
    if (details.medicationEndDate != null)
      'medicationEndDate': _encodeDate(details.medicationEndDate!),
    if (details.weightKg != null) 'weightKg': details.weightKg,
    if (details.groomingKind != null)
      'groomingKind': details.groomingKind!.wireName,
    if (details.customTitle.isNotEmpty) 'customTitle': details.customTitle,
    if (details.location.isNotEmpty) 'location': details.location,
    if (details.note.isNotEmpty) 'note': details.note,
    if (details.photoPaths.isNotEmpty) ...<String, Object?>{
      'photoPaths': details.photoPaths,
      // 旧版本只认单图字段；保留首张，便于回退版本继续看到照片。
      'photoPath': details.photoPaths.first,
    },
  };
}

CareEntryDetails careDetailsFromJson(Object? raw) {
  if (raw is! Map) return const CareEntryDetails();
  final map = raw.cast<String, Object?>();
  final legacyPhotoPath = _nullableString(map['photoPath']);
  final photoPaths = _stringList(map['photoPaths']);
  if (photoPaths.isEmpty && legacyPhotoPath != null) {
    photoPaths.add(legacyPhotoPath);
  }
  return CareEntryDetails(
    vaccineName: _stringValue(map['vaccineName']),
    doseNumber: _stringValue(map['doseNumber']),
    clinic: _stringValue(map['clinic']),
    batchNumber: _stringValue(map['batchNumber']),
    dewormingKind: CareDewormingKind.fromWireName(
      _stringValue(map['dewormingKind']),
    ),
    medicineName: _stringValue(map['medicineName']),
    dosage: _stringValue(map['dosage']),
    doctor: _stringValue(map['doctor']),
    complaint: _stringValue(map['complaint']),
    diagnosis: _stringValue(map['diagnosis']),
    prescription: _stringValue(map['prescription']),
    usage: _stringValue(map['usage']),
    cost: _doubleValue(map['cost']),
    medicationEndDate: _decodeDate(map['medicationEndDate']),
    weightKg: _doubleValue(map['weightKg']),
    groomingKind: CareGroomingKind.fromWireName(
      _stringValue(map['groomingKind']),
    ),
    customTitle: _stringValue(map['customTitle']),
    location: _stringValue(map['location']),
    note: _stringValue(map['note']),
    photoPaths: List<String>.unmodifiable(photoPaths),
  );
}

String _encodeDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

DateTime? _decodeDate(Object? value) {
  if (value is! String) return null;
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value.trim());
  if (match == null) return null;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  if (month < 1 || month > 12 || day < 1 || day > daysInMonth(year, month)) {
    return null;
  }
  return DateTime(year, month, day);
}

DateTime? _decodeTimestamp(Object? value) {
  final millis = _intValue(value);
  if (millis == null || millis <= 0) return null;
  return DateTime.fromMillisecondsSinceEpoch(millis);
}

String _stringValue(Object? value) => value is String ? value : '';

String? _nullableString(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

int? _intValue(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

double? _doubleValue(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

List<int> _intList(Object? value) {
  if (value is! List) return const <int>[];
  return <int>[
    for (final item in value)
      if (_intValue(item) case final int number) number,
  ];
}

List<String> _stringList(Object? value) {
  if (value is! List) return <String>[];
  final seen = <String>{};
  for (final item in value) {
    final text = _stringValue(item).trim();
    if (text.isNotEmpty) seen.add(text);
  }
  return seen.toList();
}
