// 项圈体表温度接口（DTO 层）。
//
// 只做 HTTP path 与 JSON -> 领域模型解析；业务语义（四态展示 / 失败文案）
// 在 repository 与页面层。显式约定：
//   - `license` 是设备物理标识（不是 deviceId），响应原样回显；
//   - `celsius` 是 JSON number（double，摄氏度），按 number 解析、保留原始精度；
//   - `alarmState` 是字符串（`normal` / `high`），缺省按 `normal`；
//   - `reportedAt` 是 protobuf int64 的十进制字符串（Unix 毫秒），必须显式
//     字符串 → int 解析，不能按 number 解析；
//   - `hasData=false` 时 HTTP 仍为 200，客户端必须先判断 hasData 再看其余字段。

import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';
import 'device_temperature_models.dart';

/// 项圈体表温度响应（`GET /furball_home/devices/items/{license}/temperature`）。
///
/// 从未上报过体表温度时 HTTP 仍为 200，`hasData=false`、`celsius=0`、
/// `alarmState="normal"`、`reportedAt="0"`，客户端必须先判断 [hasData]，
/// 不得把「无数据」当错误或展示 0 ℃。
final class CollarTemperatureDto {
  const CollarTemperatureDto({
    required this.license,
    required this.hasData,
    required this.celsius,
    required this.alarmState,
    required this.reportedAtMilliseconds,
  });

  final String license;
  final bool hasData;

  /// 体表温度，单位摄氏度（℃），保留接口原始精度。
  final double celsius;

  /// 设备当前告警态：`normal` 或 `high`。
  final String alarmState;

  final int reportedAtMilliseconds;

  CollarTemperature toDomain() => CollarTemperature(
    license: license,
    hasData: hasData,
    celsius: celsius,
    alarmState: collarTemperatureAlarmStateFromApi(alarmState),
    reportedAtMilliseconds: reportedAtMilliseconds,
  );
}

final class CollarTemperatureApi {
  const CollarTemperatureApi(this._client);

  static const deviceItemsPathPrefix = '/furball_home/devices/items';

  final AuthenticatedApiClient _client;

  /// 按 license 查询项圈体表温度（只读，无副作用，不需要幂等键）。
  ///
  /// 只认设备物理标识 [license]（不是 deviceId），且只有项圈可调用：
  /// 其它类型设备服务端返回 409 `DEVICE_TYPE_MISMATCH`。
  /// 设备从未上报过体表温度时 HTTP 仍为 200 且 `hasData=false`。
  Future<CollarTemperatureDto> getTemperature({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final trimmedLicense = license.trim();
    if (trimmedLicense.isEmpty) {
      throw ArgumentError.value(license, 'license', 'Must not be empty.');
    }
    final response = await _client.getJson(
      '$deviceItemsPathPrefix/${Uri.encodeComponent(trimmedLicense)}'
      '/temperature',
      cancellation: cancellation,
    );
    final reader = JsonReader(response);
    final echoedLicense = reader.optionalString('license') ?? trimmedLicense;
    return CollarTemperatureDto(
      license: echoedLicense,
      hasData: reader.requiredBool('hasData'),
      celsius: reader.requiredDouble('celsius'),
      alarmState: reader.optionalString('alarmState') ?? 'normal',
      reportedAtMilliseconds: reader.requiredInt64('reportedAt'),
    );
  }
}
