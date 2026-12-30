import '../auth/session_store.dart';
import '../config/app_config.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'device_service_package_models.dart';
import 'orders_api.dart';
import 'orders_models.dart';

enum OrdersFailureKind {
  unauthenticated,
  permissionDenied,
  notFound,
  validation,
  conflict,
  insufficientPoints,
  deviceRequirementMismatch,
  rateLimited,
  cancelled,
  timeout,
  connection,
  serviceUnavailable,
  appleTransactionInvalid,
  appleProductLevelMismatch,
  contract,
  unsupportedPlatform,
  sessionStorage,
  unknown,
}

final class OrdersFailure {
  const OrdersFailure({
    required this.kind,
    this.serverCode,
    this.cause,
    this.stackTrace,
  });

  final OrdersFailureKind kind;
  final String? serverCode;
  final Object? cause;
  final StackTrace? stackTrace;
}

sealed class OrdersResult<T> {
  const OrdersResult();
}

final class OrdersSucceeded<T> extends OrdersResult<T> {
  const OrdersSucceeded(this.value);

  final T value;
}

final class OrdersFailed<T> extends OrdersResult<T> {
  const OrdersFailed(this.failure);

  final OrdersFailure failure;
}

abstract interface class OrdersRepository {
  /// 云存储权益开通页概览（`GET /orders/cloud_storage`）。
  ///
  /// `deviceId` 可选：携带时服务端校验设备归属并返回该设备当前生效的
  /// 云回看权益状态。
  Future<OrdersResult<OrdersCloudStorageOverview>> getCloudStorageOverview({
    String? deviceId,
    RequestCancellation? cancellation,
  });

  /// 开通云存储权益（`POST /orders/cloud_storage/activate`）。
  ///
  /// 幂等键由仓库生成：同一开通的网络重试换键后服务端按套餐回放首次结果，
  /// 绝不重复扣费；余额不足时返回 `ORDER_INSUFFICIENT_POINTS` 且不产生
  /// 任何业务写入。
  Future<OrdersResult<OrdersCloudStorageActivationResult>>
  activateCloudStorage({
    required String deviceId,
    required String planCode,
    RequestCancellation? cancellation,
  });

  /// 购买设备云服务套餐（法币），
  /// `POST /orders/devices/{deviceId}/service_packages/purchase`。
  ///
  /// 幂等键由仓库生成；只创建**待支付**订单（订单号前缀 `DP`），支付渠道确认前
  /// 不建立任何权益。`expectedPriceMinor` 传确认页展示的目录价（分），服务端按
  /// 目录实时价复核，不一致时拒绝下单（不产生订单）。
  ///
  /// [packageId] 取自 `getServicePackageCatalog` 的 `availablePackages[].packageId`。
  Future<OrdersResult<OrdersDevicePackagePurchaseResult>>
  purchaseDeviceServicePackage({
    required String deviceId,
    required String packageId,
    required OrdersPaymentMethod paymentMethod,
    required int expectedPriceMinor,
    RequestCancellation? cancellation,
  });

  /// 我的订单分页列表（`GET /orders`）。
  ///
  /// 返回当前账号订单（会员/毛球/设备云服务/护理预约），按创建时间倒序稳定分页；
  /// 已取消保留在「全部」，毛球兑换与实物商城订单不在此列。
  Future<OrdersResult<OrdersUserOrdersPage>> getUserOrders({
    OrdersUserOrderFilter filter = OrdersUserOrderFilter.all,
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  });

  /// 我的订单详情（`GET /orders/:orderNo/detail`）。
  ///
  /// 供外部入口和订单详情页使用；已取消订单仍可读取。
  Future<OrdersResult<OrdersUserOrder>> getUserOrder({
    required String orderNo,
    RequestCancellation? cancellation,
  });

  /// 取消一笔待支付订单（`POST /orders/:orderNo/cancel`）。
  ///
  /// 服务端先关闭微信/支付宝渠道订单，再落本地已取消状态；已支付、处理中或已取消时
  /// 返回冲突/幂等结果，由调用方刷新列表。
  Future<OrdersResult<OrdersUserOrder>> cancelUserOrder({
    required String orderNo,
    RequestCancellation? cancellation,
  });

