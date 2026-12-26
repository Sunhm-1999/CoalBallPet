// 设备套餐台账数据源。
//
// 生产装配走 [RemoteDeviceServicePackageRepository]（后端已实现，契约见
// `codex/api/service_gateway_api.md`）；Mock 实现保留供预览与测试使用。
// 该接口是设备权益（全能 AI / 云回看 / 套餐列表 / 到期时间）的唯一真实来源，
// 页面/控制器只消费 [DeviceServicePackageLedger]，不在本地重算开通状态。

import '../auth/session_store.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'device_service_package_api.dart';
import 'device_service_package_models.dart';
import 'orders_repository.dart';

/// 设备套餐台账查询能力（GET，无副作用）。
abstract interface class DeviceServicePackageRepository {
  /// 按物理设备 license 查询当前设备套餐台账。
  Future<OrdersResult<DeviceServicePackageLedger>> getServicePackages({
    required String license,
    RequestCancellation? cancellation,
  });

  /// 查询单个设备的**法币**云服务目录与开通状态
  /// （`GET /furball_home/orders/devices/{deviceId}/service_packages`）。
  ///
  /// [deviceId] 是用户设备关系 ID（**不是** license）：调用方手上只有 license 时，
  /// 先用 [getServicePackages] 换出 `deviceId` 再调用本方法。
  /// 目录项的名称、价格、周期、角标与 App Store 商品 ID 全部以服务端为准，
  /// 客户端不本地硬编码（含兜底目录，见 `devices_cloud_service_widgets.dart`）。
  Future<OrdersResult<DeviceServicePackageCatalog>> getServicePackageCatalog({
    required String deviceId,
    RequestCancellation? cancellation,
  });
}

