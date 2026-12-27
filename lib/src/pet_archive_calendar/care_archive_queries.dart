import 'care_archive_models.dart';

enum CareCalendarFilter { all, plans, records }

int _recordOrder(CareEntry a, CareEntry b) {
  final aDate = a.actualDate ?? a.plannedDate;
  final bDate = b.actualDate ?? b.plannedDate;
  if (aDate == null && bDate == null) return 0;
  if (aDate == null) return 1;
  if (bDate == null) return -1;
  final byDate = bDate.compareTo(aDate);
  if (byDate != 0) return byDate;
  final aRecorded = a.completedAt ?? a.createdAt;
  final bRecorded = b.completedAt ?? b.createdAt;
  final byRecorded = bRecorded.compareTo(aRecorded);
  if (byRecorded != 0) return byRecorded;
  return b.id.compareTo(a.id);
}

/// 已完成记录（按日期倒序；同一天最新录入在前）。
List<CareEntry> completedHealthEntries(
  Iterable<CareEntry> entries, {
  required String petId,
  required CareEntryType type,
}) {
  final result = <CareEntry>[
    for (final entry in entries)
      if (entry.petIds.contains(petId) &&
          entry.type == type &&
          entry.state == CareEntryState.completed)
        entry,
  ];
  result.sort(_recordOrder);
  return List<CareEntry>.unmodifiable(result);
}

/// 日历 / 档案共用的全部已完成健康记录（五个模块的集合）。
List<CareEntry> completedHealthEntriesForPet(
  Iterable<CareEntry> entries,
  String petId,
) {
  final result = <CareEntry>[
    for (final entry in entries)
      if (entry.petIds.contains(petId) &&
          entry.type.isHealth &&
          entry.state == CareEntryState.completed)
        entry,
  ];
  result.sort(_recordOrder);
  return List<CareEntry>.unmodifiable(result);
}

CareEntry? latestCompletedHealthEntry(
  Iterable<CareEntry> entries, {
  required String petId,
  required CareEntryType type,
}) {
  final list = completedHealthEntries(entries, petId: petId, type: type);
  return list.isEmpty ? null : list.first;
}

/// 体重模块的全部已完成记录，按测量日期升序（折线图用）。
List<CareEntry> weightEntriesAscending(
  Iterable<CareEntry> entries,
  String petId,
) {
  final descending = completedHealthEntries(
    entries,
    petId: petId,
    type: CareEntryType.weight,
  ).where((entry) => entry.details.weightKg != null).toList();
  // 与 latestWeightEntry / 模块卡共用 _recordOrder 的测量日、录入时间口径，
  // 图表与列表只做同一份记录的反向。
  return List<CareEntry>.unmodifiable(descending.reversed);
}

CareEntry? latestWeightEntry(Iterable<CareEntry> entries, String petId) {
  final list = completedHealthEntries(
    entries,
    petId: petId,
    type: CareEntryType.weight,
  ).where((entry) => entry.details.weightKg != null).toList();
  return list.isEmpty ? null : list.first;
}

int _daySort(CareEntry a, CareEntry b) {
  final aTime = a.displayMinutes;
  final bTime = b.displayMinutes;
  if (aTime == null && bTime != null) return -1;
  if (aTime != null && bTime == null) return 1;
  if (aTime != null && bTime != null) {
    final byTime = aTime.compareTo(bTime);
    if (byTime != 0) return byTime;
  }
  final byCreated = a.createdAt.compareTo(b.createdAt);
  if (byCreated != 0) return byCreated;
  return a.id.compareTo(b.id);
}

List<CareEntry> entriesOnDay(
  Iterable<CareEntry> entries, {
  String? petId,
  required DateTime day,
  CareCalendarFilter filter = CareCalendarFilter.all,
}) {
  final result = <CareEntry>[
    for (final entry in entries)
      if (_matchesPet(entry, petId) &&
          entry.state != CareEntryState.cancelled &&
          entry.isOnDay(day) &&
          switch (filter) {
            CareCalendarFilter.all => true,
            CareCalendarFilter.plans => entry.state == CareEntryState.planned,
            CareCalendarFilter.records =>
              entry.state == CareEntryState.completed,
          })
        entry,
  ]..sort(_daySort);
  return List<CareEntry>.unmodifiable(result);
}

