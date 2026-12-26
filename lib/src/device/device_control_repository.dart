/// 设备控制与计划仓库。
///
/// 契约见服务端 `codex/api/device_control_app_integration.md`（2026-09-10）：
/// 通用设备命令、项圈报警开关、设备计划（列表 / 保存 / 删除）。
///
/// 重要边界（第 1 节）：`/commands` 与 `/collar_alarm` 只把命令写入服务端
/// 队列，`/schedules/*` 只写服务端数据库，三者都不代表设备已经执行或生效，
/// 因此页面文案只能表达「已下发 / 已保存」。
///
/// 生产装配走 [RemoteDeviceControlRepository]；[PreviewDeviceControlRepository]
/// 仅供测试与显式 preview 使用。
library;

import '../first_use/first_use_repository.dart' show SecureUuidV7Generator;
import '../network/api_transport_types.dart';
import 'device_control_api.dart';
import 'device_control_models.dart';
import 'device_failure_mapper.dart';
import 'device_repository.dart';

export 'device_control_models.dart';

/// 项圈报警开关的幂等状态设置入参。
abstract interface class DeviceControlRepository {
  /// 下发一次通用设备命令（立即出粮 / 立即清洁 / 对讲 / 回看）。
  ///
  /// [idempotencyKey] 由调用方在同一次用户操作及其重试间复用；为空时仓库
  /// 现场生成一个规范小写 UUID v7。
  Future<DeviceResult<DeviceCommandReceipt>> sendCommand({
    required String deviceId,
    required DeviceCommandType commandType,
    int? quantity,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  });

  /// 设置项圈报警开关目标状态（幂等状态设置，不取反）。
  ///
  /// [license] 是物理设备标识，不是 deviceId。
  Future<DeviceResult<DeviceCollarAlarmResult>> setCollarAlarm({
    required String license,
    required bool enabled,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  });

  /// 按计划类型查询设备计划列表。
  Future<DeviceResult<List<DeviceSchedule>>> getSchedules({
    required String deviceId,
    required DeviceScheduleKind kind,
    RequestCancellation? cancellation,
  });

  /// 新增或编辑计划：编辑时必须带列表返回的 [DeviceScheduleDraft.scheduleId]。
  Future<DeviceResult<DeviceSchedule>> saveSchedule({
    required DeviceScheduleDraft draft,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  });

  /// 删除计划（该接口不需要幂等键）。
  Future<DeviceResult<DeviceScheduleDeleteResult>> deleteSchedule({
    required String deviceId,
    required String scheduleId,
    RequestCancellation? cancellation,
  });
}

/// 远程实现：走 [DeviceControlApi] 调用 gateway。
final class RemoteDeviceControlRepository implements DeviceControlRepository {
  const RemoteDeviceControlRepository(this._api);

  final DeviceControlApi _api;

