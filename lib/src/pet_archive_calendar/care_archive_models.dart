/// 宠物档案 / 照护日历的唯一照护事项模型。
///
/// 预约、记录、重复系列共用 [CareEntry]：完成预约只把同一条从
/// [CareEntryState.planned] 原地改成 [CareEntryState.completed]；档案只是
/// 「已完成 + 五类健康类型」的筛选视图，日历则是全部待处理 / 已完成事项的视图。
library;

import 'dart:math' as math;

const Object _unset = Object();

/// 照护事项类型。顺序即档案模块的固定顺序：疫苗 → 驱虫 → 就医 → 用药 → 体重，
/// 后面两个（洗护 / 其他）只进日历，不进档案。
enum CareEntryType {
  vaccine('vaccine'),
  deworming('deworming'),
  medical('medical'),
  medication('medication'),
  weight('weight'),
  grooming('grooming'),
  other('other');

  const CareEntryType(this.wireName);

  final String wireName;

  bool get isHealth => index <= CareEntryType.weight.index;

  static CareEntryType? fromWireName(String? value) {
    for (final type in CareEntryType.values) {
      if (type.wireName == value) return type;
    }
    return null;
  }
}

/// 快捷记录里用户自定义的类型（本机保存，最多 4 个）。
final class CareCustomType {
  const CareCustomType({required this.id, required this.name});

  final String id;
  final String name;

  CareCustomType copyWith({String? name}) =>
      CareCustomType(id: id, name: name ?? this.name);
}

/// 照护事项只有三种状态。已取消（包括「跳过本次」）的事项从普通列表与月历中隐藏。
enum CareEntryState {
  planned('planned'),
  completed('completed'),
  cancelled('cancelled');

  const CareEntryState(this.wireName);

  final String wireName;

  static CareEntryState? fromWireName(String? value) {
    for (final state in CareEntryState.values) {
      if (state.wireName == value) return state;
    }
    return null;
  }
}

enum CareDewormingKind {
  internal('internal'),
  external('external'),
  both('both');

  const CareDewormingKind(this.wireName);

  final String wireName;

  static CareDewormingKind? fromWireName(String? value) {
    for (final kind in CareDewormingKind.values) {
      if (kind.wireName == value) return kind;
    }
    return null;
  }
}

enum CareGroomingKind {
  bath('bath'),
  grooming('grooming');

  const CareGroomingKind(this.wireName);

  final String wireName;

  static CareGroomingKind? fromWireName(String? value) {
    for (final kind in CareGroomingKind.values) {
      if (kind.wireName == value) return kind;
    }
    return null;
  }
}

enum CareRecurrenceKind {
  none('none'),
  daily('daily'),
  weekly('weekly'),
  monthly('monthly'),
  yearly('yearly'),
  everyNDays('every_n_days');

  const CareRecurrenceKind(this.wireName);

  final String wireName;

  bool get repeats => this != CareRecurrenceKind.none;

  static CareRecurrenceKind fromWireName(String? value) {
    for (final kind in CareRecurrenceKind.values) {
      if (kind.wireName == value) return kind;
    }
    return CareRecurrenceKind.none;
  }
}

enum CareNeuterStatus {
  unknown('unknown'),
  yes('yes'),
  no('no');

  const CareNeuterStatus(this.wireName);

  final String wireName;

  static CareNeuterStatus fromWireName(String? value) {
    for (final status in CareNeuterStatus.values) {
      if (status.wireName == value) return status;
    }
    return CareNeuterStatus.unknown;
  }
}

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

int localDayKey(DateTime value) =>
    value.year * 10000 + value.month * 100 + value.day;

bool isSameLocalDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

int? normalizeMinuteOfDay(int? value) {
  if (value == null || value < 0 || value >= 24 * 60) return null;
  return value;
}

DateTime normalizeDate(DateTime value) => dateOnly(value);

