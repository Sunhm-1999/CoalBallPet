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
  Future<OrdersResult<OrdersRegistrationGift>> getRegistrationGift({
    RequestCancellation? cancellation,
  });

  Future<OrdersResult<OrdersWalletSummary>> getWalletSummary({
    DateTime? startAt,
    DateTime? endAt,
    RequestCancellation? cancellation,
  });

  Future<OrdersResult<OrdersTaskCenter>> getTaskCenter({
    String? petId,
    RequestCancellation? cancellation,
  });

  Future<OrdersResult<OrdersTaskClaim>> claimTask({
    required String taskId,
    RequestCancellation? cancellation,
  });

  Future<OrdersResult<OrdersMembershipCenter>> getMembershipCenter({
    RequestCancellation? cancellation,
  });

  Future<OrdersResult<OrdersMembershipSchedule>> getMembershipSchedule({
    RequestCancellation? cancellation,
  });

  Future<OrdersResult<OrdersMembershipPurchaseResult>> purchaseMembership({
    required String planId,
    required OrdersPaymentMethod paymentMethod,
    required int expectedPriceMinor,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  });

  Future<OrdersResult<OrdersWalletTransactionsPage>> getWalletTransactions({
    DateTime? startAt,
    DateTime? endAt,
    OrdersWalletTransactionDirection? direction,
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  });

  Future<OrdersResult<OrdersPointPurchaseOptions>> getPointPurchaseOptions({
    RequestCancellation? cancellation,
  });

  Future<OrdersResult<OrdersPointPurchaseResult>> purchasePoints({
    required String optionId,
    required OrdersPaymentMethod paymentMethod,
    required int expectedPriceMinor,
    RequestCancellation? cancellation,
  });

  /// 毛球兑换概览（`GET /orders/furball_exchange`）。
  Future<OrdersResult<OrdersFurballExchangeOverview>>
  getFurballExchangeOverview({RequestCancellation? cancellation});

  /// 兑换权益（`POST /orders/furball_exchange/redeem`）。
  ///
  /// 幂等键由仓库生成：同一兑换的传输层重试复用同一键，服务端按键回放首次结果
  /// （`alreadyRedeemed=true`），绝不重复扣费；同一权益允许多次兑换，
  /// 用户再次发起兑换会生成新键并按新兑换扣费创建新权益。
  Future<OrdersResult<OrdersFurballExchangeRedeemResult>>
  redeemFurballExchange({
    required String itemCode,
    // expectedCostPoints 是确认弹窗展示的实扣价（按发起入口取价）：服务端在下单时刻重算并比对，
    // 不一致返回 ORDER_PRICE_CHANGED 且不扣费（活动开始/结束、目录调价、会员档位变化都靠它兜住）。
    int expectedCostPoints = 0,
    // campaignCode 非空＝这次兑换从限时活动页发起，服务端才按活动价扣费；
    // 货架 / 商品详情传空串，一律按会员折后价（活动价只在活动页那条链路上生效）。
    String campaignCode = '',
    RequestCancellation? cancellation,
  });

  /// 我的权益分页列表（`GET /orders/furball_exchange/benefits`）。
  Future<OrdersResult<OrdersFurballBenefitsPage>> getFurballBenefits({
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  });

  /// 兑换记录分页列表（`GET /orders/furball_exchange/records`）。
  ///
  /// 返回兑换台账（服务图标/标题由客户端按 `itemCode` 本地化映射），
  /// 花费毛球与兑换时间来自服务端快照，不包含权益的绑定/使用状态。
  Future<OrdersResult<OrdersFurballExchangeRecordsPage>>
  getFurballExchangeRecords({
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  });

  /// 绑定权益到设备（`POST /orders/furball_exchange/benefits/bind`）。
  Future<OrdersResult<OrdersFurballBenefit>> bindFurballBenefit({
    required String benefitId,
    required String deviceId,
    RequestCancellation? cancellation,
  });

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
  /// 返回当前账号七类订单（会员/毛球/设备云服务/专属形象解锁/小屋软装/
  /// 小屋设备包/护理预约），按创建时间倒序稳定分页；已取消保留在「全部」，
  /// 毛球兑换与实物商城订单不在此列。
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
  Future<OrdersResult<OrdersRegistrationGift>> getRegistrationGift({
    RequestCancellation? cancellation,
  }) => _perform(() => _api.getRegistrationGift(cancellation: cancellation));

  @override
  Future<OrdersResult<OrdersWalletSummary>> getWalletSummary({
    DateTime? startAt,
    DateTime? endAt,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getWalletSummary(
      startAt: startAt,
      endAt: endAt,
      cancellation: cancellation,
    ),
  );

  @override
  Future<OrdersResult<OrdersTaskCenter>> getTaskCenter({
    String? petId,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getTaskCenter(petId: petId, cancellation: cancellation),
  );

  @override
  Future<OrdersResult<OrdersTaskClaim>> claimTask({
    required String taskId,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.claimTask(
      taskId: taskId,
      idempotencyKey: _idempotencyKeyFactory(),
      cancellation: cancellation,
    ),
  );

  @override
  Future<OrdersResult<OrdersMembershipCenter>> getMembershipCenter({
    RequestCancellation? cancellation,
  }) => _perform(() => _api.getMembershipCenter(cancellation: cancellation));

  @override
  Future<OrdersResult<OrdersMembershipSchedule>> getMembershipSchedule({
    RequestCancellation? cancellation,
  }) => _perform(() => _api.getMembershipSchedule(cancellation: cancellation));

  @override
  Future<OrdersResult<OrdersMembershipPurchaseResult>> purchaseMembership({
    required String planId,
    required OrdersPaymentMethod paymentMethod,
    required int expectedPriceMinor,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.purchaseMembership(
      planId: planId,
      paymentMethod: paymentMethod,
      expectedPriceMinor: expectedPriceMinor,
      idempotencyKey: idempotencyKey ?? _idempotencyKeyFactory(),
      cancellation: cancellation,
    ),
  );

  @override
  Future<OrdersResult<OrdersWalletTransactionsPage>> getWalletTransactions({
    DateTime? startAt,
    DateTime? endAt,
    OrdersWalletTransactionDirection? direction,
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getWalletTransactions(
      startAt: startAt,
      endAt: endAt,
      direction: direction,
      page: page,
      pageSize: pageSize,
      cancellation: cancellation,
    ),
  );

  @override
  Future<OrdersResult<OrdersPointPurchaseOptions>> getPointPurchaseOptions({
    RequestCancellation? cancellation,
  }) =>
      _perform(() => _api.getPointPurchaseOptions(cancellation: cancellation));

  @override
  Future<OrdersResult<OrdersPointPurchaseResult>> purchasePoints({
    required String optionId,
    required OrdersPaymentMethod paymentMethod,
    required int expectedPriceMinor,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.purchasePoints(
      optionId: optionId,
      paymentMethod: paymentMethod,
      expectedPriceMinor: expectedPriceMinor,
      idempotencyKey: _idempotencyKeyFactory(),
      cancellation: cancellation,
    ),
  );

  @override
  Future<OrdersResult<OrdersFurballExchangeOverview>>
  getFurballExchangeOverview({RequestCancellation? cancellation}) => _perform(
    () => _api.getFurballExchangeOverview(cancellation: cancellation),
  );

  @override
  Future<OrdersResult<OrdersFurballExchangeRedeemResult>>
  redeemFurballExchange({
    required String itemCode,
    int expectedCostPoints = 0,
    String campaignCode = '',
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.redeemFurballExchange(
      itemCode: itemCode,
      idempotencyKey: _idempotencyKeyFactory(),
      expectedCostPoints: expectedCostPoints,
      campaignCode: campaignCode,
      cancellation: cancellation,
    ),
  );

  @override
  Future<OrdersResult<OrdersFurballBenefitsPage>> getFurballBenefits({
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getFurballBenefits(
      page: page,
      pageSize: pageSize,
      cancellation: cancellation,
    ),
  );

  @override
  Future<OrdersResult<OrdersFurballExchangeRecordsPage>>
  getFurballExchangeRecords({
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getFurballExchangeRecords(
      page: page,
      pageSize: pageSize,
      cancellation: cancellation,
    ),
  );

  @override
  Future<OrdersResult<OrdersFurballBenefit>> bindFurballBenefit({
    required String benefitId,
    required String deviceId,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.bindFurballBenefit(
      benefitId: benefitId,
      deviceId: deviceId,
      idempotencyKey: _idempotencyKeyFactory(),
      cancellation: cancellation,
    ),
  );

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
      'ORDER_EXCHANGE_ITEM_NOT_FOUND' ||
      'ORDER_CLOUD_PLAN_NOT_FOUND' => OrdersFailureKind.notFound,
      'ORDER_REQUEST_FIELD_INVALID' ||
      'REQUEST_INVALID' ||
      'REQUEST_IDEMPOTENCY_KEY_INVALID' => OrdersFailureKind.validation,
      'ORDER_STATE_CONFLICT' ||
      'ORDER_PRICE_CHANGED' ||
      'ORDER_IDEMPOTENCY_CONFLICT' ||
      'ORDER_EXCHANGE_BENEFIT_ALREADY_BOUND' ||
      'RESOURCE_CONFLICT' => OrdersFailureKind.conflict,
      'ORDER_INSUFFICIENT_POINTS' => OrdersFailureKind.insufficientPoints,
      'ORDER_EXCHANGE_DEVICE_REQUIREMENT_MISMATCH' ||
      'ORDER_CLOUD_DEVICE_REQUIREMENT_MISMATCH' ||
      // 法币设备云服务套餐的设备能力不匹配：S2 新增的统一码（云回看 / 全能 AI
      // 两类法币套餐共用），毛球链路的两个旧码保留在上面。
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
      // 的折扣商品购买）：客户端提示重进增购页拉取当前档位商品并丢弃交易。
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
  static final DateTime _resetsAt = DateTime.utc(2026, 7, 30);
  static const OrdersMembershipScheduleItem _freeCurrent =
      OrdersMembershipScheduleItem(
        scheduleId: null,
        plan: OrdersMembershipPlan(
          planId: null,
          tier: OrdersMembershipTier.free,
          period: OrdersMembershipPeriod.unknown,
          priceMinor: 0,
          currency: 'CNY',
          monthlyPoints: 0,
          cloudPlaybackDays: 0,
          aiLevelCode: '',
          mallDiscountBasisPoints: 10000,
        ),
        statusCode: 'active',
        effectiveAt: null,
        expiresAt: null,
        paymentMethod: OrdersPaymentMethod.unknown,
      );
  static final List<OrdersMembershipPlan> _membershipPlans =
      <OrdersMembershipPlan>[
        _plan(
          'gold-month',
          OrdersMembershipTier.gold,
          OrdersMembershipPeriod.month,
          1200,
        ),
        _plan(
          'gold-quarter',
          OrdersMembershipTier.gold,
          OrdersMembershipPeriod.quarter,
          3000,
        ),
        _plan(
          'gold-year',
          OrdersMembershipTier.gold,
          OrdersMembershipPeriod.year,
          9800,
        ),
        _plan(
          'platinum-month',
          OrdersMembershipTier.platinum,
          OrdersMembershipPeriod.month,
          2800,
        ),
        _plan(
          'platinum-quarter',
          OrdersMembershipTier.platinum,
          OrdersMembershipPeriod.quarter,
          7200,
        ),
        _plan(
          'platinum-year',
          OrdersMembershipTier.platinum,
          OrdersMembershipPeriod.year,
          23800,
        ),
        _plan(
          'diamond-month',
          OrdersMembershipTier.diamond,
          OrdersMembershipPeriod.month,
          4800,
        ),
        _plan(
          'diamond-quarter',
          OrdersMembershipTier.diamond,
          OrdersMembershipPeriod.quarter,
          12600,
        ),
        _plan(
          'diamond-year',
          OrdersMembershipTier.diamond,
          OrdersMembershipPeriod.year,
          39800,
        ),
        _plan(
          'premium-month',
          OrdersMembershipTier.premium,
          OrdersMembershipPeriod.month,
          6800,
        ),
        _plan(
          'premium-quarter',
          OrdersMembershipTier.premium,
          OrdersMembershipPeriod.quarter,
          18000,
        ),
        _plan(
          'premium-year',
          OrdersMembershipTier.premium,
          OrdersMembershipPeriod.year,
          57800,
        ),
      ];
  static final List<OrdersTaskItem> _tasks = <OrdersTaskItem>[
    const OrdersTaskItem(
      taskId: 'task-record',
      taskCode: 'record',
      groupCode: 'daily',
      progress: 0,
      target: 1,
      rewardPoints: 15,
      status: OrdersTaskStatus.inProgress,
    ),
    const OrdersTaskItem(
      taskId: 'task-watch',
      taskCode: 'watch',
      groupCode: 'daily',
      progress: 0,
      target: 1,
      rewardPoints: 15,
      status: OrdersTaskStatus.inProgress,
    ),
    const OrdersTaskItem(
      taskId: 'task-vlog',
      taskCode: 'vlog',
      groupCode: 'daily',
      progress: 0,
      target: 1,
      rewardPoints: 20,
      status: OrdersTaskStatus.inProgress,
    ),
  ];
  static final List<OrdersWalletTransaction> _walletTransactions =
      <OrdersWalletTransaction>[
        OrdersWalletTransaction(
          transactionId: 'tx-member',
          direction: OrdersWalletTransactionDirection.credit,
          amount: 300,
          balanceAfter: 1280,
          reasonCode: 'FURBALL_MEMBERSHIP_MONTHLY',
          occurredAt: DateTime.utc(2026, 8, 21, 1),
        ),
        OrdersWalletTransaction(
          transactionId: 'tx-ai',
          direction: OrdersWalletTransactionDirection.debit,
          amount: 15,
          balanceAfter: 980,
          reasonCode: 'FURBALL_AI_HEALTH_QA',
          occurredAt: DateTime.utc(2026, 8, 20, 13, 36),
        ),
        OrdersWalletTransaction(
          transactionId: 'tx-device',
          direction: OrdersWalletTransactionDirection.debit,
          amount: 8,
          balanceAfter: 995,
          reasonCode: 'FURBALL_DEVICE_RECOGNITION',
          occurredAt: DateTime.utc(2026, 8, 19, 10, 12),
        ),
        OrdersWalletTransaction(
          transactionId: 'tx-checkin',
          direction: OrdersWalletTransactionDirection.credit,
          amount: 10,
          balanceAfter: 1003,
          reasonCode: 'FURBALL_DAILY_CHECKIN',
          occurredAt: DateTime.utc(2026, 8, 18, 0, 5),
        ),
        OrdersWalletTransaction(
          transactionId: 'tx-purchase',
          direction: OrdersWalletTransactionDirection.credit,
          amount: 500,
          balanceAfter: 993,
          reasonCode: 'FURBALL_POINT_PURCHASE',
          occurredAt: DateTime.utc(2026, 8, 15, 6, 28),
        ),
        OrdersWalletTransaction(
          transactionId: 'tx-cloud',
          direction: OrdersWalletTransactionDirection.debit,
          amount: 20,
          balanceAfter: 493,
          reasonCode: 'FURBALL_CLOUD_PLAYBACK',
          occurredAt: DateTime.utc(2026, 8, 12, 12, 17),
        ),
        OrdersWalletTransaction(
          transactionId: 'tx-invite',
          direction: OrdersWalletTransactionDirection.credit,
          amount: 100,
          balanceAfter: 513,
          reasonCode: 'FURBALL_INVITE_REWARD',
          occurredAt: DateTime.utc(2026, 8, 10, 8, 42),
        ),
        OrdersWalletTransaction(
          transactionId: 'tx-report',
          direction: OrdersWalletTransactionDirection.debit,
          amount: 12,
          balanceAfter: 413,
          reasonCode: 'FURBALL_PET_REPORT',
          occurredAt: DateTime.utc(2026, 8, 8, 3, 25),
        ),
        OrdersWalletTransaction(
          transactionId: 'tx-july-member',
          direction: OrdersWalletTransactionDirection.credit,
          amount: 300,
          balanceAfter: 1280,
          reasonCode: 'FURBALL_MEMBERSHIP_MONTHLY',
          occurredAt: DateTime.utc(2026, 7, 21, 1),
        ),
        OrdersWalletTransaction(
          transactionId: 'tx-july-exchange',
          direction: OrdersWalletTransactionDirection.debit,
          amount: 1000,
          balanceAfter: 1280,
          reasonCode: 'FURBALL_EXCHANGE_REDEEM',
          occurredAt: DateTime.utc(2026, 7, 18, 9, 30),
        ),
        OrdersWalletTransaction(
          transactionId: 'tx-july-task',
          direction: OrdersWalletTransactionDirection.credit,
          amount: 80,
          balanceAfter: 1280,
          reasonCode: 'FURBALL_TASK_REWARD',
          occurredAt: DateTime.utc(2026, 7, 8, 7, 20),
        ),
        OrdersWalletTransaction(
          transactionId: 'tx-july-gift',
          direction: OrdersWalletTransactionDirection.credit,
          amount: 100,
          balanceAfter: 1280,
          reasonCode: 'FURBALL_REGISTRATION_GIFT',
          occurredAt: DateTime.utc(2026, 7, 2, 3, 10),
        ),
      ];
  static final List<OrdersPointPurchaseOption> _pointPurchaseOptions =
      <OrdersPointPurchaseOption>[
        const OrdersPointPurchaseOption(
          optionId: 'points-100',
          points: 100,
          priceMinor: 1000,
          currency: 'CNY',
          badgeCode: '',
        ),
        const OrdersPointPurchaseOption(
          optionId: 'points-500',
          points: 500,
          priceMinor: 4500,
          currency: 'CNY',
          badgeCode: 'recommended',
        ),
        const OrdersPointPurchaseOption(
          optionId: 'points-1200',
          points: 1200,
          priceMinor: 9800,
          currency: 'CNY',
          badgeCode: '',
        ),
      ];
  List<OrdersFurballExchangeItem> get _furballExchangeItems =>
      <OrdersFurballExchangeItem>[
        OrdersFurballExchangeItem(
          itemCode: 'cloud-7d-month',
          costPoints: 300,
          redeemed: false,
          name: _en ? '7-Day Cloud Playback' : '7天云回看月包',
          description: _en
              ? '7-day cloud playback, valid 30 days'
              : '7 天云回看 · 有效期 30 天',
          deviceRequirement: OrdersFurballExchangeDeviceRequirement.camera,
          validityDays: 30,
        ),
        OrdersFurballExchangeItem(
          itemCode: 'cloud-15d-month',
          costPoints: 450,
          redeemed: false,
          name: _en ? '15-Day Cloud Playback' : '15天云回看月包',
          description: _en
              ? '15-day cloud playback, valid 30 days'
              : '15 天云回看 · 有效期 30 天',
          deviceRequirement: OrdersFurballExchangeDeviceRequirement.camera,
          validityDays: 30,
        ),
        OrdersFurballExchangeItem(
          itemCode: 'cloud-7d-year',
          costPoints: 2680,
          redeemed: false,
          name: _en ? '7-Day Cloud Playback Year' : '7天云回看年包',
          description: _en
              ? '7-day cloud playback, valid 365 days'
              : '7 天云回看 · 有效期 365 天',
          deviceRequirement: OrdersFurballExchangeDeviceRequirement.camera,
          validityDays: 365,
        ),
      ];

  /// 预览态在架限时活动：一条云回看活动，参与权益码都取自上面的预览目录。
  ///
  /// 时间窗与上面那颗快照时刻（[_grantedAt]）对齐，因此预览里活动是「进行中」，
  /// 剩余时长 25 天——出图时倒计时是确定值，不会随运行时刻漂移。
  ///
  /// **海报不预置**：预览态不连对象存储，`heroObjectKey` / `heroImageUrl` 留空，
  /// 活动页海报位渲染页面底色（这是合法的「没有海报」态，不是错误）。要在本机看真实海报，
  /// 按 `deliverables/限时活动页海报/README.md` 第 5 节临时填一个可访问地址即可。
  List<OrdersFurballCampaign> get _furballExchangeCampaigns =>
      <OrdersFurballCampaign>[
        OrdersFurballCampaign(
          campaignCode: 'cloud-2026-winter',
          family: OrdersFurballCampaignFamily.cloud,
          itemCodes: const <String>[
            'cloud-7d-month',
            'cloud-15d-month',
            'cloud-7d-year',
          ],
          startsAt: _grantedAt.subtract(const Duration(days: 5)),
          endsAt: _grantedAt.add(const Duration(days: 25)),
          status: OrdersFurballCampaignStatus.active,
        ),
      ];

  List<OrdersFurballBenefit> get _furballBenefits => <OrdersFurballBenefit>[
    OrdersFurballBenefit(
      benefitId: '0198f2e1-7d8a-7300-8000-000000000002',
      itemCode: 'cloud-7d-month',
      status: OrdersFurballBenefitStatus.bound,
      redeemedAt: _grantedAt,
      deviceId: '0198f2e1-7d8a-7010-8000-000000000010',
      deviceName: _en ? 'Living Room Camera' : '客厅摄像机',
      petId: '',
      boundAt: _grantedAt,
      startAt: _grantedAt,
      endAt: _grantedAt.add(const Duration(days: 30)),
    ),
  ];

  /// 兑换记录预览台账：与「我的权益」预览（`_furballBenefits`）同源的
  /// 一条兑换记录（与 8.14 契约一致）。
  ///
  /// `status`/`deviceName` 与服务端 2026-11-02 起的下发口径一致（由 records 接口
  /// 随记录给出）。设备名与同源的 `_furballBenefits` 保持一致。
  List<OrdersFurballExchangeRecord> get _furballExchangeRecords =>
      <OrdersFurballExchangeRecord>[
        OrdersFurballExchangeRecord(
          recordId: '0198f2e1-7d8a-7300-8000-0000000000a2',
          itemCode: 'cloud-7d-month',
          costPoints: 300,
          redeemedAt: _grantedAt.subtract(const Duration(days: 1)),
          status: OrdersFurballBenefitStatus.bound,
          deviceName: _en ? 'Living Room Camera' : '客厅摄像机',
        ),
      ];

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
        planId: 'gold-month',
        tier: OrdersMembershipTier.gold,
        period: OrdersMembershipPeriod.month,
        monthlyPoints: 100,
        cloudPlaybackDays: 7,
        aiLevelCode: 'ai_basic',
        mallDiscountBasisPoints: 9500,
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
  Future<OrdersResult<OrdersRegistrationGift>> getRegistrationGift({
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return OrdersSucceeded<OrdersRegistrationGift>(
      OrdersRegistrationGift(
        amount: 1280,
        balance: 1280,
        status: OrdersRegistrationGiftStatus.granted,
        reasonCode: 'FURBALL_REGISTRATION_GIFT',
        grantedAt: _grantedAt,
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersWalletSummary>> getWalletSummary({
    DateTime? startAt,
    DateTime? endAt,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    if (startAt != null || endAt != null) {
      var earned = 0;
      var spent = 0;
      for (final item in _walletTransactions) {
        final at = item.occurredAt;
        if (startAt != null && at.isBefore(startAt)) continue;
        if (endAt != null && !at.isBefore(endAt)) continue;
        if (item.isCredit) {
          earned += item.amount;
        } else {
          spent += item.amount;
        }
      }
      return OrdersSucceeded<OrdersWalletSummary>(
        OrdersWalletSummary(
          balance: 1280,
          earnedThisMonth: earned,
          spentThisMonth: spent,
          purchasedBalance: 800,
          activityBalance: 480,
          updatedAt: _grantedAt,
        ),
      );
    }
    return OrdersSucceeded<OrdersWalletSummary>(
      OrdersWalletSummary(
        balance: 1280,
        earnedThisMonth: 520,
        spentThisMonth: 240,
        purchasedBalance: 800,
        activityBalance: 480,
        updatedAt: _grantedAt,
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersTaskCenter>> getTaskCenter({
    String? petId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return OrdersSucceeded<OrdersTaskCenter>(
      OrdersTaskCenter(
        balance: 1280,
        completedCount: 0,
        totalCount: _tasks.length,
        tasks: _tasks,
        resetsAt: _resetsAt,
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersTaskClaim>> claimTask({
    required String taskId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return const OrdersFailed<OrdersTaskClaim>(
      OrdersFailure(
        kind: OrdersFailureKind.conflict,
        serverCode: 'ORDER_STATE_CONFLICT',
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersMembershipCenter>> getMembershipCenter({
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return OrdersSucceeded<OrdersMembershipCenter>(
      OrdersMembershipCenter(
        balance: 1280,
        current: _freeCurrent,
        plans: _membershipPlans,
        scheduledCount: 0,
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersMembershipSchedule>> getMembershipSchedule({
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return OrdersSucceeded<OrdersMembershipSchedule>(
      OrdersMembershipSchedule(items: <OrdersMembershipScheduleItem>[]),
    );
  }

  @override
  Future<OrdersResult<OrdersMembershipPurchaseResult>> purchaseMembership({
    required String planId,
    required OrdersPaymentMethod paymentMethod,
    required int expectedPriceMinor,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    for (final plan in _membershipPlans) {
      if (plan.planId == planId) {
        final paidAt = _grantedAt;
        return OrdersSucceeded<OrdersMembershipPurchaseResult>(
          OrdersMembershipPurchaseResult(
            orderId: 'preview-membership-order',
            resultCode: OrdersMembershipPurchaseResultCode.activated,
            schedule: OrdersMembershipScheduleItem(
              scheduleId: 'preview-schedule',
              plan: plan,
              statusCode: 'active',
              effectiveAt: paidAt,
              expiresAt: _previewMembershipExpiry(paidAt, plan.period),
              paymentMethod: paymentMethod,
              paidAt: paidAt,
            ),
            paidAt: paidAt,
          ),
        );
      }
    }
    return const OrdersFailed<OrdersMembershipPurchaseResult>(
      OrdersFailure(
        kind: OrdersFailureKind.notFound,
        serverCode: 'ORDER_RESOURCE_NOT_FOUND',
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersWalletTransactionsPage>> getWalletTransactions({
    DateTime? startAt,
    DateTime? endAt,
    OrdersWalletTransactionDirection? direction,
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    final visible = _walletTransactions
        .where((item) {
          final inRange =
              (startAt == null || !item.occurredAt.isBefore(startAt)) &&
              (endAt == null || item.occurredAt.isBefore(endAt));
          final matchesDirection =
              direction == null ||
              direction == OrdersWalletTransactionDirection.unknown ||
              item.direction == direction;
          return inRange && matchesDirection;
        })
        .toList(growable: false);
    return OrdersSucceeded<OrdersWalletTransactionsPage>(
      OrdersWalletTransactionsPage(
        transactions: visible,
        total: visible.length,
        page: page,
        pageSize: pageSize,
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersPointPurchaseOptions>> getPointPurchaseOptions({
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return OrdersSucceeded<OrdersPointPurchaseOptions>(
      OrdersPointPurchaseOptions(balance: 1280, options: _pointPurchaseOptions),
    );
  }

  @override
  Future<OrdersResult<OrdersPointPurchaseResult>> purchasePoints({
    required String optionId,
    required OrdersPaymentMethod paymentMethod,
    required int expectedPriceMinor,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    for (final option in _pointPurchaseOptions) {
      if (option.optionId == optionId) {
        return OrdersSucceeded<OrdersPointPurchaseResult>(
          OrdersPointPurchaseResult(
            orderId: 'preview-point-order',
            creditedPoints: option.points,
            balance: 1280 + option.points,
            paymentMethod: paymentMethod,
            paidAt: _grantedAt,
          ),
        );
      }
    }
    return const OrdersFailed<OrdersPointPurchaseResult>(
      OrdersFailure(
        kind: OrdersFailureKind.notFound,
        serverCode: 'ORDER_RESOURCE_NOT_FOUND',
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersFurballExchangeOverview>>
  getFurballExchangeOverview({RequestCancellation? cancellation}) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return OrdersSucceeded<OrdersFurballExchangeOverview>(
      OrdersFurballExchangeOverview(
        balance: 1280,
        items: _furballExchangeItems,
        campaigns: _furballExchangeCampaigns,
        // 倒计时基准固定在同一颗快照时刻上：预览/出图口径下的活动剩余时长因此是确定值，
        // 不会随运行时刻漂移（与真机一致的是「只认服务端时刻」这条口径）。
        serverTimeMs: _grantedAt.millisecondsSinceEpoch,
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersFurballExchangeRedeemResult>>
  redeemFurballExchange({
    required String itemCode,
    int expectedCostPoints = 0,
    String campaignCode = '',
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    // 预览态目录不带活动价（campaignPayableCostPoints 为 0），实扣即目录价：
    // expectedCostPoints 与 campaignCode 只用于真实链路的服务端取价与复核，
    // 预览态按「货架价、一致」处理。
    for (final item in _furballExchangeItems) {
      if (item.itemCode == itemCode) {
        return OrdersSucceeded<OrdersFurballExchangeRedeemResult>(
          OrdersFurballExchangeRedeemResult(
            itemCode: item.itemCode,
            costPoints: item.payableCost,
            balance: 1280 - item.payableCost,
            alreadyRedeemed: false,
            redeemedAt: _grantedAt,
            benefitId: 'preview-benefit-$itemCode',
            benefitStatus: OrdersFurballBenefitStatus.pending,
          ),
        );
      }
    }
    return const OrdersFailed<OrdersFurballExchangeRedeemResult>(
      OrdersFailure(
        kind: OrdersFailureKind.notFound,
        serverCode: 'ORDER_EXCHANGE_ITEM_NOT_FOUND',
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersFurballBenefitsPage>> getFurballBenefits({
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return OrdersSucceeded<OrdersFurballBenefitsPage>(
      OrdersFurballBenefitsPage(
        benefits: _slicePage(_furballBenefits, page: page, pageSize: pageSize),
        total: _furballBenefits.length,
        page: page,
        pageSize: pageSize,
      ),
    );
  }

  @override
  Future<OrdersResult<OrdersFurballExchangeRecordsPage>>
  getFurballExchangeRecords({
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    return OrdersSucceeded<OrdersFurballExchangeRecordsPage>(
      OrdersFurballExchangeRecordsPage(
        records: _slicePage(
          _furballExchangeRecords,
          page: page,
          pageSize: pageSize,
        ),
        total: _furballExchangeRecords.length,
        page: page,
        pageSize: pageSize,
      ),
    );
  }

  /// 预览台账按页切片：与真实接口同语义（`total` 是全集大小，越界页返回空集），
  /// 这样预览/测试里也能走到「第 21 条起」的分页路径。
  static List<T> _slicePage<T>(
    List<T> items, {
    required int page,
    required int pageSize,
  }) {
    if (pageSize <= 0 || page < 1) return <T>[];
    final start = (page - 1) * pageSize;
    if (start >= items.length) return <T>[];
    final end = start + pageSize;
    return items.sublist(start, end > items.length ? items.length : end);
  }

  @override
  Future<OrdersResult<OrdersFurballBenefit>> bindFurballBenefit({
    required String benefitId,
    required String deviceId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) return _cancelled();
    for (final benefit in _furballBenefits) {
      if (benefit.benefitId == benefitId) {
        return OrdersSucceeded<OrdersFurballBenefit>(
          _previewBoundBenefit(
            benefit,
            deviceId: deviceId,
            deviceName: _en ? 'Bound device' : '已绑定设备',
          ),
        );
      }
    }
    return OrdersSucceeded<OrdersFurballBenefit>(
      _previewBoundBenefit(
        OrdersFurballBenefit(
          benefitId: benefitId,
          itemCode: 'cloud-7d-month',
          status: OrdersFurballBenefitStatus.pending,
          redeemedAt: _grantedAt,
          deviceId: '',
          deviceName: '',
          petId: '',
          boundAt: null,
          startAt: null,
          endAt: null,
        ),
        deviceId: deviceId,
        deviceName: _en ? 'Bound device' : '已绑定设备',
      ),
    );
  }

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

/// Preview 绑定结果：按目录有效期计算过期时刻，未识别的权益码按 7 天处理。
OrdersFurballBenefit _previewBoundBenefit(
  OrdersFurballBenefit benefit, {
  required String deviceId,
  required String deviceName,
}) {
  final now = DateTime.now().toUtc();
  final validityDays = _previewValidityDays(benefit.itemCode);
  return OrdersFurballBenefit(
    benefitId: benefit.benefitId,
    itemCode: benefit.itemCode,
    status: OrdersFurballBenefitStatus.bound,
    redeemedAt: benefit.redeemedAt,
    deviceId: deviceId,
    deviceName: deviceName,
    petId: '',
    boundAt: now,
    startAt: now,
    endAt: now.add(Duration(days: validityDays)),
  );
}

int _previewValidityDays(String itemCode) => switch (itemCode) {
  'cloud-7d-month' || 'cloud-15d-month' => 30,
  'cloud-7d-year' => 365,
  _ => 7,
};

OrdersMembershipPlan _plan(
  String planId,
  OrdersMembershipTier tier,
  OrdersMembershipPeriod period,
  int priceMinor,
) {
  final monthlyPoints = switch (tier) {
    OrdersMembershipTier.gold => 100,
    OrdersMembershipTier.platinum => 300,
    OrdersMembershipTier.diamond => 600,
    _ => 800,
  };
  final cloudDays = switch (tier) {
    OrdersMembershipTier.gold => 7,
    OrdersMembershipTier.platinum => 30,
    OrdersMembershipTier.diamond => 60,
    _ => 90,
  };
  final aiCode = switch (tier) {
    OrdersMembershipTier.gold => 'ai_basic',
    OrdersMembershipTier.platinum => 'ai_advanced',
    OrdersMembershipTier.diamond => 'ai_priority',
    _ => 'ai_all',
  };
  final discount = switch (tier) {
    OrdersMembershipTier.gold => 9500,
    OrdersMembershipTier.platinum => 9000,
    OrdersMembershipTier.diamond => 8500,
    _ => 8000,
  };
  return OrdersMembershipPlan(
    planId: planId,
    tier: tier,
    period: period,
    priceMinor: priceMinor,
    currency: 'CNY',
    monthlyPoints: monthlyPoints,
    cloudPlaybackDays: cloudDays,
    aiLevelCode: aiCode,
    mallDiscountBasisPoints: discount,
  );
}

DateTime _previewMembershipExpiry(
  DateTime start,
  OrdersMembershipPeriod period,
) {
  return switch (period) {
    OrdersMembershipPeriod.month => DateTime.utc(
      start.year,
      start.month + 1,
      start.day,
      start.hour,
      start.minute,
      start.second,
    ),
    OrdersMembershipPeriod.quarter => DateTime.utc(
      start.year,
      start.month + 3,
      start.day,
      start.hour,
      start.minute,
      start.second,
    ),
    OrdersMembershipPeriod.year => DateTime.utc(
      start.year + 1,
      start.month,
      start.day,
      start.hour,
      start.minute,
      start.second,
    ),
    OrdersMembershipPeriod.unknown => start,
  };
}
