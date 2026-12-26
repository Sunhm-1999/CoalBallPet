// 毛球「全能 AI」开通数据源。
//
// 生产装配走 [RemoteAiServiceRepository]（后端已落地真实逻辑，契约见
// `docs/全能AI链路接口契约.md`）；Mock 实现保留供预览与测试使用，
// 控制器/页面无需改动。

import '../auth/session_store.dart';
import '../config/app_config.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'ai_service_api.dart';
import 'ai_service_models.dart';
import '../device/camera_ai_mock_data.dart';
import 'orders_repository.dart';

/// 「全能 AI」开通能力（毛球余额扣费）。
abstract interface class AiServiceRepository {
  /// 拉取开通页概览：当前毛球余额 + 服务端套餐目录 + 设备状态。
  Future<OrdersResult<AiServiceOverview>> getOverview({
    required String license,
    required String deviceId,
    RequestCancellation? cancellation,
  });

  /// 开通全能 AI（幂等键由仓库生成，服务端按套餐回放首次结果）。
  Future<OrdersResult<AiServiceActivationResult>> activate({
    required String deviceId,
    required String planCode,
    RequestCancellation? cancellation,
  });
}

/// 真实后端实现（契约见 `docs/全能AI链路接口契约.md`）。
final class RemoteAiServiceRepository implements AiServiceRepository {
  const RemoteAiServiceRepository(this._api, this._idempotencyKeyFactory);

  final AiServiceApi _api;

  /// 每次开通生成规范 UUID v7 幂等键；同一次开通与网络重试必须复用同一键。
  final String Function() _idempotencyKeyFactory;

