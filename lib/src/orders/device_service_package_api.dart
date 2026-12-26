// 设备套餐台账接口契约（DTO 层）。
//
// 只做 HTTP path、query 参数与 JSON -> DTO 解析，不含业务语义；
// 契约见 `codex/api/service_gateway_api.md`（设备套餐台账按 license 查询）。
// 注意：protobuf int64 字段（`expiresAt`/`startAt`/`endAt`）在 JSON 中一律是
// 十进制字符串，需先 int.parse 再转 UTC DateTime；不要按 number 解析。

import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import 'device_service_package_models.dart';

/// 单条设备套餐记录 DTO。
final class DeviceServicePackageDto {
  const DeviceServicePackageDto({
    required this.packageId,
    required this.packageType,
    required this.status,
    required this.planCode,
    required this.startAt,
    required this.endAt,
  });

  final String packageId;
  final int packageType;
  final int status;
  final String planCode;
  final DateTime startAt;
  final DateTime endAt;

  DeviceServicePackage toDomain() => DeviceServicePackage(
    packageId: packageId,
    packageType: DeviceServicePackageType.fromValue(packageType),
    status: DeviceServicePackageStatus.fromValue(status),
    planCode: planCode,
    startAt: startAt,
    endAt: endAt,
  );
}

/// 设备套餐台账 DTO。
final class DeviceServicePackageLedgerDto {
  DeviceServicePackageLedgerDto({
    required this.license,
    required this.deviceId,
    required this.hasAllRoundAi,
    required this.hasAiAndCloud,
    required this.hasCloudPlayback,
    required this.expiresAt,
    required List<DeviceServicePackageDto> packages,
  }) : packages = List<DeviceServicePackageDto>.unmodifiable(packages);

  final String license;
  final String deviceId;
  final bool hasAllRoundAi;
  final bool hasAiAndCloud;
  final bool hasCloudPlayback;
  final DateTime? expiresAt;
  final List<DeviceServicePackageDto> packages;

  DeviceServicePackageLedger toDomain() {
    return DeviceServicePackageLedger(
      license: license,
      deviceId: deviceId,
      hasAllRoundAi: hasAllRoundAi,
      hasAiAndCloud: hasAiAndCloud,
      hasCloudPlayback: hasCloudPlayback,
      expiresAt: expiresAt,
      packages: packages.map((package) => package.toDomain()).toList(),
    );
  }
}

/// 可售法币设备套餐目录项 DTO
/// （`availablePackages[]` 与 `currentPackage` 同结构）。
final class DeviceServicePackageOfferDto {
  const DeviceServicePackageOfferDto({
    required this.packageId,
    required this.packageCode,
    required this.nameCode,
    required this.name,
    required this.description,
    required this.packageType,
    required this.serviceId,
    required this.cycleType,
    required this.retentionDays,
    required this.durationDays,
    required this.cloudPlaybackDays,
    required this.priceMinor,
    required this.originalPriceMinor,
    required this.currency,
    required this.badgeCode,
    required this.appleProductId,
  });

  final String packageId;
  final String packageCode;
  final String nameCode;
  final String name;
  final String description;
  final int packageType;
  final int serviceId;
  final int cycleType;
  final int retentionDays;
  final int durationDays;
  final int cloudPlaybackDays;

  /// 法币售价（分）；契约 int64，JSON 中为十进制字符串。
  final int priceMinor;

  /// 划线原价（分）；`0` 表示不展示划线价。
  final int originalPriceMinor;

  final String currency;
  final String badgeCode;
  final String appleProductId;

  DeviceServicePackageOffer toDomain() => DeviceServicePackageOffer(
    packageId: packageId,
    packageCode: packageCode,
    nameCode: nameCode,
    name: name,
    description: description,
    packageType: DeviceServicePackageType.fromValue(packageType),
    serviceId: serviceId,
    cycleType: DeviceServicePackageCycleType.fromValue(cycleType),
    retentionDays: retentionDays,
    durationDays: durationDays,
    cloudPlaybackDays: cloudPlaybackDays,
    priceMinor: priceMinor,
    originalPriceMinor: originalPriceMinor,
    currency: currency,
    badgeCode: badgeCode,
    appleProductId: appleProductId,
  );
}

/// 设备云服务目录与开通状态 DTO。
final class DeviceServicePackageCatalogDto {
  DeviceServicePackageCatalogDto({
    required this.deviceId,
    required this.currentPackage,
    required this.expiresAt,
    required List<DeviceServicePackageOfferDto> availablePackages,
    required this.applePayEnabled,
  }) : availablePackages = List<DeviceServicePackageOfferDto>.unmodifiable(
         availablePackages,
       );