/// 真实后端实现（契约见 `codex/api/service_gateway_api.md`）。
final class RemoteDeviceServicePackageRepository
    implements DeviceServicePackageRepository {
  const RemoteDeviceServicePackageRepository(this._api);

  final DeviceServicePackageApi _api;

  @override
  Future<OrdersResult<DeviceServicePackageLedger>> getServicePackages({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    try {
      final dto = await _api.getServicePackages(
        license: license,
        cancellation: cancellation,
      );
      return OrdersSucceeded<DeviceServicePackageLedger>(dto.toDomain());
    } on ApiException catch (error, stackTrace) {
      return OrdersFailed<DeviceServicePackageLedger>(
        _mapApiFailure(error, stackTrace),
      );
    } on FormatException catch (error, stackTrace) {
      return OrdersFailed<DeviceServicePackageLedger>(
        OrdersFailure(
          kind: OrdersFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on SessionStoreException catch (error) {
      return OrdersFailed<DeviceServicePackageLedger>(
        OrdersFailure(
          kind: OrdersFailureKind.sessionStorage,
          cause: error.cause,
          stackTrace: error.stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return OrdersFailed<DeviceServicePackageLedger>(
        OrdersFailure(
          kind: OrdersFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  @override
  Future<OrdersResult<DeviceServicePackageCatalog>> getServicePackageCatalog({
    required String deviceId,
    RequestCancellation? cancellation,
  }) async {
    try {
      final dto = await _api.getDeviceServicePackageCatalog(
        deviceId: deviceId,
        cancellation: cancellation,
      );
      return OrdersSucceeded<DeviceServicePackageCatalog>(dto.toDomain());
    } on ApiException catch (error, stackTrace) {
      return OrdersFailed<DeviceServicePackageCatalog>(
        _mapApiFailure(error, stackTrace),
      );
    } on FormatException catch (error, stackTrace) {
      return OrdersFailed<DeviceServicePackageCatalog>(
        OrdersFailure(
          kind: OrdersFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on SessionStoreException catch (error) {
      return OrdersFailed<DeviceServicePackageCatalog>(
        OrdersFailure(
          kind: OrdersFailureKind.sessionStorage,
          cause: error.cause,
          stackTrace: error.stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return OrdersFailed<DeviceServicePackageCatalog>(
        OrdersFailure(
          kind: OrdersFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  OrdersFailure _mapApiFailure(ApiException error, StackTrace stackTrace) {
    return switch (error.failure) {
      ApiCancelledFailure() => const OrdersFailure(
        kind: OrdersFailureKind.cancelled,
      ),
      ApiTimeoutFailure() => OrdersFailure(
        kind: OrdersFailureKind.timeout,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiConnectionFailure() => OrdersFailure(
        kind: OrdersFailureKind.connection,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiUnsupportedFailure() => OrdersFailure(
        kind: OrdersFailureKind.unsupportedPlatform,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiContractFailure() => OrdersFailure(
        kind: OrdersFailureKind.contract,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiServerFailure(:final statusCode, :final code) => OrdersFailure(
        kind: _serverFailureKind(statusCode, code),
        serverCode: code,
        cause: error,
        stackTrace: stackTrace,
      ),
    };
  }

  OrdersFailureKind _serverFailureKind(int statusCode, String? code) {
    return switch (code) {
      'AUTH_UNAUTHENTICATED' ||
      'AUTH_REFRESH_TOKEN_INVALID' ||
      'COMMON_UNAUTHENTICATED' => OrdersFailureKind.unauthenticated,
      'AUTH_PERMISSION_DENIED' => OrdersFailureKind.permissionDenied,
      'ORDER_REQUEST_FIELD_INVALID' => OrdersFailureKind.validation,
      'ORDER_RESOURCE_NOT_FOUND' ||
      'RESOURCE_NOT_FOUND' => OrdersFailureKind.notFound,
      'REQUEST_CANCELED' => OrdersFailureKind.cancelled,
      'UPSTREAM_TIMEOUT' => OrdersFailureKind.timeout,
      'INTERNAL_ERROR' => OrdersFailureKind.serviceUnavailable,
      _ when statusCode == 401 => OrdersFailureKind.unauthenticated,
      _ when statusCode == 403 => OrdersFailureKind.permissionDenied,
      _ when statusCode == 404 => OrdersFailureKind.notFound,
      _ when statusCode == 400 => OrdersFailureKind.validation,
      _ when statusCode == 409 => OrdersFailureKind.conflict,
      _ when statusCode == 429 => OrdersFailureKind.rateLimited,
      _ when statusCode >= 500 => OrdersFailureKind.serviceUnavailable,
      _ => OrdersFailureKind.unknown,
    };
  }
}

/// Mock 实现：模拟后端接口的响应形状与延迟，供预览/测试使用。
///
/// - 空 license（预览态）与含 `preview`/`demo`/`ai` 的 license 命中 AI 演示态，
///   返回已开通全能 AI + 云回看的台账；其余 license 返回空台账；
/// - 通过 [seed] 可注入固定台账，用于测试具体权益组合。
final class MockDeviceServicePackageRepository
    implements DeviceServicePackageRepository {
  MockDeviceServicePackageRepository({
    this.delay = const Duration(milliseconds: 200),
    DateTime Function()? now,
    Map<String, DeviceServicePackageLedger> seed =
        const <String, DeviceServicePackageLedger>{},
    Map<String, DeviceServicePackageCatalog> seedCatalogs =
        const <String, DeviceServicePackageCatalog>{},
  }) : _now = now ?? DateTime.now,
       _seed = Map<String, DeviceServicePackageLedger>.unmodifiable(seed),
       _seedCatalogs = Map<String, DeviceServicePackageCatalog>.unmodifiable(
         seedCatalogs,
       );

  final Duration delay;
  final DateTime Function() _now;
  final Map<String, DeviceServicePackageLedger> _seed;
  final Map<String, DeviceServicePackageCatalog> _seedCatalogs;

  bool _cancelled(RequestCancellation? cancellation) {
    return cancellation?.isCancelled ?? false;
  }

  Future<T> _afterDelay<T>(T value) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return value;
  }

  @override
  Future<OrdersResult<DeviceServicePackageLedger>> getServicePackages({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const OrdersFailed<DeviceServicePackageLedger>(
        OrdersFailure(kind: OrdersFailureKind.cancelled),
      );
    }
    final key = license.trim();
    final seeded = _seed[key];
    if (seeded != null) {
      return OrdersSucceeded<DeviceServicePackageLedger>(
        await _afterDelay(seeded),
      );
    }
    final now = _now();
    final ledger = _isMockAiDemoLicense(key)
        ? _demoLedger(key, now)
        : _emptyLedger(key, now);
    return OrdersSucceeded<DeviceServicePackageLedger>(
      await _afterDelay(ledger),
    );
  }

  /// 法币目录的 Mock：**默认返回空目录**。
  ///
  /// 刻意不在 Mock 里再抄一份档位与价格——那会变成第三个会漂移的价格副本
  /// （另两个是服务端目录与 `devices_cloud_service_widgets.dart` 的兜底目录）。
  /// 预览态由页面的兜底目录承担，测试用 `seedCatalogs` 注入精确目录。
  @override
  Future<OrdersResult<DeviceServicePackageCatalog>> getServicePackageCatalog({
    required String deviceId,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const OrdersFailed<DeviceServicePackageCatalog>(
        OrdersFailure(kind: OrdersFailureKind.cancelled),
      );
    }
    final key = deviceId.trim();
    final catalog =
        _seedCatalogs[key] ??
        DeviceServicePackageCatalog(
          deviceId: key,
          currentPackage: null,
          expiresAt: null,
          availablePackages: const <DeviceServicePackageOffer>[],
          applePayEnabled: false,
        );
    return OrdersSucceeded<DeviceServicePackageCatalog>(
      await _afterDelay(catalog),
    );
  }

  bool _isMockAiDemoLicense(String license) {
    final value = license.trim().toLowerCase();
    if (value.isEmpty) return true;
    return value.contains('preview') ||
        value.contains('demo') ||
        value.contains('ai');
  }

  DeviceServicePackageLedger _demoLedger(String license, DateTime now) {
    final startAt = now.subtract(const Duration(days: 36));
    final endAt = now.add(const Duration(days: 30));
    return DeviceServicePackageLedger(
      license: license,
      deviceId: 'demo-device-001',
      hasAllRoundAi: true,
      hasAiAndCloud: false,
      hasCloudPlayback: true,
      expiresAt: endAt,
      packages: <DeviceServicePackage>[
        DeviceServicePackage(
          packageId: 'demo-pkg-ai',
          packageType: DeviceServicePackageType.allRoundAi,
          status: DeviceServicePackageStatus.active,
          planCode: 'AI_MONTH_01',
          startAt: startAt,
          endAt: endAt,
        ),
        DeviceServicePackage(
          packageId: 'demo-pkg-cloud',
          packageType: DeviceServicePackageType.cloudStorage,
          status: DeviceServicePackageStatus.active,
          planCode: 'cloud-7d-month',
          startAt: now.subtract(const Duration(days: 10)),
          endAt: now.add(const Duration(days: 20)),
        ),
      ],
    );
  }

  DeviceServicePackageLedger _emptyLedger(String license, DateTime now) {
    return DeviceServicePackageLedger(
      license: license,
      deviceId: 'device-${license.replaceAll('-', '')}',
      hasAllRoundAi: false,
      hasAiAndCloud: false,
      hasCloudPlayback: false,
      expiresAt: null,
      packages: const <DeviceServicePackage>[],
    );
  }
}
