// 「日常护理」奖励领取接口（一期接口 12）。
//
// `POST /furball_home/users/pets/{petId}/care/rewards/claim`
// body `{kind:uint32(1..6), date?:""}`，返回 `{claimed, creditedPoints, balance, claimedAt}`。
//
// 与「每日必做」不同，这条回包**不带刷新后的护理记录**：领取成功后客户端只把
// 「这一步已领」记进本会话台账（护理记录仍由记录页 / 任务中心各自刷新，见
// `pet_care_providers.dart`），不发第二次请求。

import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';

/// 一次护理奖励领取的结果。
final class PetCareRewardClaimDto {
  const PetCareRewardClaimDto({
    required this.claimed,
    required this.creditedPoints,
    required this.balance,
    required this.claimedAt,
  });

  /// 服务端本次是否**真实入账**。
  ///
  /// `false` 表示此前已经领过、本次是幂等回放；响应仍会带首次
  /// `creditedPoints` / `claimedAt`。未达成会直接返回
  /// `USER_CARE_REWARD_NOT_ELIGIBLE`，不会走到这个 200 响应。
  final bool claimed;
  final int creditedPoints;
  final int balance;

  /// 首次入账时刻（Unix 毫秒字符串）；空串 = 未下发。
  final String claimedAt;
}

/// 护理奖励接口客户端。
final class PetCareRewardApi {
  const PetCareRewardApi(this._client);

  static const pathPrefix = '/furball_home/users/pets';

  final AuthenticatedApiClient _client;

  /// `POST /furball_home/users/pets/{petId}/care/rewards/claim`
  ///
  /// [kind] 为契约的 1..6（洗澡 / 梳毛 / 洗耳 / 洗牙 / 剪指甲 / 驱虫），与
  /// `PetCareKind` 的声明顺序一致（映射见 `petCareKindRewardValue`）。
  /// [date] 为空串表示「业务时区今天」，由服务端判定。
  Future<PetCareRewardClaimDto> claim({
    required String petId,
    required int kind,
    String date = '',
    RequestCancellation? cancellation,
  }) async {
    final trimmedPetId = petId.trim();
    if (trimmedPetId.isEmpty) {
      throw ArgumentError.value(petId, 'petId', 'Must not be empty.');
    }
    if (kind < 1 || kind > 6) {
      throw ArgumentError.value(kind, 'kind', 'Must be in 1..6.');
    }
    final trimmedDate = date.trim();
    final response = await _client.postJson(
      '$pathPrefix/${Uri.encodeComponent(trimmedPetId)}/care/rewards/claim',
      <String, Object?>{
        'kind': kind,
        if (trimmedDate.isNotEmpty) 'date': trimmedDate,
      },
      cancellation: cancellation,
    );
    final reader = JsonReader(response, lenientNumbers: true);
    return PetCareRewardClaimDto(
      claimed: reader.optionalBool('claimed') ?? false,
      creditedPoints: _decimalInt(reader, 'creditedPoints'),
      balance: _decimalInt(reader, 'balance'),
      claimedAt: reader.optionalString('claimedAt') ?? '',
    );
  }
}

/// 金额 / 积分字段：契约是 Decimal 字符串，同时容忍数字；缺失按 0。
int _decimalInt(JsonReader reader, String key) {
  final raw = reader.source[key];
  if (raw == null) return 0;
  if (raw is int) return raw;
  if (raw is String) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 0;
    final parsed = int.tryParse(trimmed);
    if (parsed != null) return parsed;
    final asDouble = double.tryParse(trimmed);
    if (asDouble != null) return asDouble.round();
  }
  throw FormatException('$key must be a decimal string.');
}
