import 'device_service_package_models.dart';

enum OrdersMembershipPeriod { month, quarter, year, unknown }

enum OrdersPaymentMethod { wechat, alipay, apple, unknown }

final class OrdersPaymentLaunch {
  const OrdersPaymentLaunch({
    required this.method,
    this.alipayOrderInfo,
    this.wechatAppId,
    this.wechatPartnerId,
    this.wechatPrepayId,
    this.wechatNonceStr,
    this.wechatTimestamp,
    this.wechatSign,
    this.wechatPackageValue,
    this.wechatUniversalLink,
  });

  final OrdersPaymentMethod method;
  final String? alipayOrderInfo;
  final String? wechatAppId;
  final String? wechatPartnerId;
  final String? wechatPrepayId;
  final String? wechatNonceStr;
  final String? wechatTimestamp;
  final String? wechatSign;
  final String? wechatPackageValue;
  final String? wechatUniversalLink;

  bool get isLaunchable {
    return switch (method) {
      OrdersPaymentMethod.alipay => (alipayOrderInfo ?? '').isNotEmpty,
      OrdersPaymentMethod.wechat =>
        (wechatPrepayId ?? '').isNotEmpty &&
            (wechatNonceStr ?? '').isNotEmpty &&
            (wechatTimestamp ?? '').isNotEmpty &&
            (wechatSign ?? '').isNotEmpty,
      // App Store 内购不走本地拉起第三方支付，没有可启动参数。
      OrdersPaymentMethod.apple => false,
      OrdersPaymentMethod.unknown => false,
    };
  }
}

/// 设备云服务套餐法币下单结果码（`resultCode`）。
enum OrdersDevicePackagePurchaseResultCode {
  /// 已创建待支付订单，需客户端拉起支付渠道。
  paymentPending,

  /// 同幂等键重试且订单已支付：服务端回放首次开通结果，无需再拉起支付。
  paymentConfirmed,

  /// 未知结果码（契约外值，防御性兜底）。
  unknown,
}

/// 设备云服务套餐法币下单结果
/// （`POST /coalballpet/orders/devices/{deviceId}/service_packages/purchase`）。
///
/// **支付渠道确认成功前不建立任何权益**：`paymentPending` 只代表订单已创建，
/// 客户端必须拉起支付；权益以 `device_service_packages` 台账为准。
final class OrdersDevicePackagePurchaseResult {
  const OrdersDevicePackagePurchaseResult({
    required this.orderId,
    required this.package,
    required this.resultCode,
    required this.effectiveAt,
    required this.expiresAt,
    this.deviceId = '',
    this.payment,
  });

  /// 幂等创建的服务套餐订单标识（订单号前缀 `DP`）。
  final String orderId;

  /// 订单对应的设备标识（用户设备关系 ID）。
  final String deviceId;

  /// 下单所选套餐（服务端目录快照）。
  final DeviceServicePackageOffer package;

  final OrdersDevicePackagePurchaseResultCode resultCode;

  /// 权益生效时刻；待支付时为 `null`。
  final DateTime? effectiveAt;

  /// 权益到期时刻；待支付时为 `null`。
  final DateTime? expiresAt;

  /// 微信/支付宝拉起参数；`PAYMENT_METHOD_APPLE` 不带该字段（iOS 走 StoreKit）。
  final OrdersPaymentLaunch? payment;

  /// 是否已支付（同键重试回放）：此时不建议再拉起支付渠道。
  bool get isAlreadyPaid =>
      resultCode == OrdersDevicePackagePurchaseResultCode.paymentConfirmed;
}

/// 云存储套餐周期（`CLOUD_STORAGE_CYCLE_*`）。
enum OrdersCloudStorageCycleType { month, quarter, continuous, year, unknown }

