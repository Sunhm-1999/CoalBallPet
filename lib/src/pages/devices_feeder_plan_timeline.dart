// 带摄像头喂食器「今日吃播」时间轴上的喂食计划行。
//
// 计划本身来自 `/devices/schedules`（[DeviceSchedule]），执行事实来自
// `/devices/items/{license}/feeding_records`（[FeedingRecord]）。执行表口径的
// 记录带 `planId` / `planName`，按 ID / 唯一名称精确归并；时序口径的计划记录
// 没有这些字段，按计划时刻就近归并（容差见 [_recordTimeMatchToleranceMinutes]）。
//
// 这里只做纯数据推导，不发起请求、不依赖 `BuildContext`；时间轴渲染仍在
// `devices_page_layers.dart` 的 `DeviceMessagesSection` 内完成。

import '../device/device_control_models.dart';
import '../device/device_messages.dart';
import '../device/feeding_record_models.dart';

/// 计划时刻刚过时，给设备执行记录留的回填窗口。
///
/// 计划在 10:00 触发、记录 10:01 才落库是正常时序；没有这个窗口时，页面会在
/// 10:00:30 先把计划误标成「未执行」，等记录回来再跳成「已出粮」。
const _pendingGrace = Duration(minutes: 5);

/// 时间轴里的一条喂食计划行。
final class FeederPlanTimelineEntry {
  const FeederPlanTimelineEntry({
    required this.scheduleId,
    required this.name,
    required this.minuteOfDay,
    required this.plannedPortions,
    required this.state,
    this.executedAt,
    this.executedPortions,
    this.binPortions = const <FeedingPlanBinPortion>[],
    this.reasonCode = '',
  });

  final String scheduleId;
  final String name;
  final int minuteOfDay;
  final int plannedPortions;
  final FeedingPlanExecutionState state;

  /// 判定 / 执行时刻（UTC）；没有执行记录时为 null。
  final DateTime? executedAt;

  /// 实际出粮份数（只统计真正出粮的记录）；没有出粮时为 null。
  final int? executedPortions;

  /// 按仓聚合后的出粮份数（如 `01仓 ×1`）。
  final List<FeedingPlanBinPortion> binPortions;

  /// 跳过 / 失败原因机器码，交给 `DeviceMessageCatalog` 翻译。
  final String reasonCode;

  String get clock => scheduleClockLabel(minuteOfDay);
}

/// 计划记录与计划时刻的最大偏差。
///
/// 时序口径的计划记录**没有 `planId` / `planName` / 份数**（见
/// `codex/api/service_gateway_api.md` 8.25.2），只能按发生时刻就近归到某一条
/// 计划上；执行表口径的记录带 `planId` / `planName` 时优先按 ID / 名称精确归并。
const _recordTimeMatchToleranceMinutes = 60;