List<CareEntry> entriesInMonth(
  Iterable<CareEntry> entries, {
  String? petId,
  required int year,
  required int month,
}) {
  final result = <CareEntry>[
    for (final entry in entries)
      if (_matchesPet(entry, petId) &&
          entry.state != CareEntryState.cancelled &&
          entry.displayDate != null &&
          entry.displayDate!.year == year &&
          entry.displayDate!.month == month)
        entry,
  ]..sort(_daySort);
  return List<CareEntry>.unmodifiable(result);
}

/// 月历某天是否分别有待处理预约 / 已完成记录（已取消不参与）。
({bool planned, bool completed}) calendarDayMarks(
  Iterable<CareEntry> entries, {
  String? petId,
  required DateTime day,
}) {
  var planned = false;
  var completed = false;
  for (final entry in entries) {
    if (!_matchesPet(entry, petId) ||
        entry.state == CareEntryState.cancelled ||
        !entry.isOnDay(day)) {
      continue;
    }
    if (entry.state == CareEntryState.planned) {
      planned = true;
    } else if (entry.state == CareEntryState.completed) {
      completed = true;
    }
  }
  return (planned: planned, completed: completed);
}

CareEntry? nextPlannedForType(
  Iterable<CareEntry> entries, {
  required String petId,
  required CareEntryType type,
  required DateTime today,
}) {
  final result = <CareEntry>[
    for (final entry in entries)
      if (entry.petIds.contains(petId) &&
          entry.type == type &&
          entry.state == CareEntryState.planned &&
          !entry.isExpiredAt(today))
        entry,
  ]..sort(_plannedSort);
  return result.isEmpty ? null : result.first;
}

/// 「接下来」：最近 3 条未完成、未过期的预约。
List<CareEntry> upcomingAppointments(
  Iterable<CareEntry> entries, {
  required String petId,
  required DateTime today,
  int limit = 3,
}) {
  final result = <CareEntry>[
    for (final entry in entries)
      if (entry.petIds.contains(petId) &&
          entry.state == CareEntryState.planned &&
          !entry.isExpiredAt(today))
        entry,
  ]..sort(_plannedSort);
  return List<CareEntry>.unmodifiable(result.take(limit));
}

int _plannedSort(CareEntry a, CareEntry b) {
  final aDate = a.plannedDate;
  final bDate = b.plannedDate;
  if (aDate == null && bDate == null) return a.id.compareTo(b.id);
  if (aDate == null) return 1;
  if (bDate == null) return -1;
  final byDate = aDate.compareTo(bDate);
  if (byDate != 0) return byDate;
  final aTime = a.plannedMinutes;
  final bTime = b.plannedMinutes;
  if (aTime == null && bTime != null) return -1;
  if (aTime != null && bTime == null) return 1;
  if (aTime != null && bTime != null) {
    final byTime = aTime.compareTo(bTime);
    if (byTime != 0) return byTime;
  }
  return a.createdAt.compareTo(b.createdAt);
}

bool hasActiveReminders(
  Iterable<CareEntry> entries,
  String? petId, {
  DateTime? now,
}) {
  final current = now ?? DateTime.now();
  for (final entry in entries) {
    if (_matchesPet(entry, petId) &&
        entry.state == CareEntryState.planned &&
        entry.remindersEnabled &&
        entry.reminderMinutesBefore.isNotEmpty) {
      final base = entry.reminderBaseAt;
      if (base != null &&
          entry.reminderMinutesBefore.any(
            (minutes) =>
                base.subtract(Duration(minutes: minutes)).isAfter(current),
          )) {
        return true;
      }
    }
  }
  return false;
}

bool _matchesPet(CareEntry entry, String? petId) =>
    petId == null || entry.petIds.contains(petId);

bool hasUnfinishedSeriesEntries(Iterable<CareEntry> entries, String seriesId) {
  for (final entry in entries) {
    if (entry.seriesId == seriesId && entry.state == CareEntryState.planned) {
      return true;
    }
  }
  return false;
}