/// 照护事项的五类健康详情 + 共用补充字段。
///
/// 各字段可为空串（= 未填写）。字段不是「必填校验的所在」：必填规则由表单按类型处理，
/// 数据层允许已保存的旧记录原样读取。
final class CareEntryDetails {
  const CareEntryDetails({
    this.vaccineName = '',
    this.doseNumber = '',
    this.clinic = '',
    this.batchNumber = '',
    this.dewormingKind,
    this.medicineName = '',
    this.dosage = '',
    this.doctor = '',
    this.complaint = '',
    this.diagnosis = '',
    this.prescription = '',
    this.usage = '',
    this.cost,
    this.medicationEndDate,
    this.weightKg,
    this.groomingKind,
    this.customTitle = '',
    this.location = '',
    this.note = '',
    this.photoPath,
  });

  final String vaccineName;
  final String doseNumber;
  final String clinic;
  final String batchNumber;
  final CareDewormingKind? dewormingKind;

  /// 驱虫药名与用药模块的药名共用这一格；由类型决定展示位置。
  final String medicineName;
  final String dosage;
  final String doctor;
  final String complaint;
  final String diagnosis;
  final String prescription;
  final String usage;
  final double? cost;

  /// 用药的结束日期；可以是未来（疗程字段，不是发生日期）。
  final DateTime? medicationEndDate;
  final double? weightKg;
  final CareGroomingKind? groomingKind;
  final String customTitle;

  /// 预约的「地点 / 门店」；完成健康事项时，疫苗 / 就医会用它预填医院。
  final String location;
  final String note;
  final String? photoPath;

  CareEntryDetails copyWith({
    String? vaccineName,
    String? doseNumber,
    String? clinic,
    String? batchNumber,
    Object? dewormingKind = _unset,
    String? medicineName,
    String? dosage,
    String? doctor,
    String? complaint,
    String? diagnosis,
    String? prescription,
    String? usage,
    Object? cost = _unset,
    Object? medicationEndDate = _unset,
    Object? weightKg = _unset,
    Object? groomingKind = _unset,
    String? customTitle,
    String? location,
    String? note,
    Object? photoPath = _unset,
  }) {
    return CareEntryDetails(
      vaccineName: vaccineName ?? this.vaccineName,
      doseNumber: doseNumber ?? this.doseNumber,
      clinic: clinic ?? this.clinic,
      batchNumber: batchNumber ?? this.batchNumber,
      dewormingKind: identical(dewormingKind, _unset)
          ? this.dewormingKind
          : dewormingKind as CareDewormingKind?,
      medicineName: medicineName ?? this.medicineName,
      dosage: dosage ?? this.dosage,
      doctor: doctor ?? this.doctor,
      complaint: complaint ?? this.complaint,
      diagnosis: diagnosis ?? this.diagnosis,
      prescription: prescription ?? this.prescription,
      usage: usage ?? this.usage,
      cost: identical(cost, _unset) ? this.cost : cost as double?,
      medicationEndDate: identical(medicationEndDate, _unset)
          ? this.medicationEndDate
          : medicationEndDate as DateTime?,
      weightKg: identical(weightKg, _unset)
          ? this.weightKg
          : weightKg as double?,
      groomingKind: identical(groomingKind, _unset)
          ? this.groomingKind
          : groomingKind as CareGroomingKind?,
      customTitle: customTitle ?? this.customTitle,
      location: location ?? this.location,
      note: note ?? this.note,
      photoPath: identical(photoPath, _unset)
          ? this.photoPath
          : photoPath as String?,
    );
  }
}

/// 唯一的照护事项：预约（planned）、记录（completed）与取消/跳过的痕迹共用此模型。
final class CareEntry {
  CareEntry({
    required this.id,
    String? petId,
    List<String> petIds = const <String>[],
    required this.type,
    required this.state,
    required this.createdAt,
    required this.updatedAt,
    this.plannedDate,
    this.plannedMinutes,
    this.actualDate,
    this.actualMinutes,
    this.seriesId,
    this.seriesIndex,
    this.details = const CareEntryDetails(),
    this.remindersEnabled = false,
    List<int> reminderMinutesBefore = const <int>[],
    this.completedAt,
    this.cancelledAt,
    this.quickTypeId,
    this.quickTypeLabel,
  }) : petIds = _normaliseCarePetIds(petId, petIds),
       reminderMinutesBefore = List<int>.unmodifiable(
         reminderMinutesBefore.toSet().toList()..sort(),
       );

