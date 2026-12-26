// 毛球摄像机云台（PTZ）接口（DTO 层）。
//
// 只做 HTTP path、JSON -> DTO 解析，不含业务语义；
// 契约见服务端 `docs/ptz_control_app_api.md`（2026-08-21）。
// 注意：`operatedAt` 是 protobuf int64 编码成的十进制字符串，必须按字符串解析。

import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import 'camera_ptz_models.dart';

/// 云台指令（StartPTZ / StopPTZ）成功响应 DTO。
final class CameraPtzCommandDto {
  const CameraPtzCommandDto({
    required this.license,
    required this.operatedAt,
    this.direction,
    this.speed,
  });

  /// 目标摄像机物理设备标识。
  final String license;

  /// 服务端受理指令时刻（Unix 毫秒，来自 int64 字符串）。
  final DateTime operatedAt;

  /// 本次下发的方向枚举名（仅 StartPTZ 响应回显）。
  final CameraPtzDirection? direction;

  /// 本次实际下发的速度档位（仅 StartPTZ 响应回显）。
  final int? speed;

  CameraPtzCommandResult toDomain() => CameraPtzCommandResult(
    license: license,
    operatedAt: operatedAt,
    direction: direction,
    speed: speed,
  );
}

final class CameraPtzApi {
  const CameraPtzApi(this._client);

  /// 服务端同步等待设备回复最多 5 秒，客户端超时建议 8~10 秒；这里取 10 秒。
  static const timeout = Duration(seconds: 10);

  final AuthenticatedApiClient _client;

  /// 开始移动 StartPTZ。
  Future<CameraPtzCommandDto> start({
    required String deviceId,
    required CameraPtzDirection direction,
    int speed = 1,
    RequestCancellation? cancellation,
  }) async {
    final path = _devicePath(deviceId, 'start');
    if (speed < 0) {
      throw ArgumentError.value(speed, 'speed', 'Must not be negative.');
    }
    final response = await _client.postJson(
      path,
      <String, Object?>{'direction': direction.apiName, 'speed': speed},
      timeout: timeout,
      cancellation: cancellation,
    );
    return _parseCommand(response, expectedDirection: direction.apiName);
  }

  /// 停止移动 StopPTZ（幂等，重复调用安全）。
  Future<CameraPtzCommandDto> stop({
    required String deviceId,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      _devicePath(deviceId, 'stop'),
      const <String, Object?>{},
      timeout: timeout,
      cancellation: cancellation,
    );
    return _parseCommand(response);
  }

  String _devicePath(String deviceId, String action) {
    final trimmed = deviceId.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(deviceId, 'deviceId', 'Must not be empty.');
    }
    return '/furball_home/devices/items/$trimmed/ptz/$action';
  }

  CameraPtzCommandDto _parseCommand(
    Map<String, Object?> response, {
    String? expectedDirection,
  }) {
    final license = response['license'];
    if (license is! String || license.trim().isEmpty) {
      throw const FormatException('license must be a non-empty string.');
    }
    final operatedAt = response['operatedAt'];
    if (operatedAt is! String) {
      throw const FormatException('operatedAt must be an int64 string.');
    }
    final operatedAtMs = int.tryParse(operatedAt);
    if (operatedAtMs == null || operatedAtMs < 0) {
      throw const FormatException('operatedAt must be an int64 string.');
    }

    CameraPtzDirection? direction;
    final rawDirection = response['direction'];
    if (rawDirection is String) {
      direction = _parseDirection(rawDirection);
    } else if (expectedDirection != null) {
      direction = _parseDirection(expectedDirection);
    }

    final rawSpeed = response['speed'];
    final speed = rawSpeed is int
        ? rawSpeed
        : (rawSpeed is num ? rawSpeed.toInt() : null);
    if (speed != null && speed < 0) {
      throw const FormatException('speed must not be negative.');
    }

    return CameraPtzCommandDto(
      license: license,
      operatedAt: DateTime.fromMillisecondsSinceEpoch(
        operatedAtMs,
        isUtc: true,
      ),
      direction: direction,
      speed: speed,
    );
  }

  CameraPtzDirection _parseDirection(String raw) {
    for (final value in CameraPtzDirection.values) {
      if (value.apiName == raw) return value;
    }
    throw FormatException('direction must be a known PTZ direction: $raw');
  }
}
