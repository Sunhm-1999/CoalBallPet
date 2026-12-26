// 毛球「全能 AI」开通接口契约（DTO 层）。
//
// 只做 HTTP path、query/body 参数与 JSON -> DTO 解析，不含业务语义；
// 契约见 `docs/全能AI链路接口契约.md`（2026-08-27，后端已落地为真实逻辑）。
// 注意：protobuf int64 字段在 JSON 中一律是字符串，需先 int.parse。

import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import 'ai_service_models.dart';

/// 全能 AI 套餐目录项 DTO。
final class AiServicePackageDto {
  const AiServicePackageDto({
    required this.planCode,
    required this.serviceId,
    required this.name,
    required this.cycleLabel,
    required this.durationDays,
    required this.costPoints,
    required this.originalPricePoints,
    required this.autoRenew,
    required this.label,
    required this.discountLabel,
    this.discountBasisPoints = 10000,
    this.payableCostPoints = 0,
  });

  final String planCode;
  final int serviceId;
  final String name;
  final String cycleLabel;
  final int durationDays;
  final int costPoints;
  final int originalPricePoints;
  final bool autoRenew;
  final String label;
  final String discountLabel;

  /// 当前会员档位的兑换折扣基点，10000 表示不打折；服务端未下发时保持默认。
  final int discountBasisPoints;

  /// 当前会员档位折后实扣毛球数；服务端未下发时为 0（domain 层兜底原价）。
  final int payableCostPoints;

  AiServicePackage toDomain() => AiServicePackage(
    planCode: planCode,
    serviceId: serviceId,
    name: name,
    cycleLabel: cycleLabel,
    durationDays: durationDays,
    costPoints: costPoints,
    originalPricePoints: originalPricePoints,
    autoRenew: autoRenew,
    label: label,
    discountLabel: discountLabel,
    discountBasisPoints: discountBasisPoints,
    payableCostPoints: payableCostPoints,
  );
}

/// 设备 AI 权益状态 DTO。
final class AiServiceDeviceStateDto {
  const AiServiceDeviceStateDto({
    required this.deviceId,
    required this.hasAllRoundAi,
    required this.hasAiAndCloud,
  });

  final String deviceId;
  final bool hasAllRoundAi;
  final bool hasAiAndCloud;

  AiServiceDeviceState toDomain() => AiServiceDeviceState(
    deviceId: deviceId,
    hasAllRoundAi: hasAllRoundAi,
    hasAiAndCloud: hasAiAndCloud,
  );
}

/// 全能 AI 开通页概览 DTO。
final class AiServiceOverviewDto {
  AiServiceOverviewDto({
    required this.balance,
    required List<AiServicePackageDto> packages,
    this.deviceState,
  }) : packages = List<AiServicePackageDto>.unmodifiable(packages);

  final int balance;
  final List<AiServicePackageDto> packages;
  final AiServiceDeviceStateDto? deviceState;

  AiServiceOverview toDomain() {
    return AiServiceOverview(
      balance: balance,
      packages: packages.map((package) => package.toDomain()).toList(),
      deviceState: deviceState?.toDomain(),
    );
  }
}

/// 开通全能 AI 结果 DTO。
final class AiServiceActivationResultDto {
  const AiServiceActivationResultDto({
    required this.packageId,
    required this.planCode,
    required this.costPoints,
    required this.balance,
    required this.startAt,
    required this.endAt,
    required this.autoRenew,
  });

  final String packageId;
  final String planCode;
  final int costPoints;
  final int balance;
  final DateTime? startAt;
  final DateTime? endAt;
  final bool autoRenew;

  AiServiceActivationResult toDomain() => AiServiceActivationResult(
    packageId: packageId,
    planCode: planCode,
    costPoints: costPoints,
    balance: balance,
    startAt: startAt,
    endAt: endAt,
    autoRenew: autoRenew,
  );
}

/// 「全能 AI」开通接口客户端（HTTP 契约，Mock 后端阶段不调用）。
final class AiServiceApi {
  const AiServiceApi(this._client);

  static const overviewPath = '/furball_home/orders/ai_service';
  static const activatePath = '/furball_home/orders/ai_service/activate';

  final AuthenticatedApiClient _client;

  /// 开通页概览：余额 + 套餐目录 + 设备状态。
  Future<AiServiceOverviewDto> getOverview({
    required String license,
    required String deviceId,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      overviewPath,
      query: <String, String>{
        'license': license.trim(),
        'deviceId': deviceId.trim(),
      },
      cancellation: cancellation,
    );
    final reader = _AiServiceJsonReader(response);
    final rawPlans = reader.source['plans'];
    if (rawPlans is! List) {
      throw const FormatException('plans must be an array.');
    }
    final plans = rawPlans
        .map((item) {
          if (item is! Map) {
            throw const FormatException('plans must contain objects.');
          }
          return _parsePackage(
            _AiServiceJsonReader(
              item.map((key, value) => MapEntry(key.toString(), value)),
            ),
          );
        })
        .toList(growable: false);
    return AiServiceOverviewDto(
      balance: reader.requiredInt64('balance'),
      packages: plans,
      deviceState: _parseDeviceState(reader),
    );
  }