  final String id;

  /// 这件事关联的宠物；空列表 = 家里的小事，不关联任何宠物。
  ///
  /// 旧数据只有一只宠物，构造时仍可传 [petId]；读取时经 getter 兼容旧逻辑。
  final List<String> petIds;

  /// 旧调用的单宠物入口：取关联中的第一只，没有关联时返回空串。
  String get petId => petIds.isEmpty ? '' : petIds.first;

  final CareEntryType type;
  final CareEntryState state;

  /// 快捷记录所选的类型 id；`null` 表示不是快捷记录。
  ///
  /// 取值约定见 `care_quick_types.dart`：内置项 id、`none`、`date`，或自定义类型 id。
  final String? quickTypeId;

  /// 快捷记录的类型名称快照：自定义类型被删除后仍能显示当时的名称。
  final String? quickTypeLabel;

  /// 原定日期与时间（仅预约必有；从预约完成而来的记录仍保留）。时间空 = 全天。
  final DateTime? plannedDate;
  final int? plannedMinutes;

  /// 实际发生日期与时间（仅已完成记录有）。时间空 = 未填时间。
  final DateTime? actualDate;
  final int? actualMinutes;

  final String? seriesId;
  final int? seriesIndex;
  final CareEntryDetails details;
  final bool remindersEnabled;
  final List<int> reminderMinutesBefore;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? completedAt;
  final DateTime? cancelledAt;

  bool get isPlanned => state == CareEntryState.planned;
  bool get isCompleted => state == CareEntryState.completed;
  bool get isCancelled => state == CareEntryState.cancelled;
  bool get isRecurring => seriesId != null;

  /// 显示在日历那一天上的日期：记录看实际发生日期，预约看原定日期。
  DateTime? get displayDate {
    if (state == CareEntryState.completed) {
      return actualDate ?? plannedDate;
    }
    return plannedDate ?? actualDate;
  }

  int? get displayMinutes {
    if (state == CareEntryState.completed) {
      return actualMinutes;
    }
    return plannedMinutes ?? actualMinutes;
  }

  bool isOnDay(DateTime day) {
    final date = displayDate;
    return date != null && isSameLocalDay(date, day);
  }

  bool isExpiredAt(DateTime now) {
    final date = plannedDate;
    if (state != CareEntryState.planned || date == null) return false;
    return localDayKey(date) < localDayKey(now);
  }

  /// 提醒的基准时间：没填具体时间按当天 09:00 处理。
  DateTime? get reminderBaseAt {
    final date = plannedDate;
    if (date == null) return null;
    final minute = normalizeMinuteOfDay(plannedMinutes) ?? 9 * 60;
    return DateTime(date.year, date.month, date.day, minute ~/ 60, minute % 60);
  }

  /// 「来自 12/25 的预约」只给完成自预约的记录。
  bool get cameFromAppointment =>
      state == CareEntryState.completed && plannedDate != null;

