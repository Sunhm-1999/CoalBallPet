import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';
import 'device_service_package_api.dart';
import 'orders_models.dart';

final class OrdersApi {
  const OrdersApi(this._client);

  static const appleVerifyPath = '/coalballpet/orders/apple/verify';
  static const cloudStorageOverviewPath = '/coalballpet/orders/cloud_storage';
  static const cloudStorageActivatePath =
      '/coalballpet/orders/cloud_storage/activate';
  static const userOrdersPath = '/coalballpet/orders';

  /// 单个设备法币云服务目录与开通状态：`GET .../{deviceId}/service_packages`。
  static String deviceServicePackageStatePath(String deviceId) =>
      '/coalballpet/orders/devices/${Uri.encodeComponent(deviceId.trim())}'
      '/service_packages';

  /// 设备云服务套餐法币下单：`POST .../{deviceId}/service_packages/purchase`。
  static String deviceServicePackagePurchasePath(String deviceId) =>
      '${deviceServicePackageStatePath(deviceId)}/purchase';

  final AuthenticatedApiClient _client;

  /// 云存储权益开通页概览（`GET /orders/cloud_storage`）。
  ///
  /// `deviceId` 为可选 query 参数：携带时服务端校验设备归属并返回该设备
  /// 当前生效的云回看权益状态。
  Future<OrdersCloudStorageOverview> getCloudStorageOverview({
    String? deviceId,
    RequestCancellation? cancellation,
  }) async {
    final query = <String, String>{
      if (deviceId != null && deviceId.isNotEmpty) 'deviceId': deviceId,
    };
    final uri = Uri.parse(
      cloudStorageOverviewPath,
    ).replace(queryParameters: query.isEmpty ? null : query);
    final response = await _client.getJson(
      uri.toString(),
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return OrdersCloudStorageOverview(
      balance: reader.requiredInt64('balance'),
      plans: reader
          .objectList('plans')
          .map(_parseCloudStoragePlan)
          .toList(growable: false),
      deviceState: _parseCloudStorageDeviceState(
        reader.optionalObject('deviceState'),
      ),
    );
  }

  /// 开通云存储权益（`POST /orders/cloud_storage/activate`）。
  Future<OrdersCloudStorageActivationResult> activateCloudStorage({
    required String deviceId,
    required String planCode,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      cloudStorageActivatePath,
      <String, Object?>{
        'deviceId': deviceId,
        'planCode': planCode,
        'idempotencyKey': idempotencyKey,
      },
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return OrdersCloudStorageActivationResult(
      packageId: reader.requiredString('packageId'),
      planCode: reader.requiredString('planCode'),
      costPoints: reader.requiredInt64('costPoints'),
      balance: reader.requiredInt64('balance'),
      startAt: reader.optionalUnixDateTime('startAt'),
      endAt: reader.optionalUnixDateTime('endAt'),
      autoRenew: reader.requiredBool('autoRenew'),
    );
  }

  /// 购买设备云服务套餐（法币），
  /// `POST /coalballpet/orders/devices/{deviceId}/service_packages/purchase`。
  ///
  /// 只创建**待支付**订单（订单号前缀 `DP`）：支付渠道确认成功前不建立任何权益，
  /// 确认后由服务端回调在同一事务内写入 `device_service_packages`。
  /// `expectedPriceMinor` 原样回传确认页展示的目录价，服务端按目录实时价复核，
  /// 不一致时拒绝下单（不产生订单）。
  ///
  /// `deviceId` 是用户设备关系 ID。
  Future<OrdersDevicePackagePurchaseResult> purchaseDeviceServicePackage({
    required String deviceId,
    required String packageId,
    required OrdersPaymentMethod paymentMethod,
    required int expectedPriceMinor,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client
        .postJson(deviceServicePackagePurchasePath(deviceId), <String, Object?>{
          'packageId': packageId,
          'paymentMethod': ordersPaymentMethodName(paymentMethod),
          'expectedPriceMinor': '$expectedPriceMinor',
          'idempotencyKey': idempotencyKey,
        }, cancellation: cancellation);
    return parseDeviceServicePackagePurchaseResult(response, paymentMethod);
  }

  /// 我的订单分页列表（`GET /orders`）。
  ///
  /// 返回当前账号订单（会员/毛球/设备云服务/护理预约），按创建时间倒序；
  /// `filter` 缺省（`all`）时省略参数，服务端按全部订单返回（含已取消）。
  Future<OrdersUserOrdersPage> getUserOrders({
    OrdersUserOrderFilter filter = OrdersUserOrderFilter.all,
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) async {
    final query = <String, String>{
      'page': '$page',
      'pageSize': '$pageSize',
      if (filter != OrdersUserOrderFilter.all)
        'filter': _userOrderFilterName(filter),
    };
    final uri = Uri.parse(userOrdersPath).replace(queryParameters: query);
    final response = await _client.getJson(
      uri.toString(),
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return OrdersUserOrdersPage(
      orders: reader
          .objectList('orders')
          .map(_parseUserOrder)
          .toList(growable: false),
      total: reader.requiredInt64('total'),
      page: reader.requiredInt('page'),
      pageSize: reader.requiredInt('pageSize'),
    );
  }

  /// 我的订单详情（`GET /orders/:orderNo/detail`，需登录）。
  ///
  /// 供订单详情页与外部入口使用；已取消订单仍可读取。
  Future<OrdersUserOrder> getUserOrder({
    required String orderNo,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '$userOrdersPath/${Uri.encodeComponent(orderNo)}/detail',
      cancellation: cancellation,
    );
    return _parseUserOrder(_jsonReader(response).requiredObject('order'));
  }

  /// 取消一笔待支付订单（`POST /orders/:orderNo/cancel`，需登录）。
  ///
  /// 服务端会先关闭微信/支付宝渠道订单，再落本地已取消状态；已支付或已取消时返回
  /// 冲突/幂等结果，由仓储映射成稳定失败类型。
  Future<OrdersUserOrder> cancelUserOrder({
    required String orderNo,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '$userOrdersPath/${Uri.encodeComponent(orderNo)}/cancel',
      const <String, Object?>{},
      cancellation: cancellation,
    );
    return _parseUserOrder(_jsonReader(response).requiredObject('order'));
  }

  /// 我的订单续付（`POST /orders/:orderNo/pay`，需登录）。
  ///
  /// 为列表里一笔待支付订单重新生成微信/支付宝拉起参数（沿用原支付渠道）；订单创建超过
  /// 30 分钟返回 [OrdersResumePaymentResultCode.expired]，已支付返回
  /// [OrdersResumePaymentResultCode.confirmed]，两者都不携带支付参数。
  /// 支付宝订单缺少已保存凭证时抛 `ORDER_PAYMENT_CREDENTIAL_MISSING`(409)：这笔订单已不可支付，
  /// 由 [OrdersMessages.presentFailure] 提示重新下单（重试不会成功）。
  Future<OrdersResumePaymentResult> resumeOrderPayment({
    required String orderNo,
    required OrdersPaymentMethod paymentMethod,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '/coalballpet/orders/${Uri.encodeComponent(orderNo)}/pay',
      const <String, Object?>{},
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return OrdersResumePaymentResult(
      orderId: reader.requiredString('orderId'),
      orderNo: reader.requiredString('orderNo'),
      resultCode: _resumePaymentResultCode(reader.requiredString('resultCode')),
      createdAt: reader.requiredUnixDateTime('createdAt'),
      payment: _paymentLaunch(reader, paymentMethod),
    );
  }

  /// 校验 App Store 交易凭证并结算（`POST /orders/apple/verify`，需登录）。
  ///
  /// 请求体携带 StoreKit 交易 JWS；服务端校验通过后发放毛球或开通/排期
  /// 设备云服务套餐（`resultCode` 区分）。校验失败/商品不可用/服务暂时不可用分别返回
  /// `ORDER_APPLE_TRANSACTION_INVALID`(400) / `ORDER_APPLE_PRODUCT_NOT_FOUND`(404)
  /// / `ORDER_APPLE_IAP_DISABLED`(503)，由仓储映射到 [OrdersFailureKind]。
  Future<OrdersAppleVerifyResult> verifyAppleTransaction({
    required String signedTransaction,
    String? orderId,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(appleVerifyPath, <String, Object?>{
      'signedTransaction': signedTransaction,
      // 设备云服务套餐内购必须带 orderId：客户端先按法币目录创建 DP 待支付订单，
      // 再把该订单号随凭证上送，服务端据此把交易结算到那一笔订单上。
      if (orderId != null && orderId.isNotEmpty) 'orderId': orderId,
    }, cancellation: cancellation);
    final reader = _jsonReader(response);
    return OrdersAppleVerifyResult(
      orderId: reader.requiredString('orderId'),
      orderNo: reader.requiredString('orderNo'),
      resultCode: _appleVerifyResultCode(reader.requiredString('resultCode')),
      creditedPoints: reader.optionalInt64('creditedPoints') ?? 0,
      balance: reader.optionalInt64('balance') ?? 0,
      paidAt: reader.optionalUnixDateTime('paidAt'),
    );
  }
}

OrdersMembershipPeriod _membershipPeriod(String value) {
  return switch (value) {
    'MEMBERSHIP_PERIOD_MONTH' => OrdersMembershipPeriod.month,
    'MEMBERSHIP_PERIOD_QUARTER' => OrdersMembershipPeriod.quarter,
    'MEMBERSHIP_PERIOD_YEAR' => OrdersMembershipPeriod.year,
    _ => OrdersMembershipPeriod.unknown,
  };
}

OrdersAppleVerifyResultCode _appleVerifyResultCode(String value) {
  return switch (value) {
    'POINTS_CREDITED' => OrdersAppleVerifyResultCode.pointsCredited,
    'DEVICE_PACKAGE_ACTIVATED' =>
      OrdersAppleVerifyResultCode.devicePackageActivated,
    _ => OrdersAppleVerifyResultCode.unknown,
  };
}

OrdersPaymentMethod _paymentMethod(String value) {
  return switch (value) {
    'PAYMENT_METHOD_WECHAT' => OrdersPaymentMethod.wechat,
    'PAYMENT_METHOD_ALIPAY' => OrdersPaymentMethod.alipay,
    'PAYMENT_METHOD_APPLE' => OrdersPaymentMethod.apple,
    _ => OrdersPaymentMethod.unknown,
  };
}

/// 法币下单请求里的支付方式机器码（**唯一实现**）。
String ordersPaymentMethodName(OrdersPaymentMethod method) {
  return switch (method) {
    OrdersPaymentMethod.wechat => 'PAYMENT_METHOD_WECHAT',
    OrdersPaymentMethod.alipay => 'PAYMENT_METHOD_ALIPAY',
    OrdersPaymentMethod.apple => 'PAYMENT_METHOD_APPLE',
    OrdersPaymentMethod.unknown => 'PAYMENT_METHOD_UNSPECIFIED',
  };
}

/// 解析设备云服务套餐法币下单响应（`codex/api/service_gateway_api.md` §8.16.1）。
///
/// 提成公开纯函数是为了让契约解析能脱网回归：云回看 / 全能 AI 两个落地页
/// 共用这条下单链路，解析错了两页一起错。
///
/// [paymentMethod] 决定 `payment` 分支：微信/支付宝解析渠道参数，Apple 恒为
/// `null`（iOS 走 StoreKit，服务端不下发本地拉起参数）。
OrdersDevicePackagePurchaseResult parseDeviceServicePackagePurchaseResult(
  Map<String, Object?> source,
  OrdersPaymentMethod paymentMethod,
) {
  final reader = _jsonReader(source);
  final package = reader.optionalObject('package');
  if (package == null) {
    throw const FormatException('package must be an object.');
  }
  return OrdersDevicePackagePurchaseResult(
    orderId: reader.requiredString('orderId'),
    deviceId: reader.optionalString('deviceId') ?? '',
    package: parseDeviceServicePackageOffer(package).toDomain(),
    resultCode: _devicePackagePurchaseResultCode(
      reader.requiredString('resultCode'),
    ),
    effectiveAt: reader.optionalUnixDateTime('effectiveAt'),
    expiresAt: reader.optionalUnixDateTime('expiresAt'),
    payment: _paymentLaunch(reader, paymentMethod),
  );
}

/// 设备云服务套餐法币下单结果码；契约外值落成 unknown 而不是抛错。
OrdersDevicePackagePurchaseResultCode _devicePackagePurchaseResultCode(
  String value,
) => switch (value) {
  'PAYMENT_PENDING' => OrdersDevicePackagePurchaseResultCode.paymentPending,
  'PAYMENT_CONFIRMED' => OrdersDevicePackagePurchaseResultCode.paymentConfirmed,
  _ => OrdersDevicePackagePurchaseResultCode.unknown,
};

OrdersPaymentLaunch? _paymentLaunch(
  JsonReader reader,
  OrdersPaymentMethod method,
) {
  final nested =
      reader.optionalObject('payment') ??
      reader.optionalObject('payParams') ??
      reader.optionalObject('paymentParams') ??
      reader.optionalObject('channelParams');
  final paymentSource = nested ?? reader.source;
  final channelSource = switch (method) {
    OrdersPaymentMethod.alipay => paymentSource['alipay'],
    OrdersPaymentMethod.wechat => paymentSource['wechat'],
    // App Store 内购不需要本地拉起参数。
    OrdersPaymentMethod.apple => null,
    OrdersPaymentMethod.unknown => null,
  };
  final source = channelSource is Map
      ? _stringKeyed(channelSource, 'payment')
      : paymentSource;
  final alipayOrderInfo = _firstString(source, const [
    'orderInfo',
    'orderStr',
    'orderString',
    'paymentParam',
    'PaymentParam',
  ]);
  final appId = _firstString(source, const [
    'appId',
    'appid',
    'wechatAppId',
    'AppID',
    'AppId',
  ]);
  final partnerId = _firstString(source, const [
    'partnerId',
    'partnerid',
    'mchId',
    'mchid',
    'PartnerId',
  ]);
  final prepayId = _firstString(source, const [
    'prepayId',
    'prepayid',
    'PrepayID',
  ]);
  final nonceStr = _firstString(source, const [
    'nonceStr',
    'noncestr',
    'NonceStr',
  ]);
  final timestamp = _firstString(source, const [
    'timestamp',
    'timeStamp',
    'Timestamp',
  ]);
  final sign = _firstString(source, const ['sign', 'signStr', 'Sign']);
  final packageValue = _firstString(source, const [
    'package',
    'packageValue',
    'Package',
  ]);
  final universalLink = _firstString(source, const [
    'universalLink',
    'wechatUniversalLink',
    'UniversalLink',
  ]);
  final launch = OrdersPaymentLaunch(
    method: method,
    alipayOrderInfo: alipayOrderInfo,
    wechatAppId: appId,
    wechatPartnerId: partnerId,
    wechatPrepayId: prepayId,
    wechatNonceStr: nonceStr,
    wechatTimestamp: timestamp,
    wechatSign: sign,
    wechatPackageValue: packageValue,
    wechatUniversalLink: universalLink,
  );
  return launch.isLaunchable ? launch : null;
}

String? _firstString(Map<String, Object?> source, List<String> keys) {
  for (final key in keys) {
    final value = source[key];
    if (value is String && value.trim().isNotEmpty) return value;
    if (value is num) return value.toString();
  }
  return null;
}

OrdersCloudStoragePlan _parseCloudStoragePlan(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return OrdersCloudStoragePlan(
    planCode: reader.requiredString('planCode'),
    retentionDays: reader.requiredInt('retentionDays'),
    cycleType: _cloudStorageCycleType(reader.requiredString('cycleType')),
    durationDays: reader.requiredInt('durationDays'),
    costPoints: reader.requiredInt64('costPoints'),
    autoRenew: reader.requiredBool('autoRenew'),
    name: reader.requiredString('name'),
    description: reader.requiredString('description'),
    badgeCode: reader.optionalString('badgeCode') ?? '',
    discountBasisPoints: reader.optionalInt('discountBasisPoints') ?? 10000,
    payableCostPoints: reader.optionalInt64('payableCostPoints') ?? 0,
  );
}

OrdersCloudStorageCycleType _cloudStorageCycleType(String value) {
  return switch (value) {
    'CLOUD_STORAGE_CYCLE_MONTH' => OrdersCloudStorageCycleType.month,
    'CLOUD_STORAGE_CYCLE_QUARTER' => OrdersCloudStorageCycleType.quarter,
    'CLOUD_STORAGE_CYCLE_CONTINUOUS' => OrdersCloudStorageCycleType.continuous,
    'CLOUD_STORAGE_CYCLE_YEAR' => OrdersCloudStorageCycleType.year,
    _ => OrdersCloudStorageCycleType.unknown,
  };
}

OrdersUserOrder _parseUserOrder(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return OrdersUserOrder(
    orderId: reader.requiredString('orderId'),
    orderNo: reader.requiredString('orderNo'),
    category: _userOrderCategory(reader.requiredString('category')),
    state: _userOrderPaymentState(reader.requiredString('state')),
    paymentMethod: _paymentMethod(reader.optionalString('paymentMethod') ?? ''),
    amountMinor: reader.requiredInt64('amountMinor'),
    pointAmount: reader.optionalInt64('pointAmount') ?? 0,
    currency: reader.optionalString('currency') ?? 'CNY',
    paidAt: reader.optionalUnixDateTime('paidAt'),
    createdAt: reader.requiredUnixDateTime('createdAt'),
    membership: _parseUserOrderMembership(reader.optionalObject('membership')),
    points: _parseUserOrderPoints(reader.optionalObject('points')),
    // 设备云服务套餐快照：与法币目录项同结构，复用同一份字段映射。
    devicePackage: switch (reader.optionalObject('devicePackage')) {
      final Map<String, Object?> package => parseDeviceServicePackageOffer(
        package,
      ).toDomain(),
      _ => null,
    },
    extra: switch (reader.optionalObject('extra')) {
      final Map<String, Object?> extra => _parseUserOrderExtra(extra),
      _ => null,
    },
  );
}

/// 解析新增订单来源的通用展示快照；服务端为空对象时返回 null。
OrdersUserOrderExtra? _parseUserOrderExtra(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  final extra = OrdersUserOrderExtra(
    productName: reader.optionalString('productName') ?? '',
    productSpec: reader.optionalString('productSpec') ?? '',
    merchantName: reader.optionalString('merchantName') ?? '',
    petName: reader.optionalString('petName') ?? '',
    scheduledAt: reader.optionalUnixDateTime('scheduledAt'),
  );
  return extra.isEmpty ? null : extra;
}

OrdersUserOrderCategory _userOrderCategory(String value) {
  return switch (value) {
    'USER_ORDER_CATEGORY_MEMBERSHIP' => OrdersUserOrderCategory.membership,
    'USER_ORDER_CATEGORY_POINTS' => OrdersUserOrderCategory.points,
    'USER_ORDER_CATEGORY_DEVICE_SERVICE' =>
      OrdersUserOrderCategory.deviceService,
    'USER_ORDER_CATEGORY_CARE' => OrdersUserOrderCategory.care,
    _ => OrdersUserOrderCategory.unspecified,
  };
}

OrdersUserOrderPaymentState _userOrderPaymentState(String value) {
  return switch (value) {
    'USER_ORDER_PAYMENT_STATE_PENDING_PAYMENT' =>
      OrdersUserOrderPaymentState.pendingPayment,
    'USER_ORDER_PAYMENT_STATE_PAID' => OrdersUserOrderPaymentState.paid,
    'USER_ORDER_PAYMENT_STATE_FAILED' => OrdersUserOrderPaymentState.failed,
    'USER_ORDER_PAYMENT_STATE_PROCESSING' =>
      OrdersUserOrderPaymentState.processing,
    'USER_ORDER_PAYMENT_STATE_REFUNDING' =>
      OrdersUserOrderPaymentState.refunding,
    'USER_ORDER_PAYMENT_STATE_REFUNDED' => OrdersUserOrderPaymentState.refunded,
    'USER_ORDER_PAYMENT_STATE_EXPIRED' => OrdersUserOrderPaymentState.expired,
    'USER_ORDER_PAYMENT_STATE_CANCELED' => OrdersUserOrderPaymentState.canceled,
    _ => OrdersUserOrderPaymentState.unspecified,
  };
}

OrdersResumePaymentResultCode _resumePaymentResultCode(String value) {
  return switch (value) {
    'PAYMENT_PENDING' => OrdersResumePaymentResultCode.pending,
    'PAYMENT_CONFIRMED' => OrdersResumePaymentResultCode.confirmed,
    'ORDER_EXPIRED' => OrdersResumePaymentResultCode.expired,
    _ => OrdersResumePaymentResultCode.unknown,
  };
}

String _userOrderFilterName(OrdersUserOrderFilter filter) {
  return switch (filter) {
    OrdersUserOrderFilter.all => 'USER_ORDER_FILTER_UNSPECIFIED',
    OrdersUserOrderFilter.pendingPayment => 'USER_ORDER_FILTER_PENDING_PAYMENT',
    OrdersUserOrderFilter.paid => 'USER_ORDER_FILTER_PAID',
  };
}

OrdersUserOrderMembership? _parseUserOrderMembership(
  Map<String, Object?>? json,
) {
  if (json == null) return null;
  final reader = _jsonReader(json);
  return OrdersUserOrderMembership(
    period: _membershipPeriod(reader.optionalString('period') ?? ''),
    monthlyPoints: reader.optionalInt64('monthlyPoints') ?? 0,
  );
}

OrdersUserOrderPoints? _parseUserOrderPoints(Map<String, Object?>? json) {
  if (json == null) return null;
  final reader = _jsonReader(json);
  return OrdersUserOrderPoints(
    points: reader.optionalInt64('points') ?? 0,
    creditedAt: reader.optionalUnixDateTime('creditedAt'),
  );
}

OrdersCloudStorageDeviceState? _parseCloudStorageDeviceState(
  Map<String, Object?>? json,
) {
  if (json == null) return null;
  final reader = _jsonReader(json);
  return OrdersCloudStorageDeviceState(
    deviceId: reader.requiredString('deviceId'),
    activated: reader.requiredBool('activated'),
    retentionDays: reader.requiredInt('retentionDays'),
    startAt: reader.optionalUnixDateTime('startAt'),
    endAt: reader.optionalUnixDateTime('endAt'),
    autoRenew: reader.requiredBool('autoRenew'),
  );
}

/// 本 feature 的 JSON 解析配置：可选 int64 解析失败时返回 `null` 不抛错。
JsonReader _jsonReader(Map<String, Object?> source) =>
    JsonReader(source, optionalInt64ThrowsOnInvalid: false);

Map<String, Object?> _stringKeyed(Map<Object?, Object?> value, String key) {
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    if (entry.key is! String) {
      throw FormatException('$key has a non-string key.');
    }
    result[entry.key! as String] = entry.value;
  }
  return result;
}
