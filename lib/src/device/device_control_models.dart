/// 设备控制与计划领域模型。
///
/// 契约见服务端 `codex/api/device_control_app_integration.md`（2026-09-10）：
/// 通用设备命令（`/commands`）、项圈报警开关（`/collar_alarm`）、
/// 设备计划（`/schedules` 列表 / 保存 / 删除）。
///
/// 已从协议删除的 `DEVICE_COMMAND_TYPE_DISPENSE_WATER`（出水）、
/// `DEVICE_COMMAND_TYPE_REFRESH_LOCATION`（刷新定位）、
/// `DEVICE_COMMAND_TYPE_START_PURIFICATION`（净化）不提供枚举值，
/// 也不得再出现在请求里（服务端会返回 `400 DEVICE_TYPE_MISMATCH`）。
library;

/// 通用设备命令动作（`commandType`）。
enum DeviceCommandType {
  feedNow('DEVICE_COMMAND_TYPE_FEED_NOW'),
  cleanLitter('DEVICE_COMMAND_TYPE_CLEAN_LITTER'),
  startIntercom('DEVICE_COMMAND_TYPE_START_INTERCOM'),
  stopIntercom('DEVICE_COMMAND_TYPE_STOP_INTERCOM'),
  openPlayback('DEVICE_COMMAND_TYPE_OPEN_PLAYBACK');

  const DeviceCommandType(this.apiName);

  /// 服务端枚举名字符串（请求与响应统一使用字符串枚举名）。
  final String apiName;

  /// 是否必须携带 `quantity`：当前只有「立即出粮」要求 1~20 份。
  bool get requiresQuantity => this == DeviceCommandType.feedNow;

  static DeviceCommandType? fromApiName(String raw) {
    for (final value in values) {
      if (value.apiName == raw) return value;
    }
    return null;
  }

  /// 出粮份数取值范围（服务端约束 1~20）。
  static const minQuantity = 1;
  static const maxQuantity = 20;
}

/// 命令记录状态（`status`）。
///
/// 当前服务端只在受理时返回 `PROCESSING`，没有命令状态查询接口，
/// 客户端不做轮询，也不得据此提示「设备已执行」。
enum DeviceCommandStatus {
  processing('DEVICE_COMMAND_STATUS_PROCESSING'),
  succeeded('DEVICE_COMMAND_STATUS_SUCCEEDED'),
  failed('DEVICE_COMMAND_STATUS_FAILED'),
  unknown('DEVICE_COMMAND_STATUS_UNSPECIFIED');

  const DeviceCommandStatus(this.apiName);

  final String apiName;

  static DeviceCommandStatus fromApiName(String raw) {
    for (final value in values) {
      if (value.apiName == raw) return value;
    }
    return DeviceCommandStatus.unknown;
  }
}

/// 通用设备命令受理结果（`POST /devices/items/{deviceId}/commands`）。
///
/// 当前服务端只把命令写入队列并返回 `DEVICE_COMMAND_QUEUED`，
/// 因此 [resultCode] 只代表「服务端已受理」，不代表设备已执行。
final class DeviceCommandReceipt {
  const DeviceCommandReceipt({
    required this.commandId,
    required this.deviceId,
    required this.commandType,
    required this.status,
    required this.resultCode,
    required this.operatedAt,
  });

  final String commandId;
  final String deviceId;
  final DeviceCommandType commandType;
  final DeviceCommandStatus status;

  /// 受理机器码，当前固定 `DEVICE_COMMAND_QUEUED`。
  final String resultCode;

  /// 受理时刻（UTC，来自 int64 毫秒字符串）。
  final DateTime operatedAt;

  /// 服务端是否确认「已受理」（当前唯一成功口径）。
  bool get queued => resultCode == 'DEVICE_COMMAND_QUEUED';
}

/// 项圈报警开关结果（`POST /devices/items/{license}/collar_alarm`）。
///
/// 该接口是幂等状态设置：按钮状态以响应里的 [enabled] 为准。
final class DeviceCollarAlarmResult {
  const DeviceCollarAlarmResult({
    required this.license,
    required this.enabled,
    required this.status,
    required this.operatedAt,
  });

