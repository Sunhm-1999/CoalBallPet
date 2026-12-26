// 设备控制与计划接口（DTO 层）。
//
// 只做 HTTP path、JSON -> DTO 解析，不含业务语义；
// 契约见服务端 `codex/api/device_control_app_integration.md`（2026-09-10）。
// 注意：`operatedAt` / `updatedAt` / `deletedAt` 是 protobuf int64 编码成的
// 十进制毫秒字符串，必须按字符串解析。

import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';
import 'device_control_models.dart';

final class DeviceControlApi {
  const DeviceControlApi(this._client);

  static const deviceItemsPathPrefix = '/furball_home/devices/items';
  static const saveSchedulePath = '/furball_home/devices/schedules/save';

  final AuthenticatedApiClient _client;

  /// `POST /furball_home/devices/items/{deviceId}/commands`
  ///
  /// [quantity] 仅「立即出粮」必填（1~20 份），其余动作不得携带。
  Future<DeviceCommandReceipt> sendCommand({
    required String deviceId,
    required DeviceCommandType commandType,
    int? quantity,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final trimmedDeviceId = _requiredPathSegment(deviceId, 'deviceId');
    _requiredIdempotencyKey(idempotencyKey);
    if (commandType.requiresQuantity) {
      final portions = quantity;
      if (portions == null ||
          portions < DeviceCommandType.minQuantity ||
          portions > DeviceCommandType.maxQuantity) {
        throw ArgumentError.value(
          quantity,
          'quantity',
          'FEED_NOW requires 1~20 portions.',
        );
      }
    } else if (quantity != null) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'Only FEED_NOW accepts a quantity.',
      );
    }