  /// 我的订单续付（`POST /orders/:orderNo/pay`）。
  ///
  /// 为列表里一笔待支付订单重新生成微信/支付宝拉起参数（沿用原支付渠道）；
  /// 订单创建超过 30 分钟、已支付或已取消时不携带支付参数，按 resultCode 提示并刷新列表。
  /// 支付宝订单缺少已保存凭证时返回 `ORDER_PAYMENT_CREDENTIAL_MISSING`(409)：该订单无法再支付，
  /// 提示用户重新下单（见 [OrdersMessages.presentFailure]）。
  Future<OrdersResult<OrdersResumePaymentResult>> resumeOrderPayment({
    required String orderNo,
    required OrdersPaymentMethod paymentMethod,
    RequestCancellation? cancellation,
  });

  /// 校验 App Store 交易凭证并结算（`POST /orders/apple/verify`，需登录）。
  ///
  /// `ORDER_APPLE_TRANSACTION_INVALID`(400) → [OrdersFailureKind.appleTransactionInvalid]；
  /// `ORDER_APPLE_PRODUCT_NOT_FOUND`(404) → [OrdersFailureKind.notFound]；
  /// `ORDER_APPLE_PRODUCT_LEVEL_MISMATCH`(412) →
  /// [OrdersFailureKind.appleProductLevelMismatch]（折扣档商品高于购买时刻会员档位）；
  /// `ORDER_APPLE_IAP_DISABLED`(503) → [OrdersFailureKind.serviceUnavailable]。
  Future<OrdersResult<OrdersAppleVerifyResult>> verifyAppleTransaction({
    required String signedTransaction,
    String? orderId,
    RequestCancellation? cancellation,
  });
}

final class RemoteOrdersRepository implements OrdersRepository {
  const RemoteOrdersRepository(this._api, this._idempotencyKeyFactory);

  final OrdersApi _api;
  final String Function() _idempotencyKeyFactory;