  /// 物理设备标识。
  final String license;

  /// 服务端落地的目标状态。
  final bool enabled;

  final DeviceCommandStatus status;
  final DateTime operatedAt;
}

/// 设备计划类型（`kind`）。
///
/// 计划类型必须与设备真实类型一致，否则服务端返回
/// `400 DEVICE_TYPE_MISMATCH`。
enum DeviceScheduleKind {
  feeding('DEVICE_SCHEDULE_KIND_FEEDING'),
  water('DEVICE_SCHEDULE_KIND_WATER'),
  litterCleaning('DEVICE_SCHEDULE_KIND_LITTER_CLEANING');

  const DeviceScheduleKind(this.apiName);

  final String apiName;

  static DeviceScheduleKind? fromApiName(String raw) {
    for (final value in values) {
      if (value.apiName == raw) return value;
    }
    return null;
  }
}

/// 饮水计划的专属任务码（`taskCode`）。
enum DeviceScheduleWaterTask {
  purify('purify'),
  checkTank('check_tank'),
  replaceWater('replace_water');

  const DeviceScheduleWaterTask(this.apiValue);

  final String apiValue;

  static DeviceScheduleWaterTask? fromApiValue(String raw) {
    for (final value in values) {
      if (value.apiValue == raw) return value;
    }
    return null;
  }
}

/// 设备计划领域模型（列表元素与保存响应同构）。
final class DeviceSchedule {
  DeviceSchedule({
    required this.scheduleId,
    required this.deviceId,
    required this.kind,
    required this.name,
    required List<int> weekdays,
    required this.minuteOfDay,
    required this.enabled,
    this.portionCount,
    this.waterTask,
    this.delayMinutes,
    this.cleanMode,
    this.updatedAt,
  }) : weekdays = List<int>.unmodifiable(weekdays);

  /// 服务端生成的 UUID v7；新增计划时为空串，保存响应回填。
  final String scheduleId;
  final String deviceId;
  final DeviceScheduleKind kind;
  final String name;

  /// ISO 星期编号 1~7（1=周一、7=周日），升序、不重复。
  final List<int> weekdays;

  /// 当天 0 点起的分钟数（480 = 08:00），不是时间戳。
  final int minuteOfDay;

  final bool enabled;

  /// 喂食计划份数（1~20）。
  final int? portionCount;

  /// 饮水计划任务码。
  final DeviceScheduleWaterTask? waterTask;

  /// 清洁计划延迟分钟数（0~120）。
  final int? delayMinutes;

  /// 清洁计划模式；服务端留空按 `Standard` 落库。
  final String? cleanMode;

  final DateTime? updatedAt;

  DeviceSchedule copyWith({bool? enabled}) {
    return DeviceSchedule(
      scheduleId: scheduleId,
      deviceId: deviceId,
      kind: kind,
      name: name,
      weekdays: weekdays,
      minuteOfDay: minuteOfDay,
      enabled: enabled ?? this.enabled,
      portionCount: portionCount,
      waterTask: waterTask,
      delayMinutes: delayMinutes,
      cleanMode: cleanMode,
      updatedAt: updatedAt,
    );
  }
}

/// 计划保存入参（`POST /devices/schedules/save` 的 `schedule`）。
///
/// 新增时 [scheduleId] 留空，编辑时原样带上传列表返回的服务端 ID。
final class DeviceScheduleDraft {
  const DeviceScheduleDraft({
    required this.deviceId,
    required this.kind,
    required this.name,
    required this.weekdays,
    required this.minuteOfDay,
    required this.enabled,
    this.scheduleId = '',
    this.portionCount,
    this.waterTask,
    this.delayMinutes,
    this.cleanMode,
  });

  final String scheduleId;
  final String deviceId;
  final DeviceScheduleKind kind;
  final String name;

  /// ISO 星期编号 1~7，升序、不重复、不可为空。
  final List<int> weekdays;
  final int minuteOfDay;
  final bool enabled;
  final int? portionCount;
  final DeviceScheduleWaterTask? waterTask;
  final int? delayMinutes;
  final String? cleanMode;