  /// 开通全能 AI（毛球余额扣费，幂等键由仓库生成）。
  Future<AiServiceActivationResultDto> activate({
    required String deviceId,
    required String planCode,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(activatePath, <String, Object?>{
      'deviceId': deviceId.trim(),
      'planCode': planCode,
      'idempotencyKey': idempotencyKey,
    }, cancellation: cancellation);
    final reader = _AiServiceJsonReader(response);
    return AiServiceActivationResultDto(
      packageId: reader.requiredString('packageId'),
      planCode: reader.requiredString('planCode'),
      costPoints: reader.requiredInt64('costPoints'),
      balance: reader.requiredInt64('balance'),
      startAt: reader.optionalUnixDateTime('startAt'),
      endAt: reader.optionalUnixDateTime('endAt'),
      autoRenew: reader.requiredBool('autoRenew'),
    );
  }
}

AiServicePackageDto _parsePackage(_AiServiceJsonReader reader) {
  return AiServicePackageDto(
    planCode: reader.requiredString('planCode'),
    serviceId: reader.requiredInt('serviceId'),
    name: reader.requiredString('name'),
    cycleLabel: reader.requiredString('cycleLabel'),
    durationDays: reader.requiredInt('durationDays'),
    costPoints: reader.requiredInt64('costPoints'),
    originalPricePoints: reader.requiredInt64('originalPricePoints'),
    autoRenew: reader.requiredBool('autoRenew'),
    label: reader.protoString('label'),
    discountLabel: reader.protoString('discountLabel'),
    discountBasisPoints: reader.optionalInt('discountBasisPoints') ?? 10000,
    payableCostPoints: reader.optionalInt64('payableCostPoints') ?? 0,
  );
}

AiServiceDeviceStateDto? _parseDeviceState(_AiServiceJsonReader reader) {
  final raw = reader.source['deviceState'];
  if (raw is! Map) return null;
  final deviceReader = _AiServiceJsonReader(
    raw.map((key, value) => MapEntry(key.toString(), value)),
  );
  return AiServiceDeviceStateDto(
    deviceId: deviceReader.protoString('deviceId'),
    hasAllRoundAi: deviceReader.requiredBool('hasAllRoundAi'),
    hasAiAndCloud: deviceReader.requiredBool('hasAiAndCloud'),
  );
}

final class _AiServiceJsonReader {
  const _AiServiceJsonReader(this.source);

  final Map<String, Object?> source;

  String requiredString(String key) {
    final value = source[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('$key must be a non-empty string.');
    }
    return value;
  }

  String protoString(String key) {
    final value = source[key];
    if (value == null) return '';
    if (value is! String) throw FormatException('$key must be a string.');
    return value;
  }

  int requiredInt(String key) {
    final value = source[key];
    if (value is! int) throw FormatException('$key must be an integer.');
    return value;
  }

  int? optionalInt(String key) {
    final value = source[key];
    if (value == null) return null;
    if (value is! int) throw FormatException('$key must be an integer.');
    return value;
  }

  /// protobuf int64 经 Gateway JSON 编码为十进制字符串，需先解析再转 int。
  int requiredInt64(String key) {
    final value = source[key];
    if (value is! String) {
      throw FormatException('$key must be an int64 string.');
    }
    final parsed = int.tryParse(value);
    if (parsed == null) throw FormatException('$key must be an int64 string.');
    return parsed;
  }

  /// 可选的 protobuf int64 字段（十进制字符串）；缺失或空串返回 null。
  int? optionalInt64(String key) {
    final value = source[key];
    if (value == null || value == '') return null;
    if (value is! String) {
      throw FormatException('$key must be an int64 string.');
    }
    final parsed = int.tryParse(value);
    if (parsed == null) throw FormatException('$key must be an int64 string.');
    return parsed;
  }

  bool requiredBool(String key) {
    final value = source[key];
    if (value is! bool) throw FormatException('$key must be a boolean.');
    return value;
  }

  DateTime? optionalUnixDateTime(String key) {
    final value = source[key];
    if (value == null || value == '' || value == '0') return null;
    if (value is! String) {
      throw FormatException('$key must be a Unix milliseconds string.');
    }
    final milliseconds = int.tryParse(value);
    if (milliseconds == null || milliseconds < 0) {
      throw FormatException('$key must be a Unix milliseconds string.');
    }
    return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
  }
}