/// 把今日启用的喂食计划与当日喂食记录合并成时间轴行。
///
/// 只返回**今天生效**的计划（`enabled` 且 `weekdays` 含今天）；停用的计划不进
/// 时间轴，避免把「已关闭」误读成「今天该出粮但没出」。
List<FeederPlanTimelineEntry> buildFeederPlanTimelineEntries({
  required List<DeviceSchedule> schedules,
  required List<FeedingRecord> records,
  required bool recordsReady,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final todaySchedules = schedules
      .where(
        (schedule) =>
            schedule.kind == DeviceScheduleKind.feeding &&
            schedule.enabled &&
            schedule.weekdays.contains(now.weekday),
      )
      .toList(growable: false);
  if (todaySchedules.isEmpty) {
    return const <FeederPlanTimelineEntry>[];
  }

  final planRecords = records
      .where(
        (record) =>
            record.kind == FeedingRecordKind.plan &&
            _sameLocalDay(
              (record.scheduledAt ?? record.occurredAt).toLocal(),
              today,
            ),
      )
      .toList(growable: false);

  final recordsBySchedule = <DeviceSchedule, List<FeedingRecord>>{
    for (final schedule in todaySchedules) schedule: <FeedingRecord>[],
  };
  for (final record in planRecords) {
    final target = _scheduleOfRecord(record: record, schedules: todaySchedules);
    if (target == null) continue;
    recordsBySchedule[target]!.add(record);
  }

  final entries = <FeederPlanTimelineEntry>[
    for (final schedule in todaySchedules)
      _entryOfSchedule(
        schedule: schedule,
        matches: recordsBySchedule[schedule]!,
        recordsReady: recordsReady,
        now: now,
        today: today,
      ),
  ];
  entries.sort((a, b) {
    final byClock = b.minuteOfDay.compareTo(a.minuteOfDay);
    if (byClock != 0) return byClock;
    return a.scheduleId.compareTo(b.scheduleId);
  });
  return List<FeederPlanTimelineEntry>.unmodifiable(entries);
}

/// 计划行的正文：计划份数 + 执行结论 / 执行时刻 / 仓明细。
///
/// 状态徽标由调用方单独渲染，这里不再重复状态名；正文重点回答「执行了没有、
/// 什么时候执行的、出了多少」。
String feederPlanTimelineDetail(
  FeederPlanTimelineEntry entry,
  DeviceMessageCatalog messages,
) {
  final parts = <String>[
    messages.feederPlanTimelinePortions(entry.plannedPortions),
    ...(switch (entry.state) {
      FeedingPlanExecutionState.pending => <String>[
        messages.feederPlanTimelinePendingHint,
      ],
      FeedingPlanExecutionState.missed => <String>[
        messages.feederPlanTimelineMissedHint,
      ],
      FeedingPlanExecutionState.syncing => <String>[
        messages.feederPlanTimelineSyncingHint,
      ],
      FeedingPlanExecutionState.dispensed => _dispensedParts(entry, messages),
      FeedingPlanExecutionState.skipped => _stoppedParts(
        entry,
        messages,
        skipped: true,
      ),
      FeedingPlanExecutionState.failed => _stoppedParts(
        entry,
        messages,
        skipped: false,
      ),
      FeedingPlanExecutionState.unknown => _unknownParts(entry, messages),
    }),
  ];
  return parts.join(' · ');
}

List<String> _dispensedParts(
  FeederPlanTimelineEntry entry,
  DeviceMessageCatalog messages,
) {
  final parts = <String>[];
  final executedAt = entry.executedAt;
  if (executedAt != null) {
    parts.add(messages.feederPlanTimelineDispensedAt(executedAt));
  }
  final executedPortions = entry.executedPortions;
  if (executedPortions != null && executedPortions != entry.plannedPortions) {
    parts.add(messages.feederPlanTimelineActualPortions(executedPortions));
  }
  final bins = messages.feederPlanTimelineBins(entry.binPortions);
  if (bins.isNotEmpty) parts.add(bins);
  return parts;
}

List<String> _stoppedParts(
  FeederPlanTimelineEntry entry,
  DeviceMessageCatalog messages, {
  required bool skipped,
}) {
  final parts = <String>[];
  final executedAt = entry.executedAt;
  if (executedAt != null) {
    parts.add(
      skipped
          ? messages.feederPlanTimelineSkippedAt(executedAt)
          : messages.feederPlanTimelineFailedAt(executedAt),
    );
  }
  final reason = messages.feedingRecordSkipReason(entry.reasonCode);
  if (reason.isNotEmpty) parts.add(reason);
  return parts;
}

List<String> _unknownParts(
  FeederPlanTimelineEntry entry,
  DeviceMessageCatalog messages,
) {
  final parts = <String>[];
  final executedAt = entry.executedAt;
  if (executedAt != null) {
    parts.add(messages.feederPlanTimelineUnknownAt(executedAt));
  }
  final reason = messages.feedingRecordSkipReason(entry.reasonCode);
  if (reason.isNotEmpty) parts.add(reason);
  return parts;
}

/// 把一条计划记录归到某条今日计划上；归不上时返回 null（不硬塞给别的计划）。
///
/// 优先级：`planId` 精确 > `planName` 唯一 > `planName` 同名多条时按时刻就近 >
/// 完全没有计划元数据时按时刻就近（时序口径）。有 `planId` 却不在今日计划里
/// 的记录（智能喂食 / 已删除计划）直接忽略。
DeviceSchedule? _scheduleOfRecord({
  required FeedingRecord record,
  required List<DeviceSchedule> schedules,
}) {
  final planId = record.planId.trim();
  if (planId.isNotEmpty) {
    for (final schedule in schedules) {
      if (schedule.scheduleId.trim() == planId) return schedule;
    }
    return null;
  }

  final planName = record.planName.trim();
  if (planName.isNotEmpty) {
    final named = schedules
        .where((schedule) => schedule.name.trim() == planName)
        .toList(growable: false);
    if (named.length == 1) return named.single;
    if (named.isEmpty) return null;
    return _nearestSchedule(named, _recordMinuteOfDay(record));
  }

  return _nearestSchedule(schedules, _recordMinuteOfDay(record));
}

DeviceSchedule? _nearestSchedule(
  List<DeviceSchedule> schedules,
  int minuteOfDay,
) {
  DeviceSchedule? nearest;
  var nearestDiff = _recordTimeMatchToleranceMinutes + 1;
  for (final schedule in schedules) {
    final diff = (schedule.minuteOfDay - minuteOfDay).abs();
    if (diff > _recordTimeMatchToleranceMinutes) continue;
    if (diff < nearestDiff) {
      nearestDiff = diff;
      nearest = schedule;
    }
  }
  return nearest;
}

int _recordMinuteOfDay(FeedingRecord record) {
  // 执行表口径的记录带计划时刻；时序口径没有，就用实际发生时刻。
  final local = (record.scheduledAt ?? record.occurredAt).toLocal();
  return local.hour * 60 + local.minute;
}

FeederPlanTimelineEntry _entryOfSchedule({
  required DeviceSchedule schedule,
  required List<FeedingRecord> matches,
  required bool recordsReady,
  required DateTime now,
  required DateTime today,
}) {
  final rawPortions = schedule.portionCount ?? DeviceCommandType.minQuantity;
  final plannedPortions = rawPortions < 1 ? 1 : rawPortions;
  final scheduledAt = DateTime(
    today.year,
    today.month,
    today.day,
    schedule.minuteOfDay ~/ 60,
    schedule.minuteOfDay % 60,
  );

  if (!recordsReady) {
    return _entry(schedule, plannedPortions, FeedingPlanExecutionState.syncing);
  }
  if (matches.isEmpty) {
    final pending = now.isBefore(scheduledAt.add(_pendingGrace));
    return _entry(
      schedule,
      plannedPortions,
      pending
          ? FeedingPlanExecutionState.pending
          : FeedingPlanExecutionState.missed,
    );
  }

  // 成功 / 老服务端未下发结论的记录都算「已出粮」；`unknown` 不能当成功。
  final dispensed = matches
      .where(
        (record) =>
            record.status == FeedingRecordStatus.succeeded ||
            record.status == FeedingRecordStatus.unspecified,
      )
      .toList(growable: false);
  if (dispensed.isNotEmpty) {
    final portions = dispensed.fold<int>(
      0,
      (sum, record) => sum + record.portion,
    );
    return _entry(
      schedule,
      plannedPortions,
      FeedingPlanExecutionState.dispensed,
      executedAt: _latestOccurredAt(dispensed),
      executedPortions: portions > 0 ? portions : null,
      binPortions: _binPortions(dispensed),
    );
  }

  final failed = matches
      .where((record) => record.status == FeedingRecordStatus.failed)
      .toList(growable: false);
  if (failed.isNotEmpty) {
    return _entry(
      schedule,
      plannedPortions,
      FeedingPlanExecutionState.failed,
      executedAt: _latestOccurredAt(failed),
      reasonCode: _reasonOf(failed),
    );
  }

  final skipped = matches
      .where((record) => record.status == FeedingRecordStatus.skipped)
      .toList(growable: false);
  if (skipped.isNotEmpty) {
    return _entry(
      schedule,
      plannedPortions,
      FeedingPlanExecutionState.skipped,
      executedAt: _latestOccurredAt(skipped),
      reasonCode: _reasonOf(skipped),
    );
  }

  return _entry(
    schedule,
    plannedPortions,
    FeedingPlanExecutionState.unknown,
    executedAt: _latestOccurredAt(matches),
    reasonCode: _reasonOf(matches),
  );
}

FeederPlanTimelineEntry _entry(
  DeviceSchedule schedule,
  int plannedPortions,
  FeedingPlanExecutionState state, {
  DateTime? executedAt,
  int? executedPortions,
  List<FeedingPlanBinPortion> binPortions = const <FeedingPlanBinPortion>[],
  String reasonCode = '',
}) {
  return FeederPlanTimelineEntry(
    scheduleId: schedule.scheduleId,
    name: schedule.name,
    minuteOfDay: schedule.minuteOfDay,
    plannedPortions: plannedPortions,
    state: state,
    executedAt: executedAt,
    executedPortions: executedPortions,
    binPortions: binPortions,
    reasonCode: reasonCode,
  );
}

DateTime _latestOccurredAt(List<FeedingRecord> records) {
  var latest = records.first.occurredAt;
  for (final record in records.skip(1)) {
    if (record.occurredAt.isAfter(latest)) latest = record.occurredAt;
  }
  return latest;
}

List<FeedingPlanBinPortion> _binPortions(List<FeedingRecord> records) {
  final totals = <String, int>{};
  for (final record in records) {
    final label = record.binLabel.trim();
    if (label.isEmpty || record.portion <= 0) continue;
    totals.update(
      label,
      (value) => value + record.portion,
      ifAbsent: () => record.portion,
    );
  }
  return <FeedingPlanBinPortion>[
    for (final entry in totals.entries)
      (label: entry.key, portion: entry.value),
  ];
}

String _reasonOf(List<FeedingRecord> records) {
  for (final record in records) {
    if (record.skipReason.trim().isNotEmpty) return record.skipReason;
  }
  return '';
}

bool _sameLocalDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
