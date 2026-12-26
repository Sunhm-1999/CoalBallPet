// 智能喂食接口（DTO 层）。
//
// 只做 HTTP path 与 JSON -> DTO 解析，不含业务语义。契约：
// `GET  /furball_home/devices/items/{license}/smart_feeding`
// `POST /furball_home/devices/items/{license}/smart_feeding/enabled`
// 注意：`expiresAt` / `scheduledAt` 是 protobuf int64 的十进制毫秒字符串；
// `lastExecution` 可能整块缺省，`weightGrams` 也可能缺省，缺失一律按「没有」
// 处理，不能因为可选字段缺失让整页失败。

import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';
import 'smart_feeding_models.dart';

/// 最近一次执行（`lastExecution`）。
final class SmartFeedingLastExecutionDto {
  const SmartFeedingLastExecutionDto({
    required this.executionId,
    required this.status,
    required this.reason,
    required this.planName,
    required this.scheduledAtMilliseconds,
    required this.portion,
    required this.weightGrams,
  });

  final String executionId;

  /// 服务端枚举名（如 `SKIPPED`）。
  final String status;
  final String reason;
  final String planName;

  /// 计划执行时刻（毫秒）；缺省 / `"0"` 时为 null。
  final int? scheduledAtMilliseconds;
  final int portion;
  final double? weightGrams;

  SmartFeedingLastExecution toDomain() => SmartFeedingLastExecution(
    executionId: executionId,
    status: smartFeedingExecutionStatusFromApi(status),
    reason: reason,
    planName: planName,
    scheduledAt: scheduledAtMilliseconds == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            scheduledAtMilliseconds!,
            isUtc: true,
          ),
    portion: portion,
    weightGrams: weightGrams,
  );
}

/// 智能喂食状态（`GET .../smart_feeding`）。
final class SmartFeedingStatusDto {
  const SmartFeedingStatusDto({
    required this.license,
    required this.deviceSupported,
    required this.entitled,
    required this.enabled,
    required this.userEnabled,
    required this.packageCode,
    required this.packageName,
    required this.expiresAtMilliseconds,
    required this.precheckLeadSeconds,
    required this.configSynced,
    required this.configVersion,
    required this.cameraAvailable,
    required this.lastExecution,
  });

  final String license;
  final bool deviceSupported;
  final bool entitled;
  final bool enabled;
  final bool userEnabled;
  final String packageCode;
  final String packageName;

  /// 权益到期时刻（毫秒）；未开通 / 缺省时为 null。
  final int? expiresAtMilliseconds;
  final int precheckLeadSeconds;
  final bool configSynced;
  final String configVersion;
  final bool cameraAvailable;
  final SmartFeedingLastExecutionDto? lastExecution;

  SmartFeedingStatus toDomain() => SmartFeedingStatus(
    license: license,
    deviceSupported: deviceSupported,
    entitled: entitled,
    enabled: enabled,
    userEnabled: userEnabled,
    packageCode: packageCode,
    packageName: packageName,
    expiresAt: expiresAtMilliseconds == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            expiresAtMilliseconds!,
            isUtc: true,
          ),
    precheckLeadSeconds: precheckLeadSeconds,
    configSynced: configSynced,
    configVersion: configVersion,
    cameraAvailable: cameraAvailable,
    lastExecution: lastExecution?.toDomain(),
  );
}

/// 开关接口的返回（`POST .../smart_feeding/enabled`）。
final class SmartFeedingToggleResultDto {
  const SmartFeedingToggleResultDto({
    required this.entitled,
    required this.enabled,
    required this.userEnabled,
    required this.configVersion,
    required this.configSynced,
  });

  final bool entitled;
  final bool enabled;
  final bool userEnabled;
  final String configVersion;
  final bool configSynced;

  SmartFeedingToggleResult toDomain() => SmartFeedingToggleResult(
    entitled: entitled,
    enabled: enabled,
    userEnabled: userEnabled,
    configVersion: configVersion,
    configSynced: configSynced,
  );
}

final class SmartFeedingApi {
  const SmartFeedingApi(this._client);

  static const deviceItemsPathPrefix = '/furball_home/devices/items';

  final AuthenticatedApiClient _client;

  /// `GET /furball_home/devices/items/{license}/smart_feeding`
  ///
  /// 只读、无副作用；`deviceSupported=false` 是正常响应（不是错误）。
  Future<SmartFeedingStatusDto> getStatus({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      _statusPath(license),
      cancellation: cancellation,
    );
    return _parseStatus(response, license);
  }

