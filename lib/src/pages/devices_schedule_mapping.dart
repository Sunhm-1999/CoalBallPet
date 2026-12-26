// 设备计划（`/devices/*/schedules`）与设备页计划 UI 模型互转。
//
// 后端用 ISO 星期编号 1~7 与当日分钟数（`minuteOfDay`）表达执行时间；
// 设备页计划卡片用「周一~周日」id 与 `HH:mm` 表达，这里做唯一一份换算，
// 避免各页面各自实现导致口径漂移。

import '../device/device_control_models.dart';
import 'devices_feeder_types.dart';
import 'devices_litter_types.dart';

/// 计划星期 id 顺序（与 ISO 星期编号一一对应：mon=1 … sun=7）。
const scheduleWeekdayIds = <String>[
  'mon',
  'tue',
  'wed',
  'thu',
  'fri',
  'sat',
  'sun',
];

/// 星期 id 集合 → ISO 星期编号（升序，1=周一、7=周日）。
List<int> isoWeekdaysOfDayIds(Set<String> dayIds) {
  final weekdays = <int>[];
  for (var index = 0; index < scheduleWeekdayIds.length; index++) {
    if (dayIds.contains(scheduleWeekdayIds[index])) weekdays.add(index + 1);
  }
  return weekdays;
}

/// 某个时刻对应的计划星期 id（`DateTime.weekday`：1=周一 … 7=周日）。
///
/// 2026-11-17 用户口径（逐字）：「我进入喂食计划的时候应该是默认进入到今天，
/// 比如说今天是周二，那我应该默认用到周二的这个列表，而不是进入到周一的列表」
/// ——计划页默认选中的星期取**当天**，与 ISO 星期编号同一份 [scheduleWeekdayIds]。
String dayIdOfDateTime(DateTime time) => scheduleWeekdayIds[time.weekday - 1];

/// ISO 星期编号 → 星期 id 集合（越界编号忽略，避免脏数据影响渲染）。
Set<String> dayIdsOfIsoWeekdays(List<int> weekdays) {
  final dayIds = <String>{};
  for (final weekday in weekdays) {
    final index = weekday - 1;
    if (index >= 0 && index < scheduleWeekdayIds.length) {
      dayIds.add(scheduleWeekdayIds[index]);
    }
  }
  return dayIds;
}

/// `HH:mm` → 当日分钟数；解析失败时按 [fallbackMinuteOfDay] 兜底。
int minuteOfDayOfClock(String clock, {int fallbackMinuteOfDay = 0}) {
  final parts = clock.split(':');
  if (parts.length != 2) return fallbackMinuteOfDay;
  final hour = int.tryParse(parts.first);
  final minute = int.tryParse(parts.last);
  if (hour == null ||
      minute == null ||
      hour < 0 ||
      hour > 23 ||
      minute < 0 ||
      minute > 59) {
    return fallbackMinuteOfDay;
  }
  return scheduleMinuteOfDay(hour: hour, minute: minute);
}

/// 后端计划 → 喂食计划卡片模型（仅喂食计划使用）。
FeederPlan feederPlanOfSchedule(DeviceSchedule schedule) {
  return FeederPlan(
    id: schedule.scheduleId,
    days: dayIdsOfIsoWeekdays(schedule.weekdays),
    time: scheduleClockLabel(schedule.minuteOfDay),
    title: schedule.name,
    portions: schedule.portionCount ?? DeviceCommandType.minQuantity,
    enabled: schedule.enabled,
  );
}

/// 后端计划 → 清理计划卡片模型（仅清洁计划使用）。
LitterCleaningPlan litterCleaningPlanOfSchedule(DeviceSchedule schedule) {
  return LitterCleaningPlan(
    id: schedule.scheduleId,
    days: dayIdsOfIsoWeekdays(schedule.weekdays),
    time: scheduleClockLabel(schedule.minuteOfDay),
    title: schedule.name,
    delay: schedule.delayMinutes ?? DeviceScheduleDraft.minDelayMinutes,
    enabled: schedule.enabled,
  );
}