/// 云存储权益开通套餐目录项（`GET /orders/cloud_storage` 的 `plans[]`）。
/// `discountBasisPoints`/`payableCostPoints` 是服务端按当前账号会员档位下发的兑换折扣
/// （10000=不打折、青铜/免费会员恒为 10000）；服务端未下发（旧版本/本地兜底）时
/// [payableCost] 回退到目录原价，行为与折扣前一致。
final class OrdersCloudStoragePlan {
  const OrdersCloudStoragePlan({
    required this.planCode,
    required this.retentionDays,
    required this.cycleType,
    required this.durationDays,
    required this.costPoints,
    required this.autoRenew,
    required this.name,
    required this.description,
    required this.badgeCode,
    this.discountBasisPoints = 10000,
    this.payableCostPoints = 0,
  });

  /// 稳定套餐码（如 `cloud-7d-month`、`cloud-7d-continuous`），开通请求原样回传。
  final String planCode;

  /// 云回看保留天数（3/7/15）。
  final int retentionDays;
  final OrdersCloudStorageCycleType cycleType;

  /// 本次开通的有效天数（包月 30 / 季度 90 / 连续包月 30 / 包年 365）。
  final int durationDays;

  /// 开通所需毛球数量（目录标准价）。
  final int costPoints;

  /// 是否连续包月自动续订。
  final bool autoRenew;

  /// 套餐展示名称与描述（副标题），由服务端目录下发。
  final String name;
  final String description;

  /// 可选营销角标机器码（如 `recommended`、`best_value`、`save_40`）；空串不展示。
  final String badgeCode;

  /// 当前会员档位的兑换折扣基点，10000 表示不打折。
  final int discountBasisPoints;

  /// 当前会员档位折后实扣毛球数；服务端未下发时为 0。
  final int payableCostPoints;

  /// 展示与余额预检应使用的实扣毛球数：优先折后值，未下发时回退目录原价。
  int get payableCost => payableCostPoints > 0 ? payableCostPoints : costPoints;

  /// 会员兑换折扣是否生效（false 表示按原价，与折扣前行为一致）。
  bool get hasMemberDiscount => discountBasisPoints < 10000;
}

/// 目标设备当前生效的云回看权益状态（`GET /orders/cloud_storage` 的 `deviceState`）。
final class OrdersCloudStorageDeviceState {
  const OrdersCloudStorageDeviceState({
    required this.deviceId,
    required this.activated,
    required this.retentionDays,
    required this.startAt,
    required this.endAt,
    required this.autoRenew,
  });

  final String deviceId;
  final bool activated;

  /// 当前生效权益的云回看保留天数；云存储开通套餐从权益快照解析，
  /// 其他来源解析失败时为 0。
  final int retentionDays;

  /// 当前生效权益的起止时刻（Unix 毫秒）；未开通时为 null。
  final DateTime? startAt;
  final DateTime? endAt;

  /// 当前生效云存储开通套餐的连续包月自动续订标记。
  final bool autoRenew;
}

/// 云存储权益开通页概览：当前余额 + 服务端套餐目录 + 设备状态。
final class OrdersCloudStorageOverview {
  OrdersCloudStorageOverview({
    required this.balance,
    required List<OrdersCloudStoragePlan> plans,
    this.deviceState,
  }) : plans = List<OrdersCloudStoragePlan>.unmodifiable(plans);

  final int balance;
  final List<OrdersCloudStoragePlan> plans;
  final OrdersCloudStorageDeviceState? deviceState;
}

/// 开通云存储权益结果（`POST /orders/cloud_storage/activate`）。
final class OrdersCloudStorageActivationResult {
  const OrdersCloudStorageActivationResult({
    required this.packageId,
    required this.planCode,
    required this.costPoints,
    required this.balance,
    required this.startAt,
    required this.endAt,
    required this.autoRenew,
  });

  /// 本次开通写入 `device_service_packages` 的生效套餐 ID。
  final String packageId;
  final String planCode;

  /// 本次实际扣除的毛球数量；回放时返回首次扣费金额。
  final int costPoints;

  /// 开通后的当前毛球余额。
  final int balance;

  /// 本次开通权益的生效起点与到期时刻（Unix 毫秒）；已有生效权益时
  /// 从既有到期时刻顺延叠加时长。
  final DateTime? startAt;
  final DateTime? endAt;
  final bool autoRenew;
}