  CareEntry copyWith({
    Object? state,
    List<String>? petIds,
    Object? plannedDate = _unset,
    Object? plannedMinutes = _unset,
    Object? actualDate = _unset,
    Object? actualMinutes = _unset,
    Object? seriesId = _unset,
    Object? seriesIndex = _unset,
    CareEntryDetails? details,
    bool? remindersEnabled,
    List<int>? reminderMinutesBefore,
    Object? completedAt = _unset,
    Object? cancelledAt = _unset,
    DateTime? updatedAt,
    String? quickTypeId,
    String? quickTypeLabel,
  }) {
    return CareEntry(
      id: id,
      petIds: petIds ?? this.petIds,
      type: type,
      state: state is CareEntryState ? state : this.state,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      plannedDate: identical(plannedDate, _unset)
          ? this.plannedDate
          : plannedDate as DateTime?,
      plannedMinutes: identical(plannedMinutes, _unset)
          ? this.plannedMinutes
          : plannedMinutes as int?,
      actualDate: identical(actualDate, _unset)
          ? this.actualDate
          : actualDate as DateTime?,
      actualMinutes: identical(actualMinutes, _unset)
          ? this.actualMinutes
          : actualMinutes as int?,
      seriesId: identical(seriesId, _unset)
          ? this.seriesId
          : seriesId as String?,
      seriesIndex: identical(seriesIndex, _unset)
          ? this.seriesIndex
          : seriesIndex as int?,
      details: details ?? this.details,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      reminderMinutesBefore:
          reminderMinutesBefore ?? this.reminderMinutesBefore,
      completedAt: identical(completedAt, _unset)
          ? this.completedAt
          : completedAt as DateTime?,
      cancelledAt: identical(cancelledAt, _unset)
          ? this.cancelledAt
          : cancelledAt as DateTime?,
      quickTypeId: quickTypeId ?? this.quickTypeId,
      quickTypeLabel: quickTypeLabel ?? this.quickTypeLabel,
    );
  }
}

List<String> _normaliseCarePetIds(String? petId, List<String> petIds) {
  final seen = <String>{};
  final legacy = petId?.trim() ?? '';
  if (legacy.isNotEmpty) seen.add(legacy);
  for (final raw in petIds) {
    final id = raw.trim();
    if (id.isNotEmpty) seen.add(id);
  }
  return List<String>.unmodifiable(seen);
}

/// 重复系列规则。场次以 [seriesId] 串起，每个场次仍是一条普通 [CareEntry]。
final class CareSeries {
  CareSeries({
    required this.id,
    required this.petId,
    required this.type,
    required this.recurrence,
    required this.anchorDate,
    required this.anchorIndex,
    required this.nextIndex,
    required this.createdAt,
    required this.updatedAt,
    this.intervalDays = 1,
    this.endDate,
    this.timeMinutes,
    this.details = const CareEntryDetails(),
    this.remindersEnabled = false,
    List<int> reminderMinutesBefore = const <int>[],
    this.active = true,
    this.endedAtIndex,
  }) : reminderMinutesBefore = List<int>.unmodifiable(
         reminderMinutesBefore.toSet().toList()..sort(),
       );

  final String id;
  final String petId;
  final CareEntryType type;
  final CareRecurrenceKind recurrence;

  /// 「每 N 天」的 N（1–365）；其它重复方式的周期由枚举决定。
  final int intervalDays;

  /// 当前生效的排期锚点。系列编辑会改 [anchorIndex] / [anchorDate]，
  /// 早于锚点的场次保留原日期，晚于等于锚点的未完成场次按新规则重排。
  final DateTime anchorDate;
  final int anchorIndex;

  /// 下一个尚未生成的场次序号（从 0 开始）。跳过 / 删除某一场不会让序号回退。
  final int nextIndex;
  final DateTime? endDate;
  final int? timeMinutes;
  final CareEntryDetails details;
  final bool remindersEnabled;
  final List<int> reminderMinutesBefore;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool active;
  final int? endedAtIndex;

  /// 从锚点开始的第 [index] 场日期。早于锚点的索引不在本函数语义内。
  DateTime dateForIndex(int index) {
    final step = math.max(0, index - anchorIndex);
    final anchor = dateOnly(anchorDate);
    switch (recurrence) {
      case CareRecurrenceKind.none:
        return anchor;
      case CareRecurrenceKind.daily:
        return DateTime(anchor.year, anchor.month, anchor.day + step);
      case CareRecurrenceKind.weekly:
        return DateTime(anchor.year, anchor.month, anchor.day + step * 7);
      case CareRecurrenceKind.everyNDays:
        return DateTime(
          anchor.year,
          anchor.month,
          anchor.day + step * math.max(1, intervalDays),
        );
      case CareRecurrenceKind.monthly:
        final total = anchor.year * 12 + anchor.month - 1 + step;
        final year = total ~/ 12;
        final month = total % 12 + 1;
        return DateTime(
          year,
          month,
          math.min(anchor.day, daysInMonth(year, month)),
        );
      case CareRecurrenceKind.yearly:
        final year = anchor.year + step;
        final month = anchor.month;
        return DateTime(
          year,
          month,
          math.min(anchor.day, daysInMonth(year, month)),
        );
    }
  }