  /// 计划名称最大字符数（服务端按字符数校验 1~10）。
  static const maxNameLength = 10;

  static const minMinuteOfDay = 0;
  static const maxMinuteOfDay = 1439;
  static const minDelayMinutes = 0;
  static const maxDelayMinutes = 120;

  /// 本地校验：越界或不匹配时抛 [ArgumentError]，由仓库映射为
  /// [DeviceFailureKind.validation]，不发请求。
  void validate() {
    if (deviceId.trim().isEmpty) {
      throw ArgumentError.value(deviceId, 'deviceId', 'Must not be empty.');
    }
    final trimmedName = name.trim();
    if (trimmedName.isEmpty || trimmedName.runes.length > maxNameLength) {
      throw ArgumentError.value(name, 'name', 'Must be 1~10 characters.');
    }
    if (weekdays.isEmpty) {
      throw ArgumentError.value(weekdays, 'weekdays', 'Must not be empty.');
    }
    final sorted = List<int>.of(weekdays)..sort();
    for (var i = 0; i < sorted.length; i++) {
      final day = sorted[i];
      if (day < 1 || day > 7) {
        throw ArgumentError.value(day, 'weekdays', 'Must be 1~7.');
      }
      if (i > 0 && sorted[i - 1] == day) {
        throw ArgumentError.value(weekdays, 'weekdays', 'Must be unique.');
      }
    }
    if (minuteOfDay < minMinuteOfDay || minuteOfDay > maxMinuteOfDay) {
      throw ArgumentError.value(minuteOfDay, 'minuteOfDay', 'Must be 0~1439.');
    }
    switch (kind) {
      case DeviceScheduleKind.feeding:
        final portions = portionCount;
        if (portions == null ||
            portions < DeviceCommandType.minQuantity ||
            portions > DeviceCommandType.maxQuantity) {
          throw ArgumentError.value(
            portionCount,
            'portionCount',
            'Feeding plans require 1~20 portions.',
          );
        }
      case DeviceScheduleKind.water:
        if (waterTask == null) {
          throw ArgumentError.value(
            waterTask,
            'taskCode',
            'Water plans require a task code.',
          );
        }
      case DeviceScheduleKind.litterCleaning:
        final delay = delayMinutes;
        if (delay == null ||
            delay < minDelayMinutes ||
            delay > maxDelayMinutes) {
          throw ArgumentError.value(
            delayMinutes,
            'delayMinutes',
            'Cleaning plans require 0~120 minutes.',
          );
        }
    }
  }
}

/// 计划删除结果（`.../schedules/{scheduleId}/delete`）。
final class DeviceScheduleDeleteResult {
  const DeviceScheduleDeleteResult({
    required this.scheduleId,
    required this.deletedAt,
  });

  final String scheduleId;
  final DateTime deletedAt;
}

/// 计划名称按字符数截断（服务端上限 10 个字符）。
String clipScheduleName(String name) {
  final trimmed = name.trim();
  final runes = trimmed.runes;
  if (runes.length <= DeviceScheduleDraft.maxNameLength) return trimmed;
  return String.fromCharCodes(runes.take(DeviceScheduleDraft.maxNameLength));
}

/// 把「时 + 分」换算成当日分钟数（`minuteOfDay = 小时 * 60 + 分钟`）。
int scheduleMinuteOfDay({required int hour, required int minute}) =>
    hour * 60 + minute;

/// 把当日分钟数格式化回 `HH:mm`（越界按当天范围收敛）。
String scheduleClockLabel(int minuteOfDay) {
  final clamped = minuteOfDay.clamp(
    DeviceScheduleDraft.minMinuteOfDay,
    DeviceScheduleDraft.maxMinuteOfDay,
  );
  final hour = clamped ~/ 60;
  final minute = clamped % 60;
  return '${hour.toString().padLeft(2, '0')}:'
      '${minute.toString().padLeft(2, '0')}';
}