  @override
  Future<DeviceResult<DeviceCommandReceipt>> sendCommand({
    required String deviceId,
    required DeviceCommandType commandType,
    int? quantity,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) => runDeviceRequest(
    () => _api.sendCommand(
      deviceId: deviceId,
      commandType: commandType,
      quantity: quantity,
      idempotencyKey: idempotencyKey ?? SecureUuidV7Generator().generate(),
      cancellation: cancellation,
    ),
  );

  @override
  Future<DeviceResult<DeviceCollarAlarmResult>> setCollarAlarm({
    required String license,
    required bool enabled,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) => runDeviceRequest(
    () => _api.setCollarAlarm(
      license: license,
      enabled: enabled,
      idempotencyKey: idempotencyKey ?? SecureUuidV7Generator().generate(),
      cancellation: cancellation,
    ),
  );

  @override
  Future<DeviceResult<List<DeviceSchedule>>> getSchedules({
    required String deviceId,
    required DeviceScheduleKind kind,
    RequestCancellation? cancellation,
  }) => runDeviceRequest(
    () => _api.listSchedules(
      deviceId: deviceId,
      kind: kind,
      cancellation: cancellation,
    ),
  );

  @override
  Future<DeviceResult<DeviceSchedule>> saveSchedule({
    required DeviceScheduleDraft draft,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) => runDeviceRequest(
    () => _api.saveSchedule(
      draft: draft,
      idempotencyKey: idempotencyKey ?? SecureUuidV7Generator().generate(),
      cancellation: cancellation,
    ),
  );

  @override
  Future<DeviceResult<DeviceScheduleDeleteResult>> deleteSchedule({
    required String deviceId,
    required String scheduleId,
    RequestCancellation? cancellation,
  }) => runDeviceRequest(
    () => _api.deleteSchedule(
      deviceId: deviceId,
      scheduleId: scheduleId,
      cancellation: cancellation,
    ),
  );
}

/// Preview / 测试实现：只在内存里模拟服务端受理与落库。
///
/// 命令与报警开关返回受理成功但不驱动设备；计划保存在内存列表里，
/// 语义与「服务端已保存、设备侧暂无下发链路」保持一致。
final class PreviewDeviceControlRepository implements DeviceControlRepository {
  PreviewDeviceControlRepository({this.operatedAt});

  /// 受理时刻；为空时取当前时间（测试可注入固定值）。
  final DateTime? operatedAt;

  final List<DeviceSchedule> _schedules = <DeviceSchedule>[];
  final Map<String, DeviceCommandReceipt> _receiptsByKey =
      <String, DeviceCommandReceipt>{};
  int _sequence = 0;

  /// 已下发的命令记录（追加顺序），供测试断言。
  final List<DeviceCommandCall> commandCalls = <DeviceCommandCall>[];

  /// 已下发的项圈报警开关记录（追加顺序）。
  final List<bool> collarAlarmCalls = <bool>[];

  DateTime get _now => operatedAt ?? DateTime.now().toUtc();

  @override
  Future<DeviceResult<DeviceCommandReceipt>> sendCommand({
    required String deviceId,
    required DeviceCommandType commandType,
    int? quantity,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceCommandReceipt>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final result = await runDeviceRequest(() async {
      if (commandType.requiresQuantity) {
        final portions = quantity;
        if (portions == null ||
            portions < DeviceCommandType.minQuantity ||
            portions > DeviceCommandType.maxQuantity) {
          throw ArgumentError.value(quantity, 'quantity', 'Must be 1~20.');
        }
      } else if (quantity != null) {
        // 与生产接口一致：只有「立即出粮」接受份数。
        throw ArgumentError.value(
          quantity,
          'quantity',
          'Only FEED_NOW accepts a quantity.',
        );
      }
      final trimmedDeviceId = deviceId.trim();
      if (trimmedDeviceId.isEmpty) {
        throw ArgumentError.value(deviceId, 'deviceId', 'Must not be empty.');
      }
      // 与生产一致：同一 `deviceId + idempotencyKey` 重放复用首次受理结果。
      final dedupeKey = idempotencyKey == null
          ? null
          : '$trimmedDeviceId|$idempotencyKey';
      final replayed = dedupeKey == null ? null : _receiptsByKey[dedupeKey];
      if (replayed != null) return replayed;
      commandCalls.add(
        DeviceCommandCall(
          deviceId: trimmedDeviceId,
          commandType: commandType,
          quantity: quantity,
          idempotencyKey: idempotencyKey,
        ),
      );
      final commandId = _nextId('command');
      final receipt = DeviceCommandReceipt(
        commandId: commandId,
        deviceId: trimmedDeviceId,
        commandType: commandType,
        status: DeviceCommandStatus.processing,
        resultCode: 'DEVICE_COMMAND_QUEUED',
        operatedAt: _now,
      );
      if (dedupeKey != null) _receiptsByKey[dedupeKey] = receipt;
      return receipt;
    });
    return result;
  }

  @override
  Future<DeviceResult<DeviceCollarAlarmResult>> setCollarAlarm({
    required String license,
    required bool enabled,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceCollarAlarmResult>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    collarAlarmCalls.add(enabled);
    return DeviceSucceeded<DeviceCollarAlarmResult>(
      DeviceCollarAlarmResult(
        license: license,
        enabled: enabled,
        status: DeviceCommandStatus.processing,
        operatedAt: _now,
      ),
    );
  }

  @override
  Future<DeviceResult<List<DeviceSchedule>>> getSchedules({
    required String deviceId,
    required DeviceScheduleKind kind,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<List<DeviceSchedule>>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final scoped = _schedules
        .where(
          (schedule) => schedule.deviceId == deviceId && schedule.kind == kind,
        )
        .toList(growable: false);
    return DeviceSucceeded<List<DeviceSchedule>>(scoped);
  }

  @override
  Future<DeviceResult<DeviceSchedule>> saveSchedule({
    required DeviceScheduleDraft draft,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceSchedule>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return runDeviceRequest(() async {
      draft.validate();
      final scheduleId = draft.scheduleId.trim().isEmpty
          ? _nextId('schedule')
          : draft.scheduleId.trim();
      final saved = DeviceSchedule(
        scheduleId: scheduleId,
        deviceId: draft.deviceId.trim(),
        kind: draft.kind,
        name: draft.name.trim(),
        weekdays: draft.weekdays,
        minuteOfDay: draft.minuteOfDay,
        enabled: draft.enabled,
        portionCount: draft.portionCount,
        waterTask: draft.waterTask,
        delayMinutes: draft.delayMinutes,
        cleanMode: draft.cleanMode,
        updatedAt: _now,
      );
      _schedules.removeWhere((schedule) => schedule.scheduleId == scheduleId);
      _schedules.add(saved);
      return saved;
    });
  }

  @override
  Future<DeviceResult<DeviceScheduleDeleteResult>> deleteSchedule({
    required String deviceId,
    required String scheduleId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceScheduleDeleteResult>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final removed = _schedules
        .where(
          (schedule) =>
              schedule.scheduleId == scheduleId &&
              schedule.deviceId == deviceId,
        )
        .toList(growable: false);
    if (removed.isEmpty) {
      return const DeviceFailed<DeviceScheduleDeleteResult>(
        DeviceFailure(kind: DeviceFailureKind.notFound),
      );
    }
    _schedules.removeWhere((schedule) => schedule.scheduleId == scheduleId);
    return DeviceSucceeded<DeviceScheduleDeleteResult>(
      DeviceScheduleDeleteResult(scheduleId: scheduleId, deletedAt: _now),
    );
  }

  String _nextId(String prefix) {
    _sequence += 1;
    return '$prefix-preview-$_sequence';
  }
}

/// 一次通用设备命令的调用记录（preview / 测试断言用）。
final class DeviceCommandCall {
  const DeviceCommandCall({
    required this.deviceId,
    required this.commandType,
    required this.quantity,
    required this.idempotencyKey,
  });

  final String deviceId;
  final DeviceCommandType commandType;
  final int? quantity;
  final String? idempotencyKey;
}