/// 喂食计划编辑结果 → 保存入参。
///
/// [scheduleId] 为空表示新增；编辑时必须传列表返回的服务端 ID。
DeviceScheduleDraft feedingScheduleDraft({
  required String deviceId,
  required String scheduleId,
  required String name,
  required Set<String> dayIds,
  required String clock,
  required int portions,
  bool enabled = true,
}) {
  return DeviceScheduleDraft(
    scheduleId: scheduleId,
    deviceId: deviceId,
    kind: DeviceScheduleKind.feeding,
    name: name,
    weekdays: isoWeekdaysOfDayIds(dayIds),
    minuteOfDay: minuteOfDayOfClock(clock),
    enabled: enabled,
    portionCount: portions,
  );
}

/// 清理计划编辑结果 → 保存入参（`cleanMode` 留空，服务端按 `Standard` 落库）。
DeviceScheduleDraft cleaningScheduleDraft({
  required String deviceId,
  required String scheduleId,
  required String name,
  required Set<String> dayIds,
  required String clock,
  required int delayMinutes,
  bool enabled = true,
}) {
  return DeviceScheduleDraft(
    scheduleId: scheduleId,
    deviceId: deviceId,
    kind: DeviceScheduleKind.litterCleaning,
    name: name,
    weekdays: isoWeekdaysOfDayIds(dayIds),
    minuteOfDay: minuteOfDayOfClock(clock),
    enabled: enabled,
    delayMinutes: delayMinutes,
  );
}

/// 后端计划 → 同类型保存入参（开关等「改一个字段」的场景复用）。
DeviceScheduleDraft draftOfSchedule(
  DeviceSchedule schedule, {
  required bool enabled,
}) {
  return DeviceScheduleDraft(
    scheduleId: schedule.scheduleId,
    deviceId: schedule.deviceId,
    kind: schedule.kind,
    name: schedule.name,
    weekdays: schedule.weekdays,
    minuteOfDay: schedule.minuteOfDay,
    enabled: enabled,
    portionCount: schedule.portionCount,
    waterTask: schedule.waterTask,
    delayMinutes: schedule.delayMinutes,
    cleanMode: schedule.cleanMode,
  );
}

/// 取启用中的计划在 [now] 之后最近的一次执行时刻（本地时区）。
///
/// 计划用 ISO 星期编号（1=周一…7=周日）与当日分钟数表达、按周循环，因此只要
/// 存在一条启用的计划，就一定能算出下一次。已停用的计划不会真的执行，直接
/// 跳过；停用后没有可用计划时返回 null，由页面展示占位符。
///
/// 只看今天起 7 天窗口：对每条计划找到它自己的下一次执行就停，避免为同一
/// 计划重复计算整周；返回的是本地时区的具体时刻，调用方只展示 `HH:mm`。
DateTime? nextScheduleRunAt(Iterable<DeviceSchedule> schedules, DateTime now) {
  DateTime? earliest;
  for (final schedule in schedules) {
    if (!schedule.enabled || schedule.weekdays.isEmpty) continue;
    final minuteOfDay = schedule.minuteOfDay
        .clamp(
          DeviceScheduleDraft.minMinuteOfDay,
          DeviceScheduleDraft.maxMinuteOfDay,
        )
        .toInt();
    final hour = minuteOfDay ~/ 60;
    final minute = minuteOfDay % 60;
    for (var offset = 0; offset <= 7; offset++) {
      // DateTime 会自动把「day + offset」规范化到下个月 / 下一年。
      final candidate = DateTime(
        now.year,
        now.month,
        now.day + offset,
        hour,
        minute,
      );
      if (!candidate.isAfter(now)) continue;
      if (!schedule.weekdays.contains(candidate.weekday)) continue;
      if (earliest == null || candidate.isBefore(earliest)) {
        earliest = candidate;
      }
      break;
    }
  }
  return earliest;
}
