/// device-gateway 下行接口（立即喂食等物模型指令）。
///
/// 与 `service_gateway`（`/coalballpet/...` 业务接口）不同，本文件走设备侧网关：
///
/// 1. `POST /coalballpet/auth/device-access-token`：用设备身份（`UserID`/`CompanyID`/
///    `ProductID`/`License`）换取设备 accessToken；
/// 2. `POST /coalballpet/device/publish/setThing`：带设备 accessToken 下发物模型指令
///    （立即喂食为 `FuncName=ManualFeed`，Body `Portion`），同步等待设备
///    `set_thing_reply` 后返回 `Code`/`ErrMsg`。
///
/// 因此立即喂食不需要服务端命令队列与幂等键：一次点击就是一次真实下行。
/// 契约见 `docs/voice-talk-ptt.md` 第 4 节（字段大小写敏感）与
/// `codex/api/service_gateway_api.md` 设备网关章节。
library;

import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';

/// 设备 accessToken 换取结果。
final class DeviceAccessToken {
  const DeviceAccessToken({
    required this.accessToken,
    required this.expiresInSeconds,
  });

  final String accessToken;

  /// 服务端下发的有效期（秒）；为 0 时调用方不做缓存。
  final int expiresInSeconds;
}

/// `setThing` 的设备回复（已透传设备 `set_thing_reply` 语义）。
final class DeviceSetThingReply {
  const DeviceSetThingReply({
    required this.code,
    this.seqId,
    this.funcName,
    this.errorMessage,
  });

  /// `0` 表示设备已受理并返回成功。
  final int code;

  final String? seqId;
  final String? funcName;
  final String? errorMessage;

  bool get accepted => code == 0;
}

/// device-gateway 两条下行接口的最小 DTO 实现。
final class DeviceGatewayApi {
  const DeviceGatewayApi(this._client);

  static const issueDeviceAccessTokenPath =
      '/coalballpet/auth/device-access-token';
  static const setThingPath = '/coalballpet/device/publish/setThing';

  final ApiClient _client;

  /// 换取设备 accessToken；请求字段按 device-gateway 契约使用大写驼峰。
  Future<DeviceAccessToken> issueDeviceAccessToken({
    required String userId,
    required String companyId,
    required String productId,
    required String license,
    RequestCancellation? cancellation,
    Duration? timeout,
  }) async {
    final response = await _client.postJson(
      issueDeviceAccessTokenPath,
      <String, Object?>{
        'UserID': _requiredSegment(userId, 'UserID'),
        'CompanyID': _requiredSegment(companyId, 'CompanyID'),
        'ProductID': _requiredSegment(productId, 'ProductID'),
        'License': _requiredSegment(license, 'License'),
      },
      cancellation: cancellation,
      timeout: timeout,
    );
    final reader = JsonReader(response, lenientNumbers: true);
    return DeviceAccessToken(
      accessToken: reader.requiredString('AccessToken'),
      expiresInSeconds: reader.requiredInt('ExpiresIn'),
    );
  }

  /// 下发一次 `setThing` 指令并同步等待设备回复。
  Future<DeviceSetThingReply> setThing({
    required String deviceAccessToken,
    required String companyId,
    required String productId,
    required String license,
    required String seqId,
    required String funcName,
    required Map<String, Object?> data,
    required int timeoutMs,
    RequestCancellation? cancellation,
    Duration? timeout,
  }) async {
    final response = await _client.postJson(
      setThingPath,
      <String, Object?>{
        'CompanyId': _requiredSegment(companyId, 'CompanyId'),
        'ProductId': _requiredSegment(productId, 'ProductId'),
        'License': _requiredSegment(license, 'License'),
        'SeqId': _requiredSegment(seqId, 'SeqId'),
        'FuncName': _requiredSegment(funcName, 'FuncName'),
        'Data': data,
        'TimeoutMs': timeoutMs,
      },
      headers: <String, String>{
        'Authorization':
            'Bearer ${_requiredSegment(deviceAccessToken, 'deviceAccessToken')}',
      },
      cancellation: cancellation,
      timeout: timeout,
    );
    final reader = JsonReader(response, lenientNumbers: true);
    return DeviceSetThingReply(
      code: reader.requiredInt('Code'),
      seqId: reader.optionalString('SeqId'),
      funcName: reader.optionalString('FuncName'),
      errorMessage: reader.optionalString('ErrMsg'),
    );
  }

  static String _requiredSegment(String value, String field) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(value, field, 'Must not be empty.');
    }
    return trimmed;
  }
}