  /// `POST /furball_home/devices/items/{license}/smart_feeding/enabled`
  ///
  /// 只改用户开关；真正下发到设备由服务端在设备联网后完成（`configSynced`）。
  Future<SmartFeedingToggleResultDto> setEnabled({
    required String license,
    required bool enabled,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      _enabledPath(license),
      <String, Object?>{'enabled': enabled},
      cancellation: cancellation,
    );
    final reader = _reader(response);
    return SmartFeedingToggleResultDto(
      entitled: reader.optionalBool('entitled') ?? false,
      enabled: reader.optionalBool('enabled') ?? enabled,
      userEnabled: reader.optionalBool('userEnabled') ?? enabled,
      configVersion: reader.optionalString('configVersion') ?? '',
      // 缺省按「已同步」：宁可少提示一句，也不要凭空报「设备未同步」。
      configSynced: reader.optionalBool('configSynced') ?? true,
    );
  }

  String _statusPath(String license) {
    final trimmed = license.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(license, 'license', 'Must not be empty.');
    }
    return '$deviceItemsPathPrefix/${Uri.encodeComponent(trimmed)}/smart_feeding';
  }

  /// `/enabled` 是状态路径的静态子路径，服务端按同一顺序注册。
  String _enabledPath(String license) => '${_statusPath(license)}/enabled';

  SmartFeedingStatusDto _parseStatus(
    Map<String, Object?> source,
    String license,
  ) {
    final reader = _reader(source);
    final rawLastExecution = reader.optionalObject('lastExecution');
    return SmartFeedingStatusDto(
      license: reader.optionalString('license') ?? license.trim(),
      // 字段缺省按「不支持」：卡片不出现，比在普通设备上误报入口安全。
      deviceSupported: reader.optionalBool('deviceSupported') ?? false,
      entitled: reader.optionalBool('entitled') ?? false,
      enabled: reader.optionalBool('enabled') ?? false,
      userEnabled: reader.optionalBool('userEnabled') ?? false,
      packageCode: reader.optionalString('packageCode') ?? '',
      packageName: reader.optionalString('packageName') ?? '',
      expiresAtMilliseconds: _optionalUnixMillis(
        source['expiresAt'],
        'expiresAt',
      ),
      precheckLeadSeconds: reader.optionalInt('precheckLeadSeconds') ?? 0,
      configSynced: reader.optionalBool('configSynced') ?? true,
      configVersion: reader.optionalString('configVersion') ?? '',
      cameraAvailable: reader.optionalBool('cameraAvailable') ?? false,
      lastExecution: rawLastExecution == null
          ? null
          : _parseLastExecution(rawLastExecution),
    );
  }

  SmartFeedingLastExecutionDto _parseLastExecution(
    Map<String, Object?> source,
  ) {
    final reader = _reader(source);
    return SmartFeedingLastExecutionDto(
      executionId: reader.optionalString('executionId') ?? '',
      status: reader.optionalString('status') ?? '',
      reason: reader.optionalString('reason') ?? '',
      planName: reader.optionalString('planName') ?? '',
      scheduledAtMilliseconds: _optionalUnixMillis(
        source['scheduledAt'],
        'scheduledAt',
      ),
      portion: reader.optionalInt('portion') ?? 0,
      weightGrams: reader.optionalDouble('weightGrams'),
    );
  }

  /// 设备域接口允许网关把 int64 序列化成 number，这里统一放宽数字字段。
  JsonReader _reader(Map<String, Object?> source) =>
      JsonReader(source, lenientNumbers: true, missingObjectListIsEmpty: false);
}

/// 可选 int64 毫秒时间戳：缺失 / 空串 / `"0"` 一律按「没有」处理（返回 null）。
///
/// 契约里 int64 是十进制字符串，但网关也可能直接序列化成 number；这里两种都接受，
/// 避免把一个未开通账号的 `"0"` 误判成契约错误。
int? _optionalUnixMillis(Object? raw, String key) {
  final parsed = switch (raw) {
    null => null,
    '' => null,
    String value => int.tryParse(value),
    int value => value,
    _ => null,
  };
  if (parsed == null || parsed == 0) return null;
  if (parsed < 0) {
    throw FormatException('$key must be a Unix milliseconds value.');
  }
  return parsed;
}
