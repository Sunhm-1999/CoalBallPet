import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';
import 'device_service_package_api.dart';
import 'orders_models.dart';

final class OrdersApi {
  const OrdersApi(this._client);

  static const registrationGiftPath = '/furball_home/orders/registration_gift';
  static const walletSummaryPath = '/furball_home/orders/wallet/summary';
  static const taskCenterPath = '/furball_home/orders/tasks';
  static const membershipCenterPath = '/furball_home/orders/membership';
  static const membershipSchedulePath =
      '/furball_home/orders/membership/schedule';
  static const membershipPurchasePath =
      '/furball_home/orders/membership/purchase';
  static const walletTransactionsPath =
      '/furball_home/orders/wallet/transactions';
  static const pointPurchaseOptionsPath =
      '/furball_home/orders/points/purchase_options';
  static const pointPurchasePath = '/furball_home/orders/points/purchase';
  static const appleVerifyPath = '/furball_home/orders/apple/verify';
  static const furballExchangePath = '/furball_home/orders/furball_exchange';
  static const furballExchangeRedeemPath =
      '/furball_home/orders/furball_exchange/redeem';
  static const furballBenefitsPath =
      '/furball_home/orders/furball_exchange/benefits';
  static const furballExchangeRecordsPath =
      '/furball_home/orders/furball_exchange/records';
  static const furballBenefitBindPath =
      '/furball_home/orders/furball_exchange/benefits/bind';
  static const cloudStorageOverviewPath = '/furball_home/orders/cloud_storage';
  static const cloudStorageActivatePath =
      '/furball_home/orders/cloud_storage/activate';
  static const userOrdersPath = '/furball_home/orders';

  /// 单个设备法币云服务目录与开通状态：`GET .../{deviceId}/service_packages`。
  static String deviceServicePackageStatePath(String deviceId) =>
      '/furball_home/orders/devices/${Uri.encodeComponent(deviceId.trim())}'
      '/service_packages';

  /// 设备云服务套餐法币下单：`POST .../{deviceId}/service_packages/purchase`。
  static String deviceServicePackagePurchasePath(String deviceId) =>
      '${deviceServicePackageStatePath(deviceId)}/purchase';

  final AuthenticatedApiClient _client;

  Future<OrdersRegistrationGift> getRegistrationGift({
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      registrationGiftPath,
      cancellation: cancellation,
    );
    return _parseRegistrationGift(_jsonReader(response));
  }