  final String deviceId;
  final DeviceServicePackageOfferDto? currentPackage;
  final DateTime? expiresAt;
  final List<DeviceServicePackageOfferDto> availablePackages;
  final bool applePayEnabled;

  DeviceServicePackageCatalog toDomain() {
    return DeviceServicePackageCatalog(
      deviceId: deviceId,
      currentPackage: currentPackage?.toDomain(),
      expiresAt: expiresAt,
      availablePackages: availablePackages
          .map((offer) => offer.toDomain())
          .toList(growable: false),
      applePayEnabled: applePayEnabled,
    );
  }
}

/// 设备套餐台账接口客户端（GET，无副作用）。
final class DeviceServicePackageApi {
  const DeviceServicePackageApi(this._client);

  static const servicePackagesPath =
      '/furball_home/orders/devices/service_packages';

  /// 单个设备的云服务目录与开通状态路径：
  /// `GET /furball_home/orders/devices/{deviceId}/service_packages`。
  static String deviceServicePackagesPath(String deviceId) =>
      '/furball_home/orders/devices/${Uri.encodeComponent(deviceId.trim())}'
      '/service_packages';

  final AuthenticatedApiClient _client;

  /// 按物理设备 license 查询当前设备套餐台账。
  Future<DeviceServicePackageLedgerDto> getServicePackages({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      servicePackagesPath,
      query: <String, String>{'license': license.trim()},
      cancellation: cancellation,
    );
    final reader = _DeviceServicePackageJsonReader(response);
    final rawPackages = reader.source['packages'];
    if (rawPackages is! List) {
      throw const FormatException('packages must be an array.');
    }
    final packages = rawPackages
        .map((item) {
          if (item is! Map) {
            throw const FormatException('packages must contain objects.');
          }
          return _parsePackage(
            _DeviceServicePackageJsonReader(
              item.map((key, value) => MapEntry(key.toString(), value)),
            ),
          );
        })
        .toList(growable: false);
    return DeviceServicePackageLedgerDto(
      license: reader.requiredString('license'),
      deviceId: reader.protoString('deviceId'),
      hasAllRoundAi: reader.requiredBool('hasAllRoundAi'),
      hasAiAndCloud: reader.requiredBool('hasAiAndCloud'),
      hasCloudPlayback: reader.requiredBool('hasCloudPlayback'),
      expiresAt: reader.optionalUnixDateTime('expiresAt'),
      packages: packages,
    );
  }

  /// 查询单个设备的法币云服务目录与开通状态
  /// （`GET /furball_home/orders/devices/{deviceId}/service_packages`）。
  ///
  /// `deviceId` 是**用户设备关系 ID**（不是 license）；调用方若手上只有 license，
  /// 需先用 `getServicePackages(license:)` 换出 `deviceId`。
  Future<DeviceServicePackageCatalogDto> getDeviceServicePackageCatalog({
    required String deviceId,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      deviceServicePackagesPath(deviceId),
      cancellation: cancellation,
    );
    return parseDeviceServicePackageCatalog(response);
  }
}

/// 把网关 JSON 解析成设备云服务目录 DTO。
///
/// 提成公开纯函数是为了让契约解析（尤其 int64 的十进制字符串编码、
/// `applePayEnabled` 缺省、空目录）能脱网做回归测试——这一段此前没有任何覆盖。
///
/// 契约见 `codex/api/service_gateway_api.md` §8.16.1。
DeviceServicePackageCatalogDto parseDeviceServicePackageCatalog(
  Map<String, Object?> source,
) {
  final reader = _DeviceServicePackageJsonReader(source);
  final rawPackages = reader.source['availablePackages'];
  if (rawPackages is! List) {
    throw const FormatException('availablePackages must be an array.');
  }
  final offers = rawPackages
      .map((item) {
        if (item is! Map) {
          throw const FormatException(
            'availablePackages must contain objects.',
          );
        }
        return _parseOffer(
          _DeviceServicePackageJsonReader(
            item.map((key, value) => MapEntry(key.toString(), value)),
          ),
        );
      })
      .toList(growable: false);
  final current = reader.optionalObject('currentPackage');
  return DeviceServicePackageCatalogDto(
    deviceId: reader.protoString('deviceId'),
    currentPackage: current == null
        ? null
        : _parseOffer(_DeviceServicePackageJsonReader(current)),
    expiresAt: reader.optionalUnixDateTime('expiresAt'),
    availablePackages: offers,
    // 旧服务端可能不下发该字段：缺省按 false（与会员中心、毛球增购同口径），
    // 名单外账号/未启用白名单时不展示任何内购入口。
    applePayEnabled: reader.optionalBool('applePayEnabled'),
  );
}