  @override
  Future<OrdersResult<AiServiceOverview>> getOverview({
    required String license,
    required String deviceId,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .getOverview(
          license: license,
          deviceId: deviceId,
          cancellation: cancellation,
        )
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<OrdersResult<AiServiceActivationResult>> activate({
    required String deviceId,
    required String planCode,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .activate(
          deviceId: deviceId,
          planCode: planCode,
          idempotencyKey: _idempotencyKeyFactory(),
          cancellation: cancellation,
        )
        .then((dto) => dto.toDomain()),
  );

  Future<OrdersResult<T>> _perform<T>(Future<T> Function() request) async {
    try {
      return OrdersSucceeded<T>(await request());
    } on ApiException catch (error, stackTrace) {
      return OrdersFailed<T>(_mapApiFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return OrdersFailed<T>(
        OrdersFailure(
          kind: OrdersFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on SessionStoreException catch (error) {
      return OrdersFailed<T>(
        OrdersFailure(
          kind: OrdersFailureKind.sessionStorage,
          cause: error.cause,
          stackTrace: error.stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return OrdersFailed<T>(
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
      'AI_PLAN_NOT_FOUND' || 'RESOURCE_NOT_FOUND' => OrdersFailureKind.notFound,
      'ORDER_INSUFFICIENT_POINTS' => OrdersFailureKind.insufficientPoints,
      'ORDER_AI_DEVICE_REQUIREMENT_MISMATCH' =>
        OrdersFailureKind.deviceRequirementMismatch,
      'REQUEST_CANCELED' => OrdersFailureKind.cancelled,
      'UPSTREAM_TIMEOUT' => OrdersFailureKind.timeout,
      'INTERNAL_ERROR' => OrdersFailureKind.serviceUnavailable,
      _ when statusCode == 401 => OrdersFailureKind.unauthenticated,
      _ when statusCode == 403 => OrdersFailureKind.permissionDenied,
      _ when statusCode == 404 => OrdersFailureKind.notFound,
      _ when statusCode == 409 => OrdersFailureKind.conflict,
      _ when statusCode == 412 => OrdersFailureKind.insufficientPoints,
      _ when statusCode == 429 => OrdersFailureKind.rateLimited,
      _ when statusCode >= 500 => OrdersFailureKind.serviceUnavailable,
      _ => OrdersFailureKind.unknown,
    };
  }
}

/// Mock 实现：模拟后端接口的响应形状与延迟，供生产/预览/测试使用。
///
/// - 套餐目录来自 `camera_ai_mock_data.dart`；
/// - 余额保存在内存中，开通成功扣减并返回结果；
/// - 余额不足返回 `ORDER_INSUFFICIENT_POINTS`。
final class MockAiServiceRepository implements AiServiceRepository {
  MockAiServiceRepository({
    this.delay = const Duration(milliseconds: 200),
    this.language = AppLanguage.chinese,
    int initialBalance = 5000,
    DateTime Function()? now,
  }) : _balance = initialBalance,
       _now = now ?? DateTime.now;

  final Duration delay;

  /// 演示套餐目录语言。
  ///
  /// 目录里的套餐名 / 周期 / 角标是**代码里写死的演示数据**，用户看得见，
  /// 因此按语言取表（`camera_ai_mock_data.dart` 的 [mockAiServicePackagesFor]）；
  /// 真实链路上这些字段由服务端下发，属业务数据不翻译。默认中文：与既有
  /// `const PreviewXxx` 构造点等同口径。
  final AppLanguage language;

  final DateTime Function() _now;
  int _balance;

  /// 当前语言的演示套餐目录（`planCode` 在两个语言表里一一对应）。
  List<MockAiServicePackageData> get _packages =>
      mockAiServicePackagesFor(language);

  /// 周期文案是否为包年（中文表 `12 个月` / 英文表 `12 months`，都是**值**）。
  bool _isYearlyCycle(String cycleLabel) =>
      cycleLabel == '12 个月' || cycleLabel == '12 months';

  /// 当前余额（测试可读取/修改）。
  int get balance => _balance;

  /// 已成功开通记录（供测试断言）。
  final List<String> activatedPlanCodes = <String>[];

  bool _cancelled(RequestCancellation? cancellation) {
    return cancellation?.isCancelled ?? false;
  }

  Future<T> _afterDelay<T>(T value) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return value;
  }

  @override
  Future<OrdersResult<AiServiceOverview>> getOverview({
    required String license,
    required String deviceId,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const OrdersFailed<AiServiceOverview>(
        OrdersFailure(kind: OrdersFailureKind.cancelled),
      );
    }
    final aiEnabled = isMockAiDemoLicense(license);
    final overview = AiServiceOverview(
      balance: _balance,
      packages: _packages
          .map(
            (data) => AiServicePackage(
              planCode: data.planCode,
              serviceId: data.serviceId,
              name: data.name,
              cycleLabel: data.cycleLabel,
              durationDays: _isYearlyCycle(data.cycleLabel) ? 365 : 30,
              costPoints: data.pricePoints,
              originalPricePoints: data.originalPricePoints,
              autoRenew: false,
              label: data.label,
              discountLabel: data.discountLabel,
            ),
          )
          .toList(),
      deviceState: AiServiceDeviceState(
        deviceId: deviceId.trim(),
        hasAllRoundAi: aiEnabled,
        hasAiAndCloud: false,
      ),
    );
    return OrdersSucceeded<AiServiceOverview>(await _afterDelay(overview));
  }

  @override
  Future<OrdersResult<AiServiceActivationResult>> activate({
    required String deviceId,
    required String planCode,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const OrdersFailed<AiServiceActivationResult>(
        OrdersFailure(kind: OrdersFailureKind.cancelled),
      );
    }
    final package = _packages
        .where((item) => item.planCode == planCode)
        .toList();
    if (package.isEmpty) {
      return const OrdersFailed<AiServiceActivationResult>(
        OrdersFailure(
          kind: OrdersFailureKind.notFound,
          serverCode: 'AI_PLAN_NOT_FOUND',
        ),
      );
    }
    final cost = package.first.pricePoints;
    if (_balance < cost) {
      return const OrdersFailed<AiServiceActivationResult>(
        OrdersFailure(
          kind: OrdersFailureKind.insufficientPoints,
          serverCode: 'ORDER_INSUFFICIENT_POINTS',
        ),
      );
    }
    _balance -= cost;
    activatedPlanCodes.add(planCode);
    final now = _now();
    final durationDays = _isYearlyCycle(package.first.cycleLabel) ? 365 : 30;
    return OrdersSucceeded<AiServiceActivationResult>(
      await _afterDelay(
        AiServiceActivationResult(
          packageId: 'ai-pkg-$planCode-${now.millisecondsSinceEpoch}',
          planCode: planCode,
          costPoints: cost,
          balance: _balance,
          startAt: now,
          endAt: now.add(Duration(days: durationDays)),
          autoRenew: false,
        ),
      ),
    );
  }

  /// 同步钱包余额（毛球充值页返回后调用）。
  void syncBalance(int balance) {
    _balance = balance;
  }
}