/// 我的订单业务来源（`USER_ORDER_CATEGORY_*`）。
enum OrdersUserOrderCategory {
  /// 契约外值/未指定。
  unspecified,

  /// 会员购买。
  membership,

  /// 毛球增购。
  points,

  /// 设备云服务套餐（云回看 / 全能 AI）法币订单，订单号前缀 `DP`。
  deviceService,

  /// 日常护理预约单，订单号前缀 `CR`。
  care,
}

/// 我的订单状态筛选（请求参数 `USER_ORDER_FILTER_*`；`all` 对应服务端
/// `USER_ORDER_FILTER_UNSPECIFIED`，请求时省略 `filter` 参数）。
enum OrdersUserOrderFilter { all, pendingPayment, paid }

/// 订单支付展示状态（`USER_ORDER_PAYMENT_STATE_*`）。
enum OrdersUserOrderPaymentState {
  unspecified,
  pendingPayment,
  paid,
  failed,
  processing,
  refunding,
  refunded,

  /// 待支付订单创建超过服务端支付窗口（30 分钟）后的展示状态：不提供支付入口。
  expired,

  /// 用户主动取消或订单已关闭；保留在「全部」列表，但不再出现在待支付/已支付筛选。
  canceled,
}

/// 会员订单的商品快照（`GET /orders` 的 `orders[].membership`）。
final class OrdersUserOrderMembership {
  const OrdersUserOrderMembership({
    required this.period,
    required this.monthlyPoints,
  });

  final OrdersMembershipPeriod period;
  final int monthlyPoints;
}

/// 毛球购买订单的商品快照（`GET /orders` 的 `orders[].points`）。
final class OrdersUserOrderPoints {
  const OrdersUserOrderPoints({required this.points, this.creditedAt});

  final int points;
  final DateTime? creditedAt;
}

/// 新增订单来源（护理预约）的通用展示快照。
final class OrdersUserOrderExtra {
  const OrdersUserOrderExtra({
    this.productName = '',
    this.productSpec = '',
    this.merchantName = '',
    this.petName = '',
    this.scheduledAt,
  });

  final String productName;
  final String productSpec;

  /// 门店名称；当前仅护理预约单非空。
  final String merchantName;

  /// 关联宠物名称；账号级订单为空。
  final String petName;

  /// 预约到店时刻；当前仅护理预约单非空。
  final DateTime? scheduledAt;

  bool get isEmpty =>
      productName.isEmpty &&
      productSpec.isEmpty &&
      merchantName.isEmpty &&
      petName.isEmpty &&
      scheduledAt == null;
}

/// 我的订单列表项（`GET /orders` 的 `orders[]`）：覆盖会员、毛球、设备云服务
/// 与护理预约订单。
final class OrdersUserOrder {
  const OrdersUserOrder({
    required this.orderId,
    required this.orderNo,
    required this.category,
    required this.state,
    required this.paymentMethod,
    required this.amountMinor,
    required this.currency,
    required this.createdAt,
    this.pointAmount = 0,
    this.paidAt,
    this.membership,
    this.points,
    this.devicePackage,
    this.extra,
  });

  final String orderId;
  final String orderNo;
  final OrdersUserOrderCategory category;
  final OrdersUserOrderPaymentState state;
  final OrdersPaymentMethod paymentMethod;
  final int amountMinor;
  final String currency;
  final DateTime? paidAt;
  final DateTime createdAt;
  final OrdersUserOrderMembership? membership;
  final OrdersUserOrderPoints? points;

  /// 设备云服务套餐快照；仅 [OrdersUserOrderCategory.deviceService] 非空。
  /// 结构同设备云服务法币目录项（`GetDeviceServicePackageState` 的
  /// `availablePackages[]`），展示名称与价格由服务端目录快照下发。
  final DeviceServicePackageOffer? devicePackage;

  /// 新增来源的通用展示快照；会员/毛球/设备云服务为空。
  final OrdersUserOrderExtra? extra;

  /// 毛球支付的毛球数量；法币支付为 0。
  final int pointAmount;