  CareSeries copyWith({
    CareRecurrenceKind? recurrence,
    int? intervalDays,
    Object? endDate = _unset,
    DateTime? anchorDate,
    int? anchorIndex,
    int? nextIndex,
    Object? timeMinutes = _unset,
    CareEntryDetails? details,
    bool? remindersEnabled,
    List<int>? reminderMinutesBefore,
    DateTime? updatedAt,
    bool? active,
    Object? endedAtIndex = _unset,
  }) {
    return CareSeries(
      id: id,
      petId: petId,
      type: type,
      recurrence: recurrence ?? this.recurrence,
      intervalDays: intervalDays ?? this.intervalDays,
      anchorDate: anchorDate ?? this.anchorDate,
      anchorIndex: anchorIndex ?? this.anchorIndex,
      nextIndex: nextIndex ?? this.nextIndex,
      endDate: identical(endDate, _unset) ? this.endDate : endDate as DateTime?,
      timeMinutes: identical(timeMinutes, _unset)
          ? this.timeMinutes
          : timeMinutes as int?,
      details: details ?? this.details,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      reminderMinutesBefore:
          reminderMinutesBefore ?? this.reminderMinutesBefore,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      active: active ?? this.active,
      endedAtIndex: identical(endedAtIndex, _unset)
          ? this.endedAtIndex
          : endedAtIndex as int?,
    );
  }
}

final class PetNeuterInfo {
  const PetNeuterInfo({required this.status, this.date});

  final CareNeuterStatus status;
  final DateTime? date;

  static const unknown = PetNeuterInfo(status: CareNeuterStatus.unknown);

  PetNeuterInfo copyWith({CareNeuterStatus? status, Object? date = _unset}) {
    return PetNeuterInfo(
      status: status ?? this.status,
      date: identical(date, _unset) ? this.date : date as DateTime?,
    );
  }
}

/// 一个账号在本机的全部照护数据（按 petId 分区；存储键再按账号隔离）。
final class CareArchiveData {
  CareArchiveData({
    List<CareEntry> entries = const <CareEntry>[],
    List<CareSeries> series = const <CareSeries>[],
    Map<String, PetNeuterInfo> neuters = const <String, PetNeuterInfo>{},
    List<CareCustomType> customTypes = const <CareCustomType>[],
  }) : entries = List<CareEntry>.unmodifiable(entries),
       series = List<CareSeries>.unmodifiable(series),
       neuters = Map<String, PetNeuterInfo>.unmodifiable(neuters),
       customTypes = List<CareCustomType>.unmodifiable(customTypes);

  static final CareArchiveData empty = CareArchiveData();

  final List<CareEntry> entries;
  final List<CareSeries> series;
  final Map<String, PetNeuterInfo> neuters;
  final List<CareCustomType> customTypes;

  CareEntry? entryById(String id) {
    for (final entry in entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  CareSeries? seriesById(String? id) {
    if (id == null) return null;
    for (final item in series) {
      if (item.id == id) return item;
    }
    return null;
  }

  Iterable<CareEntry> entriesForPet(String petId) =>
      entries.where((entry) => entry.petIds.contains(petId));

  Iterable<CareSeries> seriesForPet(String petId) =>
      series.where((item) => item.petId == petId);

  CareArchiveData copyWith({
    List<CareEntry>? entries,
    List<CareSeries>? series,
    Map<String, PetNeuterInfo>? neuters,
    List<CareCustomType>? customTypes,
  }) {
    return CareArchiveData(
      entries: entries ?? this.entries,
      series: series ?? this.series,
      neuters: neuters ?? this.neuters,
      customTypes: customTypes ?? this.customTypes,
    );
  }
}