  Future<OrdersWalletSummary> getWalletSummary({
    DateTime? startAt,
    DateTime? endAt,
    RequestCancellation? cancellation,
  }) async {
    final query = <String, String>{
      if (startAt != null) 'startAt': '${startAt.millisecondsSinceEpoch}',
      if (endAt != null) 'endAt': '${endAt.millisecondsSinceEpoch}',
    };
    final uri = Uri.parse(
      walletSummaryPath,
    ).replace(queryParameters: query.isEmpty ? null : query);
    final response = await _client.getJson(
      uri.toString(),
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return OrdersWalletSummary(
      balance: reader.requiredInt64('balance'),
      earnedThisMonth: reader.requiredInt64('earnedThisMonth'),
      spentThisMonth: reader.requiredInt64('spentThisMonth'),
      purchasedBalance: reader.requiredInt64('purchasedBalance'),
      activityBalance: reader.requiredInt64('activityBalance'),
      updatedAt: reader.requiredUnixDateTime('updatedAt'),
    );
  }

  Future<OrdersTaskCenter> getTaskCenter({
    String? petId,
    RequestCancellation? cancellation,
  }) async {
    final normalizedPetId = petId?.trim() ?? '';
    final response = await _client.getJson(
      taskCenterPath,
      query: normalizedPetId.isEmpty
          ? const <String, String>{}
          : <String, String>{'petId': normalizedPetId},
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return OrdersTaskCenter(
      balance: reader.requiredInt64('balance'),
      completedCount: reader.requiredInt('completedCount'),
      totalCount: reader.requiredInt('totalCount'),
      tasks: reader.objectList('tasks').map(_parseTaskItem).toList(),
      resetsAt: reader.optionalUnixDateTime('resetsAt'),
    );
  }

  Future<OrdersTaskClaim> claimTask({
    required String taskId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '/furball_home/orders/tasks/${Uri.encodeComponent(taskId)}/claim',
      <String, Object?>{'idempotencyKey': idempotencyKey},
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return OrdersTaskClaim(
      task: _parseTaskItem(reader.requiredObject('task')),
      creditedPoints: reader.requiredInt64('creditedPoints'),
      balance: reader.requiredInt64('balance'),
      claimedAt: reader.requiredUnixDateTime('claimedAt'),
    );
  }

  Future<OrdersMembershipCenter> getMembershipCenter({
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      membershipCenterPath,
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return OrdersMembershipCenter(
      balance: reader.requiredInt64('balance'),
      current: _parseMembershipScheduleItem(reader.requiredObject('current')),
      plans: reader.objectList('plans').map(_parseMembershipPlan).toList(),
      scheduledCount: reader.requiredInt('scheduledCount'),
      applePayEnabled: reader.optionalBool('applePayEnabled') ?? false,
    );
  }

  Future<OrdersMembershipSchedule> getMembershipSchedule({
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      membershipSchedulePath,
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return OrdersMembershipSchedule(
      items: reader
          .objectList('items')
          .map(_parseMembershipScheduleItem)
          .toList(),
    );
  }

  Future<OrdersMembershipPurchaseResult> purchaseMembership({
    required String planId,
    required OrdersPaymentMethod paymentMethod,
    required int expectedPriceMinor,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client
        .postJson(membershipPurchasePath, <String, Object?>{
          'planId': planId,
          'paymentMethod': ordersPaymentMethodName(paymentMethod),
          'expectedPriceMinor': '$expectedPriceMinor',
          'idempotencyKey': idempotencyKey,
        }, cancellation: cancellation);
    final reader = _jsonReader(response);
    final schedule = reader.optionalObject('schedule');
    return OrdersMembershipPurchaseResult(
      orderId: reader.requiredString('orderId'),
      resultCode: _membershipPurchaseResultCode(
        reader.requiredString('resultCode'),
      ),
      schedule: schedule == null
          ? null
          : _parseMembershipScheduleItem(schedule),
      paidAt: reader.optionalUnixDateTime('paidAt'),
      payment: _paymentLaunch(reader, paymentMethod),
    );
  }

  Future<OrdersWalletTransactionsPage> getWalletTransactions({
    DateTime? startAt,
    DateTime? endAt,
    OrdersWalletTransactionDirection? direction,
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) async {
    final query = <String, String>{
      'page': '$page',
      'pageSize': '$pageSize',
      if (startAt != null) 'startAt': '${startAt.millisecondsSinceEpoch}',
      if (endAt != null) 'endAt': '${endAt.millisecondsSinceEpoch}',
      if (direction != null &&
          direction != OrdersWalletTransactionDirection.unknown)
        'direction': _walletDirectionName(direction),
    };
    final uri = Uri.parse(
      walletTransactionsPath,
    ).replace(queryParameters: query);
    final response = await _client.getJson(
      uri.toString(),
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return OrdersWalletTransactionsPage(
      transactions: reader
          .objectList('transactions')
          .map(_parseWalletTransaction)
          .toList(),
      total: reader.requiredInt64('total'),
      page: reader.requiredInt('page'),
      pageSize: reader.requiredInt('pageSize'),
    );
  }

  Future<OrdersPointPurchaseOptions> getPointPurchaseOptions({
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      pointPurchaseOptionsPath,
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return OrdersPointPurchaseOptions(
      balance: reader.requiredInt64('balance'),
      options: reader
          .objectList('options')
          .map(_parsePointPurchaseOption)
          .toList(),
      applePayEnabled: reader.optionalBool('applePayEnabled') ?? false,
    );
  }

  Future<OrdersPointPurchaseResult> purchasePoints({
    required String optionId,
    required OrdersPaymentMethod paymentMethod,
    required int expectedPriceMinor,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client
        .postJson(pointPurchasePath, <String, Object?>{
          'optionId': optionId,
          'paymentMethod': ordersPaymentMethodName(paymentMethod),
          'expectedPriceMinor': '$expectedPriceMinor',
          'idempotencyKey': idempotencyKey,
        }, cancellation: cancellation);
    final reader = _jsonReader(response);
    return OrdersPointPurchaseResult(
      orderId: reader.requiredString('orderId'),
      creditedPoints: reader.optionalInt64('creditedPoints') ?? 0,
      balance: reader.optionalInt64('balance') ?? 0,
      paymentMethod: _paymentMethod(reader.requiredString('paymentMethod')),
      paidAt: reader.optionalUnixDateTime('paidAt'),
      resultCode: reader.optionalString('resultCode'),
      payment: _paymentLaunch(reader, paymentMethod),
    );
  }

  /// 兑换概览：当前毛球余额 + 可兑换权益目录 + 在架限时活动
  /// （`GET /orders/furball_exchange`）。
  ///
  /// `serverTimeMs` 与 `campaigns` 是限时活动一起下发的新字段：旧版本服务端不下发时
  /// 按「0 + 空列表」处理（客户端不展示活动入口与倒计时），不影响余额与目录。
  Future<OrdersFurballExchangeOverview> getFurballExchangeOverview({
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      furballExchangePath,
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return OrdersFurballExchangeOverview(
      balance: reader.requiredInt64('balance'),
      items: reader
          .objectList('items')
          .map(_parseFurballExchangeItem)
          .toList(growable: false),
      campaigns: reader
          .objectList('campaigns')
          .map(_parseFurballCampaign)
          .toList(growable: false),
      serverTimeMs: reader.optionalInt64('serverTimeMs') ?? 0,
    );
  }

  /// 兑换权益（`POST /orders/furball_exchange/redeem`）。
  ///
  /// [expectedCostPoints] 是确认弹窗上展示的实扣毛球数（**按发起入口取价**）；服务端在扣费前按
  /// **同一下单时刻**重算并比对，不一致返回 `ORDER_PRICE_CHANGED` 且**不扣费**——
  /// 活动在「看价」与「确认」之间开始/结束、目录调价、会员档位变化都靠它兜住。
  /// 传 0 表示不复核（旧行为），页面永远传确认时展示的那个数。
  /// [campaignCode] 非空＝这次兑换**从限时活动页发起**，服务端才按活动价扣费（要求该活动当前
  /// 有效、且权益在活动参与权益里）；货架 / 商品详情传空串，一律按会员折后价。
  Future<OrdersFurballExchangeRedeemResult> redeemFurballExchange({
    required String itemCode,
    required String idempotencyKey,
    int expectedCostPoints = 0,
    String campaignCode = '',
    RequestCancellation? cancellation,
  }) async {
    final response = await _client
        .postJson(furballExchangeRedeemPath, <String, Object?>{
          'itemCode': itemCode,
          'idempotencyKey': idempotencyKey,
          'expectedCostPoints': '$expectedCostPoints',
          'campaignCode': campaignCode,
        }, cancellation: cancellation);
    final reader = _jsonReader(response);
    return OrdersFurballExchangeRedeemResult(
      itemCode: reader.requiredString('itemCode'),
      costPoints: reader.requiredInt64('costPoints'),
      balance: reader.requiredInt64('balance'),
      alreadyRedeemed: reader.requiredBool('alreadyRedeemed'),
      redeemedAt:
          reader.optionalUnixDateTime('redeemedAt') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      benefitId: reader.requiredString('benefitId'),
      benefitStatus: _furballBenefitStatus(
        reader.requiredString('benefitStatus'),
      ),
    );
  }

  /// 我的权益分页列表（`GET /orders/furball_exchange/benefits`）。
  Future<OrdersFurballBenefitsPage> getFurballBenefits({
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) async {
    final query = <String, String>{'page': '$page', 'pageSize': '$pageSize'};
    final uri = Uri.parse(furballBenefitsPath).replace(queryParameters: query);
    final response = await _client.getJson(
      uri.toString(),
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return OrdersFurballBenefitsPage(
      benefits: reader
          .objectList('benefits')
          .map(_parseFurballBenefit)
          .toList(growable: false),
      total: reader.requiredInt64('total'),
      page: reader.requiredInt('page'),
      pageSize: reader.requiredInt('pageSize'),
    );
  }

  /// 兑换记录分页列表（`GET /orders/furball_exchange/records`）。
  ///
  /// 返回兑换台账（服务图标/标题由客户端按 `itemCode` 本地化映射），
  /// 花费毛球与兑换时间来自服务端快照；每条记录还带上这条兑换对应权益实例的绑定
  /// 状态与已绑定设备名称，记录页据此展示「未绑定设备 / 已绑定设备 xxx」。
  Future<OrdersFurballExchangeRecordsPage> getFurballExchangeRecords({
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) async {
    final query = <String, String>{'page': '$page', 'pageSize': '$pageSize'};
    final uri = Uri.parse(
      furballExchangeRecordsPath,
    ).replace(queryParameters: query);
    final response = await _client.getJson(
      uri.toString(),
      cancellation: cancellation,
    );
    final reader = _jsonReader(response);
    return OrdersFurballExchangeRecordsPage(
      records: reader
          .objectList('records')
          .map(_parseFurballExchangeRecord)
          .toList(growable: false),
      total: reader.requiredInt64('total'),
      page: reader.requiredInt('page'),
      pageSize: reader.requiredInt('pageSize'),
    );
  }

  /// 绑定权益到设备（`POST /orders/furball_exchange/benefits/bind`）。
  Future<OrdersFurballBenefit> bindFurballBenefit({
    required String benefitId,
    required String deviceId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client
        .postJson(furballBenefitBindPath, <String, Object?>{
          'benefitId': benefitId,
          'deviceId': deviceId,
          'idempotencyKey': idempotencyKey,
        }, cancellation: cancellation);
    return _parseFurballBenefit(
      _jsonReader(response).requiredObject('benefit'),
    );
  }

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
  /// `POST /furball_home/orders/devices/{deviceId}/service_packages/purchase`。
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
  /// 返回当前账号七类订单（会员/毛球/设备云服务/专属形象解锁/小屋软装/
  /// 小屋设备包/护理预约），按创建时间倒序；`filter` 缺省（`all`）时省略参数，
  /// 服务端按全部订单返回（含已取消）。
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
      '/furball_home/orders/${Uri.encodeComponent(orderNo)}/pay',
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
  /// 会员（`resultCode` 区分）。校验失败/商品不可用/服务暂时不可用分别返回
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
      // 会员购买与毛球增购不带（服务端按商品 ID 反查目录）。
      if (orderId != null && orderId.isNotEmpty) 'orderId': orderId,
    }, cancellation: cancellation);
    final reader = _jsonReader(response);
    final schedule = reader.optionalObject('schedule');
    return OrdersAppleVerifyResult(
      orderId: reader.requiredString('orderId'),
      orderNo: reader.requiredString('orderNo'),
      resultCode: _appleVerifyResultCode(reader.requiredString('resultCode')),
      creditedPoints: reader.optionalInt64('creditedPoints') ?? 0,
      balance: reader.optionalInt64('balance') ?? 0,
      schedule: schedule == null
          ? null
          : _parseMembershipScheduleItem(schedule),
      paidAt: reader.optionalUnixDateTime('paidAt'),
    );
  }
}

OrdersRegistrationGift _parseRegistrationGift(JsonReader reader) {
  return OrdersRegistrationGift(
    amount: reader.requiredInt64('amount'),
    balance: reader.requiredInt64('balance'),
    status: _registrationGiftStatus(reader.requiredString('status')),
    reasonCode: reader.requiredString('reasonCode'),
    grantedAt: reader.requiredUnixDateTime('grantedAt'),
  );
}

OrdersRegistrationGiftStatus _registrationGiftStatus(String value) {
  return switch (value) {
    'REGISTRATION_GIFT_STATUS_GRANTED' => OrdersRegistrationGiftStatus.granted,
    _ => OrdersRegistrationGiftStatus.unknown,
  };
}

OrdersTaskItem _parseTaskItem(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return OrdersTaskItem(
    taskId: reader.requiredString('taskId'),
    taskCode: reader.requiredString('taskCode'),
    groupCode: reader.requiredString('groupCode'),
    progress: reader.requiredInt('progress'),
    target: reader.requiredInt('target'),
    rewardPoints: reader.requiredInt64('rewardPoints'),
    status: _taskStatus(reader.requiredString('status')),
  );
}

OrdersTaskStatus _taskStatus(String value) {
  return switch (value) {
    'TASK_STATUS_IN_PROGRESS' => OrdersTaskStatus.inProgress,
    'TASK_STATUS_CLAIMABLE' => OrdersTaskStatus.claimable,
    'TASK_STATUS_CLAIMED' => OrdersTaskStatus.claimed,
    _ => OrdersTaskStatus.unknown,
  };
}

OrdersMembershipPlan _parseMembershipPlan(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return OrdersMembershipPlan(
    planId: reader.optionalString('planId'),
    tier: _membershipTier(reader.requiredString('tier')),
    period: _membershipPeriod(reader.optionalString('period') ?? ''),
    priceMinor: reader.optionalInt64('priceMinor') ?? 0,
    currency: reader.optionalString('currency') ?? 'CNY',
    monthlyPoints: reader.optionalInt64('monthlyPoints') ?? 0,
    cloudPlaybackDays: reader.optionalInt('cloudPlaybackDays') ?? 0,
    aiLevelCode: reader.optionalString('aiLevelCode') ?? '',
    mallDiscountBasisPoints: reader.optionalInt('mallDiscountBasisPoints') ?? 0,
    appleProductId: reader.optionalString('appleProductId'),
  );
}

OrdersMembershipScheduleItem _parseMembershipScheduleItem(
  Map<String, Object?> json,
) {
  final reader = _jsonReader(json);
  return OrdersMembershipScheduleItem(
    scheduleId: reader.optionalString('scheduleId'),
    plan: _parseMembershipPlan(reader.requiredObject('plan')),
    statusCode: reader.requiredString('statusCode'),
    effectiveAt: reader.optionalUnixDateTime('effectiveAt'),
    expiresAt: reader.optionalUnixDateTime('expiresAt'),
    paymentMethod: _paymentMethod(reader.optionalString('paymentMethod') ?? ''),
    paidAt: reader.optionalUnixDateTime('paidAt'),
    orderId: reader.optionalString('orderId'),
  );
}

OrdersMembershipTier _membershipTier(String value) {
  return switch (value) {
    'MEMBERSHIP_TIER_FREE' => OrdersMembershipTier.free,
    'MEMBERSHIP_TIER_GOLD' => OrdersMembershipTier.gold,
    'MEMBERSHIP_TIER_PLATINUM' => OrdersMembershipTier.platinum,
    'MEMBERSHIP_TIER_DIAMOND' => OrdersMembershipTier.diamond,
    'MEMBERSHIP_TIER_PREMIUM' => OrdersMembershipTier.premium,
    _ => OrdersMembershipTier.unknown,
  };
}

OrdersMembershipPeriod _membershipPeriod(String value) {
  return switch (value) {
    'MEMBERSHIP_PERIOD_MONTH' => OrdersMembershipPeriod.month,
    'MEMBERSHIP_PERIOD_QUARTER' => OrdersMembershipPeriod.quarter,
    'MEMBERSHIP_PERIOD_YEAR' => OrdersMembershipPeriod.year,
    _ => OrdersMembershipPeriod.unknown,
  };
}

OrdersMembershipPurchaseResultCode _membershipPurchaseResultCode(String value) {
  return switch (value) {
    'MEMBERSHIP_ACTIVATED' => OrdersMembershipPurchaseResultCode.activated,
    'MEMBERSHIP_SCHEDULED' => OrdersMembershipPurchaseResultCode.scheduled,
    'PAYMENT_PENDING' => OrdersMembershipPurchaseResultCode.pending,
    _ => OrdersMembershipPurchaseResultCode.unknown,
  };
}

OrdersAppleVerifyResultCode _appleVerifyResultCode(String value) {
  return switch (value) {
    'POINTS_CREDITED' => OrdersAppleVerifyResultCode.pointsCredited,
    'MEMBERSHIP_ACTIVATED' => OrdersAppleVerifyResultCode.membershipActivated,
    'MEMBERSHIP_SCHEDULED' => OrdersAppleVerifyResultCode.membershipScheduled,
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

/// 法币下单请求里的支付方式机器码（**唯一实现**：设备套餐 / 专属形象解锁
/// 两处下单共用，见 `pet_spine_avatar_api.dart` 的 `purchaseUnlock`）。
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

/// 解析**宠物维度**法币下单响应（契约见 `codex/api/service_gateway_api.md` §8.16.2）。
///
/// 专属形象「解锁全部动作」（`…/avatar/spine/pet/unlock/purchase`）
/// **同构**：回 `petId` 而不是 `deviceId`，
/// 下单设备 / 商品由服务端按宠物解析，客户端不提交也不可指定。两处共用这一份解析，
/// 设备套餐那条另走 [parseDeviceServicePackagePurchaseResult]（它回的是 `deviceId`）。
OrdersDevicePackagePurchaseResult parsePetScopedPackagePurchaseResult(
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
    petId: reader.optionalString('petId') ?? '',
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

/// 解析任意法币下单响应里的渠道拉起参数。
///
/// 形状与设备套餐一致：`payment`（或 `payParams` / `paymentParams` /
/// `channelParams`）里按渠道再嵌一层，如
/// `{"wechat": {"appId": ..., "prepayId": ..., "nonceStr": ..., "timestamp": ...,
/// "sign": ..., "partnerId": ..., "package": ...}}`。
///
/// 小屋软装 / 设备操作下单（`room/soft/purchase`、`room/device_ops/purchase`）
/// 与服务端现有 `createAppPayParams` 共用同一种参数，所以复用这一份解析，
/// 不再复制一套字段别名。
OrdersPaymentLaunch? parseOrdersPaymentLaunch(
  Map<String, Object?> source,
  OrdersPaymentMethod method,
) => _paymentLaunch(_jsonReader(source), method);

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

OrdersWalletTransaction _parseWalletTransaction(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return OrdersWalletTransaction(
    transactionId: reader.requiredString('transactionId'),
    direction: _walletDirection(reader.requiredString('direction')),
    amount: reader.requiredInt64('amount'),
    balanceAfter: reader.requiredInt64('balanceAfter'),
    reasonCode: reader.requiredString('reasonCode'),
    occurredAt: reader.requiredUnixDateTime('occurredAt'),
  );
}

OrdersWalletTransactionDirection _walletDirection(String value) {
  return switch (value) {
    'WALLET_TRANSACTION_DIRECTION_CREDIT' =>
      OrdersWalletTransactionDirection.credit,
    'WALLET_TRANSACTION_DIRECTION_DEBIT' =>
      OrdersWalletTransactionDirection.debit,
    _ => OrdersWalletTransactionDirection.unknown,
  };
}

String _walletDirectionName(OrdersWalletTransactionDirection direction) {
  return switch (direction) {
    OrdersWalletTransactionDirection.credit =>
      'WALLET_TRANSACTION_DIRECTION_CREDIT',
    OrdersWalletTransactionDirection.debit =>
      'WALLET_TRANSACTION_DIRECTION_DEBIT',
    OrdersWalletTransactionDirection.unknown => '',
  };
}

OrdersPointPurchaseOption _parsePointPurchaseOption(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return OrdersPointPurchaseOption(
    optionId: reader.requiredString('optionId'),
    points: reader.requiredInt64('points'),
    priceMinor: reader.requiredInt64('priceMinor'),
    currency: reader.optionalString('currency') ?? 'CNY',
    badgeCode: reader.optionalString('badgeCode') ?? '',
    discountBasisPoints: reader.optionalInt('discountBasisPoints') ?? 10000,
    payablePriceMinor: reader.optionalInt64('payablePriceMinor') ?? 0,
    appleProductId: reader.optionalString('appleProductId'),
  );
}

OrdersFurballExchangeItem _parseFurballExchangeItem(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return OrdersFurballExchangeItem(
    itemCode: reader.requiredString('itemCode'),
    costPoints: reader.requiredInt64('costPoints'),
    redeemed: reader.requiredBool('redeemed'),
    name: reader.requiredString('name'),
    // 描述（卡面副标题）允许为空串：运营可能把「已包含在标题里」的重复副标题清空，
    // 服务端会原样下发 `""`。这里若按必填非空串解析，`FormatException` 会把**整条**
    // 目录判成契约错误，货架直接变成「服务响应异常」——一项副标题为空不该拖垮整页。
    // 展示侧本来就按「空描述不占位」处理（`welfare_mall_widgets.dart` /
    // `welfare_product_layer.dart` 均以 `description.trim().isNotEmpty` 判空）。
    description: reader.optionalString('description') ?? '',
    deviceRequirement: _furballExchangeDeviceRequirement(
      reader.requiredString('deviceRequirement'),
    ),
    validityDays: reader.requiredInt('validityDays'),
    discountBasisPoints: reader.optionalInt('discountBasisPoints') ?? 10000,
    payableCostPoints: reader.optionalInt64('payableCostPoints') ?? 0,
    // 活动价（活动页那条链路的实扣价）；旧版本服务端不下发时为 0，
    // 展示侧据此按「该件没有活动价」处理（见 FurballExchangeItem.payableCostFor）。
    campaignPayableCostPoints:
        reader.optionalInt64('campaignPayableCostPoints') ?? 0,
  );
}

OrdersFurballExchangeDeviceRequirement _furballExchangeDeviceRequirement(
  String value,
) {
  return switch (value) {
    'FURBALL_EXCHANGE_DEVICE_REQUIREMENT_COLLAR' =>
      OrdersFurballExchangeDeviceRequirement.collar,
    'FURBALL_EXCHANGE_DEVICE_REQUIREMENT_CAMERA' =>
      OrdersFurballExchangeDeviceRequirement.camera,
    _ => OrdersFurballExchangeDeviceRequirement.unspecified,
  };
}

OrdersFurballCampaign _parseFurballCampaign(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return OrdersFurballCampaign(
    campaignCode: reader.requiredString('campaignCode'),
    family: _furballCampaignFamily(reader.requiredString('family')),
    // 参与权益码是字符串数组：服务端保证都在在架目录内，客户端不再二次过滤，
    // 缺失（旧版本）时按「没有参与权益」处理，活动页会因此不展示覆盖套餐数。
    itemCodes: reader.stringList('itemCodes'),
    startsAt:
        reader.optionalUnixDateTime('startsAtMs') ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    // 0 表示长期有效：契约里 endsAtMs = 0 就是「没有结束时刻」，不能当成 1970 年。
    endsAt: reader.optionalUnixDateTime('endsAtMs'),
    status: _furballCampaignStatus(reader.requiredString('status')),
    // 海报：对象键是稳定标识（客户端按它做本地缓存键），地址是本次现签的下载地址。
    // 两个字段都缺省（旧版本服务端 / 未配置对象存储）时按「没有海报」处理。
    heroObjectKey: reader.optionalString('heroObjectKey') ?? '',
    heroImageUrl: reader.optionalString('heroImageUrl') ?? '',
  );
}

OrdersFurballCampaignFamily _furballCampaignFamily(String value) {
  return switch (value) {
    'FURBALL_EXCHANGE_CAMPAIGN_FAMILY_CLOUD' =>
      OrdersFurballCampaignFamily.cloud,
    'FURBALL_EXCHANGE_CAMPAIGN_FAMILY_AI' => OrdersFurballCampaignFamily.ai,
    _ => OrdersFurballCampaignFamily.unspecified,
  };
}

OrdersFurballCampaignStatus _furballCampaignStatus(String value) {
  return switch (value) {
    'FURBALL_EXCHANGE_CAMPAIGN_STATUS_UPCOMING' =>
      OrdersFurballCampaignStatus.upcoming,
    'FURBALL_EXCHANGE_CAMPAIGN_STATUS_ACTIVE' =>
      OrdersFurballCampaignStatus.active,
    _ => OrdersFurballCampaignStatus.unspecified,
  };
}

OrdersFurballBenefit _parseFurballBenefit(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return OrdersFurballBenefit(
    benefitId: reader.requiredString('benefitId'),
    itemCode: reader.requiredString('itemCode'),
    status: _furballBenefitStatus(reader.requiredString('status')),
    redeemedAt:
        reader.optionalUnixDateTime('redeemedAt') ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    deviceId: reader.optionalString('deviceId') ?? '',
    deviceName: reader.optionalString('deviceName') ?? '',
    petId: reader.optionalString('petId') ?? '',
    boundAt: reader.optionalUnixDateTime('boundAt'),
    startAt: reader.optionalUnixDateTime('startAt'),
    endAt: reader.optionalUnixDateTime('endAt'),
  );
}

OrdersFurballBenefitStatus _furballBenefitStatus(String value) {
  return switch (value) {
    'FURBALL_BENEFIT_STATUS_PENDING' => OrdersFurballBenefitStatus.pending,
    'FURBALL_BENEFIT_STATUS_BOUND' => OrdersFurballBenefitStatus.bound,
    _ => OrdersFurballBenefitStatus.unspecified,
  };
}

OrdersFurballExchangeRecord _parseFurballExchangeRecord(
  Map<String, Object?> json,
) {
  final reader = _jsonReader(json);
  // 绑定状态与设备名是随记录一起下发的新字段：旧版本服务端不下发时按
  // 「状态未知、设备名为空」处理，客户端只是不显示状态，不影响台账其它内容。
  final statusValue = reader.optionalString('status');
  return OrdersFurballExchangeRecord(
    recordId: reader.requiredString('recordId'),
    itemCode: reader.requiredString('itemCode'),
    costPoints: reader.requiredInt64('costPoints'),
    redeemedAt: reader.requiredUnixDateTime('redeemedAt'),
    status: statusValue == null
        ? OrdersFurballBenefitStatus.unspecified
        : _furballBenefitStatus(statusValue),
    deviceName: reader.optionalString('deviceName') ?? '',
  );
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
    itemCount: reader.optionalInt('itemCount') ?? 0,
    bundle: reader.optionalBool('bundle') ?? false,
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
    planId: reader.optionalString('planId') ?? '',
    tier: _membershipTier(reader.requiredString('tier')),
    period: _membershipPeriod(reader.optionalString('period') ?? ''),
    monthlyPoints: reader.optionalInt64('monthlyPoints') ?? 0,
    cloudPlaybackDays: reader.optionalInt('cloudPlaybackDays') ?? 0,
    aiLevelCode: reader.optionalString('aiLevelCode') ?? '',
    mallDiscountBasisPoints: reader.optionalInt('mallDiscountBasisPoints') ?? 0,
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