  @override
  Future<OrdersResult<OrdersCloudStorageOverview>> getCloudStorageOverview({
    String? deviceId,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getCloudStorageOverview(
      deviceId: deviceId,
      cancellation: cancellation,
    ),
  );

  @override
  Future<OrdersResult<OrdersCloudStorageActivationResult>>
  activateCloudStorage({
    required String deviceId,
    required String planCode,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.activateCloudStorage(
      deviceId: deviceId,
      planCode: planCode,
      idempotencyKey: _idempotencyKeyFactory(),
      cancellation: cancellation,
    ),
  );

  @override
  Future<OrdersResult<OrdersDevicePackagePurchaseResult>>
  purchaseDeviceServicePackage({
    required String deviceId,
    required String packageId,
    required OrdersPaymentMethod paymentMethod,
    required int expectedPriceMinor,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.purchaseDeviceServicePackage(
      deviceId: deviceId,
      packageId: packageId,
      paymentMethod: paymentMethod,
      expectedPriceMinor: expectedPriceMinor,
      idempotencyKey: _idempotencyKeyFactory(),
      cancellation: cancellation,
    ),
  );

  @override
  Future<OrdersResult<OrdersUserOrdersPage>> getUserOrders({
    OrdersUserOrderFilter filter = OrdersUserOrderFilter.all,
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getUserOrders(
      filter: filter,
      page: page,
      pageSize: pageSize,
      cancellation: cancellation,
    ),
  );
  @override
  Future<OrdersResult<OrdersUserOrder>> getUserOrder({
    required String orderNo,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getUserOrder(orderNo: orderNo, cancellation: cancellation),
  );

  @override
  Future<OrdersResult<OrdersUserOrder>> cancelUserOrder({
    required String orderNo,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.cancelUserOrder(orderNo: orderNo, cancellation: cancellation),
  );

  @override
  Future<OrdersResult<OrdersResumePaymentResult>> resumeOrderPayment({
    required String orderNo,
    required OrdersPaymentMethod paymentMethod,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.resumeOrderPayment(
      orderNo: orderNo,
      paymentMethod: paymentMethod,
      cancellation: cancellation,
    ),
  );

  @override
  Future<OrdersResult<OrdersAppleVerifyResult>> verifyAppleTransaction({
    required String signedTransaction,
    String? orderId,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.verifyAppleTransaction(
      signedTransaction: signedTransaction,
      orderId: orderId,
      cancellation: cancellation,
    ),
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
      'ORDER_RESOURCE_NOT_FOUND' ||
      'ORDER_CLOUD_PLAN_NOT_FOUND' => OrdersFailureKind.notFound,
      'ORDER_REQUEST_FIELD_INVALID' ||
      'REQUEST_INVALID' ||
      'REQUEST_IDEMPOTENCY_KEY_INVALID' => OrdersFailureKind.validation,
      'ORDER_STATE_CONFLICT' ||
      'ORDER_PRICE_CHANGED' ||
      'ORDER_IDEMPOTENCY_CONFLICT' ||
      'RESOURCE_CONFLICT' => OrdersFailureKind.conflict,
      'ORDER_INSUFFICIENT_POINTS' => OrdersFailureKind.insufficientPoints,
      'ORDER_CLOUD_DEVICE_REQUIREMENT_MISMATCH' ||
      // 法币设备云服务套餐的设备能力不匹配：云回看 / 全能 AI 两类法币套餐共用。
      'ORDER_DEVICE_REQUIREMENT_MISMATCH' =>
        OrdersFailureKind.deviceRequirementMismatch,
      'AUTH_RATE_LIMITED' || 'RATE_LIMITED' => OrdersFailureKind.rateLimited,
      'REQUEST_CANCELED' => OrdersFailureKind.cancelled,
      'UPSTREAM_TIMEOUT' => OrdersFailureKind.timeout,
      // App Store 交易凭证校验失败（400）：提示“支付凭证校验失败，请重试”。
      'ORDER_APPLE_TRANSACTION_INVALID' =>
        OrdersFailureKind.appleTransactionInvalid,
      // App Store 内购商品在服务端目录不可用（404）：按订单语义“套餐不可用”。
      'ORDER_APPLE_PRODUCT_NOT_FOUND' => OrdersFailureKind.notFound,
      // Apple 折扣档商品高于购买时刻会员档位（412，如会员到期后仍用缓存
      // 的折扣商品购买）：客户端提示重进购买页拉取当前档位商品并丢弃交易。
      // 显式按 code 命中，避免落入下方 412 → insufficientPoints 的通用兜底。
      'ORDER_APPLE_PRODUCT_LEVEL_MISMATCH' =>
        OrdersFailureKind.appleProductLevelMismatch,
      'ORDER_APPLE_IAP_DISABLED' ||
      'AUTH_SERVICE_UNAVAILABLE' ||
      'UPSTREAM_UNAVAILABLE' ||
      'AUTH_INTERNAL' ||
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

/// Explicit deterministic data for widget previews and visual regression.
/// Production assembly always uses [RemoteOrdersRepository].
final class PreviewOrdersRepository implements OrdersRepository {
  const PreviewOrdersRepository({this.language = AppLanguage.chinese});

  /// 预览数据语言。
  ///
  /// 预览目录里的商品名 / 描述 / 设备名是**代码里写死的演示数据**，用户看得见，
  /// 因此按语言分支；真实链路上这些字段由服务端下发，属业务数据不翻译。
  /// 默认中文：与其他包 `const PreviewOrdersRepository()` 的既有构造点等同口径。
  final AppLanguage language;

  bool get _en => language == AppLanguage.english;

  static final DateTime _grantedAt = DateTime.utc(2026, 7, 29, 5);

  /// 我的订单预览台账：一条已支付会员订单 + 一条待支付毛球订单 +
  /// 一条待支付**设备云服务套餐**订单（DP，服务支付化改造 §S5 后的新来源），
  /// 与 8.19 契约的响应结构一致，保证预览与测试所见相同。
  List<OrdersUserOrder> get _userOrders => <OrdersUserOrder>[
    OrdersUserOrder(
      orderId: '0198f2e1-7d8a-7008-8000-000000000201',
      orderNo: 'SP000000000000000000000000000001',
      category: OrdersUserOrderCategory.membership,
      state: OrdersUserOrderPaymentState.paid,
      paymentMethod: OrdersPaymentMethod.wechat,
      amountMinor: 1200,
      currency: 'CNY',
      paidAt: _grantedAt,
      createdAt: _grantedAt,
      membership: const OrdersUserOrderMembership(
        period: OrdersMembershipPeriod.month,
        monthlyPoints: 100,
      ),
    ),
    OrdersUserOrder(
      orderId: '0198f2e1-7d8a-7008-8000-000000000202',
      orderNo: 'MP000000000000000000000000000001',
      category: OrdersUserOrderCategory.points,
      state: OrdersUserOrderPaymentState.pendingPayment,
      paymentMethod: OrdersPaymentMethod.wechat,
      amountMinor: 4500,
      currency: 'CNY',
      createdAt: _grantedAt.subtract(const Duration(days: 1)),
      points: const OrdersUserOrderPoints(points: 500),
    ),
    OrdersUserOrder(
      orderId: '0198f2e1-7d8a-7008-8000-000000000203',
      orderNo: 'DP000000000000000000000000000001',
      category: OrdersUserOrderCategory.deviceService,
      state: OrdersUserOrderPaymentState.pendingPayment,
      paymentMethod: OrdersPaymentMethod.wechat,
      amountMinor: 2900,
      currency: 'CNY',
      createdAt: _grantedAt.subtract(const Duration(hours: 2)),
      devicePackage: DeviceServicePackageOffer(
        packageId: '0198f2e1-7d8a-7c01-8001-000000000001',
        packageCode: 'cash-cloud-7d-month',
        nameCode: 'cloud_7d_month',
        name: _en ? '7-day cloud playback · Monthly' : '7天云回看 · 包月',
        description: _en ? 'Valid for 30 days' : '有效 30 天',
        packageType: DeviceServicePackageType.cloudStorage,
        serviceId: 0,
        cycleType: DeviceServicePackageCycleType.monthly,
        retentionDays: 7,
        durationDays: 30,
        cloudPlaybackDays: 7,
        priceMinor: 2900,
        originalPriceMinor: 0,
        currency: 'CNY',
        badgeCode: 'recommended',
        appleProductId: '',
      ),
    ),
  ];

  /// 云存储权益开通页预览目录：与开通页本地兜底目录（`cloudComboOptions`）
  /// 保持一致，保证 widget 预览与无仓库回退所见相同。
  List<OrdersCloudStoragePlan> get _cloudStoragePlans =>
      <OrdersCloudStoragePlan>[
        OrdersCloudStoragePlan(
          planCode: 'cloud-3d-month',
          retentionDays: 3,
          cycleType: OrdersCloudStorageCycleType.month,
          durationDays: 30,
          costPoints: 120,
          autoRenew: false,
          name: _en ? '3-day cloud playback · Monthly' : '3 天云回看 · 包月',
          description: _en ? 'Valid for 30 days' : '有效 30 天',
          badgeCode: '',
        ),
        OrdersCloudStoragePlan(
          planCode: 'cloud-7d-month',
          retentionDays: 7,
          cycleType: OrdersCloudStorageCycleType.month,
          durationDays: 30,
          costPoints: 300,
          autoRenew: false,
          name: _en ? '7-day cloud playback · Monthly' : '7 天云回看 · 包月',
          description: _en ? 'Valid for 30 days' : '有效 30 天',
          badgeCode: 'recommended',
        ),
        OrdersCloudStoragePlan(
          planCode: 'cloud-15d-month',
          retentionDays: 15,
          cycleType: OrdersCloudStorageCycleType.month,
          durationDays: 30,
          costPoints: 450,
          autoRenew: false,
          name: _en ? '15-day cloud playback · Monthly' : '15 天云回看 · 包月',
          description: _en ? 'Valid for 30 days' : '有效 30 天',
          badgeCode: '',
        ),
        OrdersCloudStoragePlan(
          planCode: 'cloud-7d-year',
          retentionDays: 7,
          cycleType: OrdersCloudStorageCycleType.year,
          durationDays: 365,
          costPoints: 2680,
          autoRenew: false,
          name: _en ? '7-day cloud playback · Yearly' : '7 天云回看 · 包年',
          description: _en ? 'Valid for 365 days' : '有效 365 天',
          badgeCode: 'best_value',
        ),
      ];

  @override
  Future<OrdersResult<OrdersCloudStorageOverview>> getCloudStorageOverview({
    String? deviceId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return OrdersSucceeded<OrdersCloudStorageOverview>(
      OrdersCloudStorageOverview(
        balance: 1280,
        plans: _cloudStoragePlans,
        deviceState: deviceId == null
            ? null
            : OrdersCloudStorageDeviceState(
                deviceId: deviceId,
                activated: false,
                retentionDays: 0,
                startAt: null,
                endAt: null,
                autoRenew: false,
              ),
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersCloudStorageActivationResult>>
  activateCloudStorage({
    required String deviceId,
    required String planCode,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    for (final plan in _cloudStoragePlans) {
      if (plan.planCode == planCode) {
        final startAt = _grantedAt;
        return OrdersSucceeded<OrdersCloudStorageActivationResult>(
          OrdersCloudStorageActivationResult(
            packageId: 'preview-cloud-package',
            planCode: plan.planCode,
            costPoints: plan.costPoints,
            balance: 1280 - plan.costPoints,
            startAt: startAt,
            endAt: startAt.add(Duration(days: plan.durationDays)),
            autoRenew: plan.autoRenew,
          ),
        );
      }
    }
    return const OrdersFailed<OrdersCloudStorageActivationResult>(
      OrdersFailure(
        kind: OrdersFailureKind.notFound,
        serverCode: 'ORDER_CLOUD_PLAN_NOT_FOUND',
      ),
    );
  }

  /// 法币设备套餐下单的 Mock：**按「已支付确认」回一组结果**。
  ///
  /// 预览环境不接真实支付渠道，与 [resumeOrderPayment] 同一约定：一律按已支付
  /// 返回，客户端据此走「支付完成后的刷新分支」，保证预览与测试所见行为一致。
  /// 价格原样回显调用方提交的 [expectedPriceMinor]，不引入第二份目录价格。
  @override
  Future<OrdersResult<OrdersDevicePackagePurchaseResult>>
  purchaseDeviceServicePackage({
    required String deviceId,
    required String packageId,
    required OrdersPaymentMethod paymentMethod,
    required int expectedPriceMinor,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return OrdersSucceeded<OrdersDevicePackagePurchaseResult>(
      OrdersDevicePackagePurchaseResult(
        orderId: 'preview-dp-order',
        deviceId: deviceId,
        package: DeviceServicePackageOffer(
          packageId: packageId,
          packageCode: '',
          nameCode: '',
          name: '',
          description: '',
          packageType: DeviceServicePackageType.unknown,
          serviceId: 0,
          cycleType: DeviceServicePackageCycleType.unknown,
          retentionDays: 0,
          durationDays: 0,
          cloudPlaybackDays: 0,
          priceMinor: expectedPriceMinor,
          originalPriceMinor: 0,
          currency: 'CNY',
          badgeCode: '',
          appleProductId: '',
        ),
        resultCode: OrdersDevicePackagePurchaseResultCode.paymentConfirmed,
        effectiveAt: _grantedAt,
        expiresAt: _grantedAt.add(const Duration(days: 30)),
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersUserOrdersPage>> getUserOrders({
    OrdersUserOrderFilter filter = OrdersUserOrderFilter.all,
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    final visible = switch (filter) {
      OrdersUserOrderFilter.pendingPayment =>
        _userOrders
            .where((order) => order.isPendingPayment)
            .toList(growable: false),
      OrdersUserOrderFilter.paid =>
        _userOrders
            .where((order) => !order.isPendingPayment)
            .toList(growable: false),
      OrdersUserOrderFilter.all => _userOrders,
    };
    final start = (page - 1) * pageSize;
    final window = start >= visible.length
        ? const <OrdersUserOrder>[]
        : visible.sublist(
            start,
            start + pageSize > visible.length
                ? visible.length
                : start + pageSize,
          );
    return OrdersSucceeded<OrdersUserOrdersPage>(
      OrdersUserOrdersPage(
        orders: window,
        total: visible.length,
        page: page,
        pageSize: pageSize,
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersUserOrder>> getUserOrder({
    required String orderNo,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    for (final order in _userOrders) {
      if (order.orderNo == orderNo) {
        return OrdersSucceeded<OrdersUserOrder>(order);
      }
    }
    return const OrdersFailed<OrdersUserOrder>(
      OrdersFailure(
        kind: OrdersFailureKind.notFound,
        serverCode: 'ORDER_RESOURCE_NOT_FOUND',
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersUserOrder>> cancelUserOrder({
    required String orderNo,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    for (final order in _userOrders) {
      if (order.orderNo != orderNo) continue;
      if (!order.canCancel) {
        return const OrdersFailed<OrdersUserOrder>(
          OrdersFailure(
            kind: OrdersFailureKind.conflict,
            serverCode: 'ORDER_STATE_CONFLICT',
          ),
        );
      }
      return OrdersSucceeded<OrdersUserOrder>(
        order.copyWith(state: OrdersUserOrderPaymentState.canceled),
      );
    }
    return const OrdersFailed<OrdersUserOrder>(
      OrdersFailure(
        kind: OrdersFailureKind.notFound,
        serverCode: 'ORDER_RESOURCE_NOT_FOUND',
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersResumePaymentResult>> resumeOrderPayment({
    required String orderNo,
    required OrdersPaymentMethod paymentMethod,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    // 预览环境不接入真实支付渠道：台账命中的订单一律按“已支付确认”返回，
    // 客户端据此走支付完成后的刷新分支，保证预览与测试所见行为一致。
    for (final order in _userOrders) {
      if (order.orderNo == orderNo) {
        return OrdersSucceeded<OrdersResumePaymentResult>(
          OrdersResumePaymentResult(
            orderId: order.orderId,
            orderNo: order.orderNo,
            resultCode: OrdersResumePaymentResultCode.confirmed,
            createdAt: order.createdAt,
          ),
        );
      }
    }
    return const OrdersFailed<OrdersResumePaymentResult>(
      OrdersFailure(
        kind: OrdersFailureKind.notFound,
        serverCode: 'ORDER_RESOURCE_NOT_FOUND',
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersAppleVerifyResult>> verifyAppleTransaction({
    required String signedTransaction,
    String? orderId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    if (signedTransaction.isEmpty) {
      return const OrdersFailed<OrdersAppleVerifyResult>(
        OrdersFailure(
          kind: OrdersFailureKind.appleTransactionInvalid,
          serverCode: 'ORDER_APPLE_TRANSACTION_INVALID',
        ),
      );
    }
    return const OrdersSucceeded<OrdersAppleVerifyResult>(
      OrdersAppleVerifyResult(
        orderId: 'preview-apple-verify-order',
        orderNo: 'MP000000000000000000000000000099',
        resultCode: OrdersAppleVerifyResultCode.pointsCredited,
        creditedPoints: 100,
        balance: 1380,
        paidAt: null,
      ),
    );
  }

  OrdersFailed<T> _cancelled<T>() =>
      OrdersFailed<T>(const OrdersFailure(kind: OrdersFailureKind.cancelled));
}