  bool get isPendingPayment =>
      state == OrdersUserOrderPaymentState.pendingPayment;

  /// 是否展示「取消订单」：仅待支付可取消；已过期、已取消、已支付不展示。
  bool get canCancel => state == OrdersUserOrderPaymentState.pendingPayment;

  /// 是否展示「去支付」：待支付且渠道为微信/支付宝；Apple 与已过期不展示。
  /// 护理预约单同样支持续付，服务端按 CR 前缀读取护理单并复用原支付渠道。
  bool get canResumePayment =>
      state == OrdersUserOrderPaymentState.pendingPayment &&
      (paymentMethod == OrdersPaymentMethod.wechat ||
          paymentMethod == OrdersPaymentMethod.alipay);

  /// 只替换展示状态；取消成功或支付状态刷新时复用同一份订单快照。
  OrdersUserOrder copyWith({OrdersUserOrderPaymentState? state}) {
    return OrdersUserOrder(
      orderId: orderId,
      orderNo: orderNo,
      category: category,
      state: state ?? this.state,
      paymentMethod: paymentMethod,
      amountMinor: amountMinor,
      pointAmount: pointAmount,
      currency: currency,
      createdAt: createdAt,
      paidAt: paidAt,
      membership: membership,
      points: points,
      devicePackage: devicePackage,
      extra: extra,
    );
  }
}

/// 我的订单续付结果码（`POST /orders/:orderNo/pay` 的 `resultCode`）。
enum OrdersResumePaymentResultCode {
  /// 可支付：已返回可拉起的渠道参数。
  pending,

  /// 订单已支付确认，客户端据此刷新列表。
  confirmed,

  /// 订单已超过支付窗口（30 分钟），不允许继续支付。
  expired,
  unknown,
}

/// 我的订单续付结果（`POST /orders/:orderNo/pay`）。
///
/// [payment] 仅在 [resultCode] 为 [OrdersResumePaymentResultCode.pending] 且
/// 渠道参数完整时非空；已支付与已过期的续付请求不携带支付参数。
final class OrdersResumePaymentResult {
  const OrdersResumePaymentResult({
    required this.orderId,
    required this.orderNo,
    required this.resultCode,
    required this.createdAt,
    this.payment,
  });

  final String orderId;
  final String orderNo;
  final OrdersResumePaymentResultCode resultCode;
  final DateTime createdAt;
  final OrdersPaymentLaunch? payment;
}

/// 我的订单分页（`GET /orders`）。
final class OrdersUserOrdersPage {
  OrdersUserOrdersPage({
    required List<OrdersUserOrder> orders,
    required this.total,
    required this.page,
    required this.pageSize,
  }) : orders = List<OrdersUserOrder>.unmodifiable(orders);

  final List<OrdersUserOrder> orders;
  final int total;
  final int page;
  final int pageSize;
}

/// App Store 交易校验结果类型（`POST /orders/apple/verify` 的 `resultCode`）。
enum OrdersAppleVerifyResultCode {
  pointsCredited,

  /// 设备云服务套餐已开通（`DEVICE_PACKAGE_ACTIVATED`）：服务端按商品 ID 反查
  /// 法币目录，向 `device_service_packages` 写入生效套餐。
  devicePackageActivated,
  unknown,
}

/// App Store 交易校验结果（`POST /coalballpet/orders/apple/verify`）。
///
/// 请求体为 `{"signedTransaction":"<JWS>"}`（需登录）；`creditedPoints`/
/// `balance`/`paidAt` 为十进制字符串 int64，客户端解析为整数（`"0"` 视为
/// 未发放/未支付）。
final class OrdersAppleVerifyResult {
  const OrdersAppleVerifyResult({
    required this.orderId,
    required this.orderNo,
    required this.resultCode,
    required this.creditedPoints,
    required this.balance,
    this.paidAt,
  });

  final String orderId;
  final String orderNo;
  final OrdersAppleVerifyResultCode resultCode;
  final int creditedPoints;
  final int balance;
  final DateTime? paidAt;
}