    final response = await _client.postJson(
      '$deviceItemsPathPrefix/$trimmedDeviceId/commands',
      <String, Object?>{
        'commandType': commandType.apiName,
        'quantity': ?quantity,
        'idempotencyKey': idempotencyKey,
      },
      cancellation: cancellation,
    );
    return _parseCommandReceipt(response);
  }

  /// `POST /furball_home/devices/items/{license}/collar_alarm`
  ///
  /// 注意这里用物理设备 [license]，不是 deviceId。
  Future<DeviceCollarAlarmResult> setCollarAlarm({
    required String license,
    required bool enabled,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final trimmedLicense = _requiredPathSegment(license, 'license');
    _requiredIdempotencyKey(idempotencyKey);
    final response = await _client.postJson(
      '$deviceItemsPathPrefix/$trimmedLicense/collar_alarm',
      <String, Object?>{'enabled': enabled, 'idempotencyKey': idempotencyKey},
      cancellation: cancellation,
    );
    final reader = _reader(response);
    return DeviceCollarAlarmResult(
      license: reader.requiredString('license'),
      enabled: reader.requiredBool('enabled'),
      status: DeviceCommandStatus.fromApiName(
        reader.optionalString('status') ?? '',
      ),
      operatedAt: reader.requiredUnixDateTime('operatedAt'),
    );
  }

  /// `GET /furball_home/devices/items/{deviceId}/schedules?kind=...`
  Future<List<DeviceSchedule>> listSchedules({
    required String deviceId,
    required DeviceScheduleKind kind,
    RequestCancellation? cancellation,
  }) async {
    final trimmedDeviceId = _requiredPathSegment(deviceId, 'deviceId');
    final response = await _client.getJson(
      '$deviceItemsPathPrefix/$trimmedDeviceId/schedules',
      query: <String, String>{'kind': kind.apiName},
      cancellation: cancellation,
    );
    final reader = _reader(response);
    return reader
        .objectList('schedules')
        .map(_parseSchedule)
        .toList(growable: false);
  }

  /// `POST /furball_home/devices/schedules/save`
  Future<DeviceSchedule> saveSchedule({
    required DeviceScheduleDraft draft,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    draft.validate();
    _requiredIdempotencyKey(idempotencyKey);
    final response = await _client.postJson(saveSchedulePath, <String, Object?>{
      'schedule': _schedulePayload(draft),
      'idempotencyKey': idempotencyKey,
    }, cancellation: cancellation);
    final reader = _reader(response);
    // 契约表以 `schedule` 回传落库后的完整计划；同时兼容服务端直接回传
    // 计划对象（结构与列表元素一致）的实现，字段校验仍由 _parseSchedule 兜底。
    final payload = response['schedule'] is Map
        ? reader.requiredObject('schedule')
        : response;
    return _parseSchedule(payload);
  }

  /// `POST /furball_home/devices/items/{deviceId}/schedules/{scheduleId}/delete`
  ///
  /// 该接口不需要幂等键（body 传 `{}`）。
  Future<DeviceScheduleDeleteResult> deleteSchedule({
    required String deviceId,
    required String scheduleId,
    RequestCancellation? cancellation,
  }) async {
    final trimmedDeviceId = _requiredPathSegment(deviceId, 'deviceId');
    final trimmedScheduleId = _requiredPathSegment(scheduleId, 'scheduleId');
    final response = await _client.postJson(
      '$deviceItemsPathPrefix/$trimmedDeviceId/schedules/'
      '$trimmedScheduleId/delete',
      const <String, Object?>{},
      cancellation: cancellation,
    );
    final reader = _reader(response);
    return DeviceScheduleDeleteResult(
      scheduleId: reader.requiredString('scheduleId'),
      deletedAt: reader.requiredUnixDateTime('deletedAt'),
    );
  }

  Map<String, Object?> _schedulePayload(DeviceScheduleDraft draft) {
    return <String, Object?>{
      'scheduleId': draft.scheduleId,
      'deviceId': draft.deviceId.trim(),
      'kind': draft.kind.apiName,
      'name': draft.name.trim(),
      'weekdays': List<int>.of(draft.weekdays)..sort(),
      'minuteOfDay': draft.minuteOfDay,
      'enabled': draft.enabled,
      if (draft.kind == DeviceScheduleKind.feeding)
        'portionCount': draft.portionCount,
      if (draft.kind == DeviceScheduleKind.water)
        'taskCode': draft.waterTask?.apiValue,
      if (draft.kind == DeviceScheduleKind.litterCleaning) ...<String, Object?>{
        'delayMinutes': draft.delayMinutes,
        if (draft.cleanMode != null) 'cleanMode': draft.cleanMode,
      },
    };
  }

  DeviceCommandReceipt _parseCommandReceipt(Map<String, Object?> response) {
    final reader = _reader(response);
    final rawType = reader.requiredString('commandType');
    final commandType = DeviceCommandType.fromApiName(rawType);
    if (commandType == null) {
      throw FormatException('commandType must be a known value: $rawType');
    }
    return DeviceCommandReceipt(
      commandId: reader.requiredString('commandId'),
      deviceId: reader.requiredString('deviceId'),
      commandType: commandType,
      status: DeviceCommandStatus.fromApiName(
        reader.optionalString('status') ?? '',
      ),
      resultCode: reader.requiredString('resultCode'),
      operatedAt: reader.requiredUnixDateTime('operatedAt'),
    );
  }

  DeviceSchedule _parseSchedule(Map<String, Object?> source) {
    final reader = _reader(source);
    final rawKind = reader.requiredString('kind');
    final kind = DeviceScheduleKind.fromApiName(rawKind);
    if (kind == null) {
      throw FormatException('kind must be a known value: $rawKind');
    }
    final minuteOfDay = reader.requiredInt('minuteOfDay');
    if (minuteOfDay < DeviceScheduleDraft.minMinuteOfDay ||
        minuteOfDay > DeviceScheduleDraft.maxMinuteOfDay) {
      throw const FormatException('minuteOfDay must be 0~1439.');
    }
    final rawTask = reader.optionalString('taskCode');
    DeviceScheduleWaterTask? waterTask;
    if (rawTask != null && rawTask.isNotEmpty) {
      waterTask = DeviceScheduleWaterTask.fromApiValue(rawTask);
      if (waterTask == null) {
        throw FormatException('taskCode must be a known value: $rawTask');
      }
    }
    return DeviceSchedule(
      scheduleId: reader.requiredString('scheduleId'),
      deviceId: reader.requiredString('deviceId'),
      kind: kind,
      name: reader.requiredString('name'),
      weekdays: _parseWeekdays(source['weekdays']),
      minuteOfDay: minuteOfDay,
      enabled: reader.requiredBool('enabled'),
      portionCount: reader.optionalInt('portionCount'),
      waterTask: waterTask,
      delayMinutes: reader.optionalInt('delayMinutes'),
      cleanMode: reader.optionalString('cleanMode'),
      updatedAt: reader.optionalUnixDateTime('updatedAt'),
    );
  }

  List<int> _parseWeekdays(Object? raw) {
    if (raw is! List || raw.isEmpty) {
      throw const FormatException(
        'weekdays must be a non-empty integer array.',
      );
    }
    final weekdays = <int>[];
    for (final item in raw) {
      if (item is! int || item < 1 || item > 7) {
        throw const FormatException('weekdays must contain 1~7 integers.');
      }
      if (weekdays.contains(item)) {
        throw const FormatException('weekdays must be unique.');
      }
      weekdays.add(item);
    }
    weekdays.sort();
    return weekdays;
  }

  JsonReader _reader(Map<String, Object?> source) =>
      JsonReader(source, lenientNumbers: true, missingObjectListIsEmpty: false);

  String _requiredPathSegment(String value, String name) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(value, name, 'Must not be empty.');
    }
    return Uri.encodeComponent(trimmed);
  }

  void _requiredIdempotencyKey(String value) {
    if (value.trim().isEmpty) {
      throw ArgumentError.value(value, 'idempotencyKey', 'Must not be empty.');
    }
  }
}