/// 解析单条设备云服务套餐。
///
/// `availablePackages[]`、`currentPackage` 与法币下单响应里的 `package` 三处
/// **同结构**，共用这一份字段映射，避免三份实现各自漂移。
DeviceServicePackageOfferDto parseDeviceServicePackageOffer(
  Map<String, Object?> source,
) => _parseOffer(_DeviceServicePackageJsonReader(source));

DeviceServicePackageOfferDto _parseOffer(
  _DeviceServicePackageJsonReader reader,
) {
  return DeviceServicePackageOfferDto(
    packageId: reader.requiredString('packageId'),
    packageCode: reader.protoString('packageCode'),
    nameCode: reader.protoString('nameCode'),
    name: reader.protoString('name'),
    description: reader.protoString('description'),
    packageType: reader.requiredInt('packageType'),
    serviceId: reader.optionalInt('serviceId'),
    cycleType: reader.optionalInt('cycleType'),
    retentionDays: reader.optionalInt('retentionDays'),
    durationDays: reader.optionalInt('durationDays'),
    cloudPlaybackDays: reader.optionalInt('cloudPlaybackDays'),
    priceMinor: reader.requiredInt64('priceMinor'),
    originalPriceMinor: reader.optionalInt64('originalPriceMinor'),
    currency: reader.protoString('currency'),
    badgeCode: reader.protoString('badgeCode'),
    appleProductId: reader.protoString('appleProductId'),
  );
}

DeviceServicePackageDto _parsePackage(_DeviceServicePackageJsonReader reader) {
  return DeviceServicePackageDto(
    packageId: reader.protoString('packageId'),
    packageType: reader.requiredInt('packageType'),
    status: reader.requiredInt('status'),
    planCode: reader.protoString('planCode'),
    startAt: reader.requiredUnixDateTime('startAt'),
    endAt: reader.requiredUnixDateTime('endAt'),
  );
}

final class _DeviceServicePackageJsonReader {
  const _DeviceServicePackageJsonReader(this.source);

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

  bool requiredBool(String key) {
    final value = source[key];
    if (value is! bool) throw FormatException('$key must be a boolean.');
    return value;
  }

  /// protobuf int64 经 Gateway JSON 编码为十进制字符串，解析成 UTC DateTime。
  DateTime requiredUnixDateTime(String key) {
    final value = source[key];
    if (value is! String) {
      throw FormatException('$key must be a Unix milliseconds string.');
    }
    final milliseconds = int.tryParse(value);
    if (milliseconds == null || milliseconds <= 0) {
      throw FormatException('$key must be a Unix milliseconds string.');
    }
    return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
  }

  /// 可选 Unix 毫秒；`null`/空串/`"0"` 表示不存在。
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

  /// 可选 int32；缺省按 0（目录中大量字段对非本类套餐固定为 0）。
  int optionalInt(String key) {
    final value = source[key];
    if (value == null) return 0;
    if (value is! int) throw FormatException('$key must be an integer.');
    return value;
  }

  /// 可选 bool；缺省按 false（与会员中心、毛球增购的 `applePayEnabled` 同口径，
  /// 旧服务端未下发时不展示任何内购入口）。
  bool optionalBool(String key) {
    final value = source[key];
    if (value == null) return false;
    if (value is! bool) throw FormatException('$key must be a boolean.');
    return value;
  }

  /// 必填 int64：契约下 JSON 为十进制字符串（与 `orders_api` 的
  /// `JsonReader.requiredInt64` 同口径，不做 lenient number 兼容）。
  int requiredInt64(String key) {
    final value = source[key];
    if (value is! String) {
      throw FormatException('$key must be an int64 string.');
    }
    final parsed = int.tryParse(value);
    if (parsed == null) throw FormatException('$key must be an int64 string.');
    return parsed;
  }

  /// 可选 int64；缺省或不可解析按 0（`originalPriceMinor` 为 0 表示不展示划线价）。
  int optionalInt64(String key) {
    final value = source[key];
    if (value == null) return 0;
    if (value is! String) {
      throw FormatException('$key must be an int64 string.');
    }
    return int.tryParse(value) ?? 0;
  }

  /// 可选嵌套对象；缺省返回 `null`。
  Map<String, Object?>? optionalObject(String key) {
    final value = source[key];
    if (value == null) return null;
    if (value is! Map) throw FormatException('$key must be an object.');
    return value.map((entryKey, entryValue) {
      return MapEntry(entryKey.toString(), entryValue);
    });
  }
}
