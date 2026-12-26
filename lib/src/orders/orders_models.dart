import '../theme/pet_tokens.dart';
import 'device_service_package_models.dart';

enum OrdersRegistrationGiftStatus { granted, unknown }

final class OrdersRegistrationGift {
  const OrdersRegistrationGift({
    required this.amount,
    required this.balance,
    required this.status,
    required this.reasonCode,
    required this.grantedAt,
  });

  final int amount;
  final int balance;
  final OrdersRegistrationGiftStatus status;
  final String reasonCode;
  final DateTime grantedAt;
}

final class OrdersWalletSummary {
  const OrdersWalletSummary({
    required this.balance,
    required this.earnedThisMonth,
    required this.spentThisMonth,
    required this.purchasedBalance,
    required this.activityBalance,
    required this.updatedAt,
  });

  final int balance;
  final int earnedThisMonth;
  final int spentThisMonth;
  final int purchasedBalance;
  final int activityBalance;
  final DateTime updatedAt;
}

enum OrdersWalletTransactionDirection { credit, debit, unknown }

final class OrdersWalletTransaction {
  const OrdersWalletTransaction({
    required this.transactionId,
    required this.direction,
    required this.amount,
    required this.balanceAfter,
    required this.reasonCode,
    required this.occurredAt,
  });

  final String transactionId;
  final OrdersWalletTransactionDirection direction;
  final int amount;
  final int balanceAfter;
  final String reasonCode;
  final DateTime occurredAt;

  bool get isCredit => direction == OrdersWalletTransactionDirection.credit;
}

final class OrdersWalletTransactionsPage {
  OrdersWalletTransactionsPage({
    required List<OrdersWalletTransaction> transactions,
    required this.total,
    required this.page,
    required this.pageSize,
  }) : transactions = List<OrdersWalletTransaction>.unmodifiable(transactions);

  final List<OrdersWalletTransaction> transactions;
  final int total;
  final int page;
  final int pageSize;
}

/// 毛球增购选项（`GET /orders/points/purchase_options` 的 `options[]`）。
/// `discountBasisPoints`/`payablePriceMinor` 是服务端按当前账号会员档位下发的直购折扣
/// （10000=不打折、青铜/免费会员恒为 10000）；服务端未下发（旧版本/本地兜底）时
/// [payableMinor] 回退到目录原价，行为与折扣前一致。
final class OrdersPointPurchaseOption {
  const OrdersPointPurchaseOption({
    required this.optionId,
    required this.points,
    required this.priceMinor,
    required this.currency,
    required this.badgeCode,
    this.discountBasisPoints = 10000,
    this.payablePriceMinor = 0,
    this.appleProductId,
  });

  final String optionId;
  final int points;

  /// 目录标准价（人民币分），作为后台标准价展示/划线依据。
  final int priceMinor;
  final String currency;
  final String badgeCode;

  /// 当前会员档位的直购折扣基点，10000 表示不打折。
  final int discountBasisPoints;

  /// 当前会员档位折后应付金额（分）；服务端未下发时为 0。
  final int payablePriceMinor;

  /// iOS App Store 内购商品 ID（`appleProductId`）；非空时该档位在 iOS
  /// 上走 StoreKit 购买并以 StoreKit 展示价为准。
  final String? appleProductId;

  /// 客户端应展示并提交的应付金额：优先折后值，未下发时回退目录原价。
  int get payableMinor =>
      payablePriceMinor > 0 ? payablePriceMinor : priceMinor;

  /// 会员直购折扣是否生效（false 表示按原价，与折扣前行为一致）。
  bool get hasMemberDiscount => discountBasisPoints < 10000;
}

/// 毛球增购概览（`GET /orders/points/purchase_options`）。[applePayEnabled] 是服务端按部署
/// 配置的 ApplePayPhones 手机号白名单逐账号下发的内购入口开关：false（默认，含旧服务端未
/// 下发）时 iOS 端只展示微信支付与目录折后应付，隐藏 App Store 内购入口与 StoreKit 展示价。
final class OrdersPointPurchaseOptions {
  OrdersPointPurchaseOptions({
    required this.balance,
    required List<OrdersPointPurchaseOption> options,
    this.applePayEnabled = false,
  }) : options = List<OrdersPointPurchaseOption>.unmodifiable(options);

  final int balance;
  final List<OrdersPointPurchaseOption> options;

  /// 当前账号是否允许使用 App Store 内购入口（服务端白名单判定）。
  final bool applePayEnabled;
}

final class OrdersPointPurchaseResult {
  const OrdersPointPurchaseResult({
    required this.orderId,
    required this.creditedPoints,
    required this.balance,
    required this.paymentMethod,
    this.paidAt,
    this.resultCode,
    this.payment,
  });

  final String orderId;
  final int creditedPoints;
  final int balance;
  final OrdersPaymentMethod paymentMethod;
  final DateTime? paidAt;
  final String? resultCode;
  final OrdersPaymentLaunch? payment;

  bool get isPaid => paidAt != null;
}

enum OrdersTaskStatus { inProgress, claimable, claimed, unknown }

final class OrdersTaskItem {
  const OrdersTaskItem({
    required this.taskId,
    required this.taskCode,
    required this.groupCode,
    required this.progress,
    required this.target,
    required this.rewardPoints,
    required this.status,
  });

  final String taskId;
  final String taskCode;
  final String groupCode;
  final int progress;
  final int target;
  final int rewardPoints;
  final OrdersTaskStatus status;

  bool get isDaily => groupCode == 'daily';
  bool get isClaimable => status == OrdersTaskStatus.claimable;
  bool get isClaimed => status == OrdersTaskStatus.claimed;

  /// 任务目标是否已达成（达成待领取也算完成）。
  ///
  /// 「今日任务是否还有未完成」的判定口径：只有 [OrdersTaskStatus.inProgress]
  /// 才算未完成，已达成但没领取不影响完成度（见 `taskCenterDailyRows`）。
  bool get isCompleted => isClaimable || isClaimed;
}

final class OrdersTaskCenter {
  OrdersTaskCenter({
    required this.balance,
    required this.completedCount,
    required this.totalCount,
    required List<OrdersTaskItem> tasks,
    this.resetsAt,
  }) : tasks = List<OrdersTaskItem>.unmodifiable(tasks);

  final int balance;
  final int completedCount;
  final int totalCount;
  final List<OrdersTaskItem> tasks;
  final DateTime? resetsAt;

  List<OrdersTaskItem> get dailyTasks =>
      tasks.where((task) => task.isDaily).toList(growable: false);

  int get pendingPoints => tasks
      .where((task) => task.isClaimable)
      .fold(0, (sum, task) => sum + task.rewardPoints);
}

final class OrdersTaskClaim {
  const OrdersTaskClaim({
    required this.task,
    required this.creditedPoints,
    required this.balance,
    required this.claimedAt,
  });

  final OrdersTaskItem task;
  final int creditedPoints;
  final int balance;
  final DateTime claimedAt;
}

enum OrdersMembershipTier { free, gold, platinum, diamond, premium, unknown }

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
/// （`POST /furball_home/orders/devices/{deviceId}/service_packages/purchase`）。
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
    this.petId = '',
    this.payment,
  });

  /// 幂等创建的服务套餐订单标识（订单号前缀 `DP`）。
  final String orderId;

  /// 订单对应的设备标识（用户设备关系 ID）。
  final String deviceId;

  /// 订单对应的宠物标识。
  final String petId;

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

final class OrdersMembershipPlan {
  const OrdersMembershipPlan({
    required this.planId,
    required this.tier,
    required this.period,
    required this.priceMinor,
    required this.currency,
    required this.monthlyPoints,
    required this.cloudPlaybackDays,
    required this.aiLevelCode,
    required this.mallDiscountBasisPoints,
    this.appleProductId,
  });

  final String? planId;
  final OrdersMembershipTier tier;
  final OrdersMembershipPeriod period;
  final int priceMinor;
  final String currency;
  final int monthlyPoints;
  final int cloudPlaybackDays;
  final String aiLevelCode;
  final int mallDiscountBasisPoints;

  /// iOS App Store 内购商品 ID（`appleProductId`）；非空时该套餐在 iOS
  /// 上走 StoreKit 购买并以 StoreKit 展示价为准。
  final String? appleProductId;
}

final class OrdersMembershipScheduleItem {
  const OrdersMembershipScheduleItem({
    required this.scheduleId,
    required this.plan,
    required this.statusCode,
    required this.effectiveAt,
    required this.expiresAt,
    required this.paymentMethod,
    this.paidAt,
    this.orderId,
  });

  final String? scheduleId;
  final OrdersMembershipPlan plan;
  final String statusCode;
  final DateTime? effectiveAt;
  final DateTime? expiresAt;
  final OrdersPaymentMethod paymentMethod;
  final DateTime? paidAt;
  final String? orderId;

  bool get isActive => statusCode == 'active';
  bool get isScheduled => statusCode == 'scheduled';
}

/// 会员中心快照（`GET /orders/membership`）。[applePayEnabled] 是服务端按部署配置的
/// ApplePayPhones 手机号白名单逐账号下发的内购入口开关：false（默认，含旧服务端未下发）
/// 时 iOS 端只展示微信支付，不展示 App Store 内购/恢复购买与 StoreKit 展示价。
final class OrdersMembershipCenter {
  OrdersMembershipCenter({
    required this.balance,
    required this.current,
    required List<OrdersMembershipPlan> plans,
    required this.scheduledCount,
    this.applePayEnabled = false,
  }) : plans = List<OrdersMembershipPlan>.unmodifiable(plans);

  final int balance;
  final OrdersMembershipScheduleItem current;
  final List<OrdersMembershipPlan> plans;
  final int scheduledCount;

  /// 当前账号是否允许使用 App Store 内购入口（服务端白名单判定）。
  final bool applePayEnabled;
}

final class OrdersMembershipSchedule {
  OrdersMembershipSchedule({required List<OrdersMembershipScheduleItem> items})
    : items = List<OrdersMembershipScheduleItem>.unmodifiable(items);

  final List<OrdersMembershipScheduleItem> items;
}

enum OrdersMembershipPurchaseResultCode {
  activated,
  scheduled,
  pending,
  unknown,
}

final class OrdersMembershipPurchaseResult {
  const OrdersMembershipPurchaseResult({
    required this.orderId,
    required this.resultCode,
    this.schedule,
    this.paidAt,
    this.payment,
  });

  final String orderId;
  final OrdersMembershipPurchaseResultCode resultCode;
  final OrdersMembershipScheduleItem? schedule;
  final DateTime? paidAt;
  final OrdersPaymentLaunch? payment;
}

/// 权益可发放到的设备要求（`FURBALL_EXCHANGE_DEVICE_REQUIREMENT_*`）。
enum OrdersFurballExchangeDeviceRequirement { collar, camera, unspecified }

/// 权益实例状态（`FURBALL_BENEFIT_STATUS_*`）。
enum OrdersFurballBenefitStatus { pending, bound, unspecified }

/// 兑换概览目录中的单个权益（`GET /orders/furball_exchange` 的 `items[]`）。
/// `discountBasisPoints`/`payableCostPoints` 是服务端按当前账号会员档位下发的兑换折扣
/// （10000=不打折、青铜/免费会员恒为 10000）；服务端未下发（旧版本/本地兜底）时
/// [payableCost] 回退到目录原价，行为与折扣前一致。
///
/// **限时活动价**：活动期内参加活动的权益，[payableCostPoints] 下发的就是活动实扣价
/// 活动价单独下发在 [campaignPayableCostPoints]（只在活动页那条链路使用，见 [payableCostFor]）
/// 「不含活动的会员折后价」供页面画划线；两者相等即该件没有活动优惠。
final class OrdersFurballExchangeItem {
  const OrdersFurballExchangeItem({
    required this.itemCode,
    required this.costPoints,
    required this.redeemed,
    required this.name,
    required this.description,
    required this.deviceRequirement,
    required this.validityDays,
    this.discountBasisPoints = 10000,
    this.payableCostPoints = 0,
    this.campaignPayableCostPoints = 0,
  });

  final String itemCode;

  /// 目录标准兑换价（毛球），作为后台标准价展示/划线依据。
  final int costPoints;
  final bool redeemed;
  final String name;
  final String description;
  final OrdersFurballExchangeDeviceRequirement deviceRequirement;
  final int validityDays;

  /// 当前会员档位的兑换折扣基点，10000 表示不打折。
  final int discountBasisPoints;

  /// 当前会员档位折后实扣毛球数；服务端未下发时为 0。
  ///
  /// **这是货架与商品详情那条链路的价格**；限时活动价不进本字段（见 [campaignPayableCostPoints]）。
  final int payableCostPoints;

  /// 这件权益在**进行中的限时活动**里的实扣价（毛球）；0 表示当前没有活动价。
  ///
  /// 只在活动页那条链路使用（见 [payableCostFor]）；活动价与会员折后价取更低、下限 1 毛球，
  /// 已由服务端算好，客户端不再自行折算。
  final int campaignPayableCostPoints;

  /// 展示与余额预检应使用的实扣毛球数：优先折后值，未下发时回退目录原价。
  int get payableCost => payableCostPoints > 0 ? payableCostPoints : costPoints;

  /// 活动页那条链路的实扣价（毛球）；没有活动价时为 0。
  int get campaignPayableCost => campaignPayableCostPoints;

  /// 这件权益当前是否有活动价（活动页据此显示「限时活动价」标记与划线）。
  bool get hasCampaignPrice => campaignPayableCostPoints > 0;

  /// **按发起入口**取本次实扣价：活动页取活动价（没有活动价时回落会员折后价），
  /// 货架 / 商品详情一律取会员折后价。
  ///
  /// 这是客户端唯一一处「按入口取价」的实现：确认弹窗展示的价、余额预检、回传服务端做下单复核的
  /// `expectedCostPoints` 三处必须同源，否则会出现「弹窗写 199、实扣 300」这类不一致。
  int payableCostFor({required bool fromCampaign}) =>
      fromCampaign && campaignPayableCost > 0
      ? campaignPayableCost
      : payableCost;

  /// 会员兑换折扣是否生效（false 表示按原价，与折扣前行为一致）。
  bool get hasMemberDiscount => discountBasisPoints < 10000;
}

/// 限时活动所属的权益家族（`FURBALL_EXCHANGE_CAMPAIGN_FAMILY_*`）。
///
/// 与权益目录的家族是同一个概念（云回看 / 全能 AI）：客户端不新增第二套分类，
/// 展示侧按它取「怎么参与」的文案；**海报不按家族取图**（配图是对象存储里可换的运营素材，
/// 见 [OrdersFurballCampaign.heroObjectKey]）。
enum OrdersFurballCampaignFamily { cloud, ai, unspecified }

/// 限时活动的服务端判定状态（`FURBALL_EXCHANGE_CAMPAIGN_STATUS_*`）。
///
/// **没有「已结束」一档**：活动结束后服务端不再下发该活动，客户端的轮播入口会自然回落
/// 成普通商品详情入口，不会留下一个打不开的活动页。
enum OrdersFurballCampaignStatus { upcoming, active, unspecified }

/// 福利中心限时活动（`GET /orders/furball_exchange` 的 `campaigns[]`）。
///
/// 活动只说「这次活动覆盖哪些权益码、什么时候结束」：价格、有效期与设备要求一律取
/// **同一次响应里的 `items`**（兑换目录），活动自身不带价格——这也是活动页与货架不会
/// 出现两套价格口径的原因。
final class OrdersFurballCampaign {
  OrdersFurballCampaign({
    required this.campaignCode,
    required this.family,
    required List<String> itemCodes,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    this.heroObjectKey = '',
    this.heroImageUrl = '',
  }) : itemCodes = List<String>.unmodifiable(itemCodes);

  final String campaignCode;
  final OrdersFurballCampaignFamily family;

  /// 参与活动的权益码（服务端已按当前账号可见的目录过滤过）。
  final List<String> itemCodes;

  final DateTime startsAt;

  /// 活动结束时刻；null 表示长期有效（服务端下发 `endsAtMs = 0`）。
  final DateTime? endsAt;

  final OrdersFurballCampaignStatus status;

  /// 活动海报在对象存储（腾讯云 COS）里的**稳定对象键**；空串表示该活动没有海报。
  ///
  /// 它是海报的本地缓存键：服务端下发的是现签下载地址（每次响应都会变、且会过期），
  /// 只有对象键是稳定的业务标识。
  final String heroObjectKey;

  /// 服务端按 [heroObjectKey] 现签的下载地址（有有效期，只用于本次下载，不得长期保存）；
  /// 空串表示没有海报或服务端未配置对象存储，此时不渲染海报位。
  final String heroImageUrl;
}

/// 毛球兑换概览：当前余额 + 可兑换权益目录 + 在架限时活动。
final class OrdersFurballExchangeOverview {
  OrdersFurballExchangeOverview({
    required this.balance,
    required List<OrdersFurballExchangeItem> items,
    List<OrdersFurballCampaign> campaigns = const <OrdersFurballCampaign>[],
    this.serverTimeMs = 0,
  }) : items = List<OrdersFurballExchangeItem>.unmodifiable(items),
       campaigns = List<OrdersFurballCampaign>.unmodifiable(campaigns);

  final int balance;
  final List<OrdersFurballExchangeItem> items;

  /// 在架的限时活动；服务端未下发或当前没有活动时为空列表。
  final List<OrdersFurballCampaign> campaigns;

  /// 本次响应的服务端时刻（Unix 毫秒）。
  ///
  /// 它是活动倒计时的**唯一基准**（口径与赛事一致：不得用设备时间推算剩余时间）；
  /// 旧版本服务端未下发时为 0，此时活动页不展示倒计时，只按状态展示文案。
  final int serverTimeMs;
}

/// 兑换权益结果（`POST /orders/furball_exchange/redeem`）。
final class OrdersFurballExchangeRedeemResult {
  const OrdersFurballExchangeRedeemResult({
    required this.itemCode,
    required this.costPoints,
    required this.balance,
    required this.alreadyRedeemed,
    required this.redeemedAt,
    required this.benefitId,
    required this.benefitStatus,
  });

  final String itemCode;
  final int costPoints;
  final int balance;
  final bool alreadyRedeemed;
  final DateTime redeemedAt;
  final String benefitId;
  final OrdersFurballBenefitStatus benefitStatus;
}

/// 权益实例（`GET /orders/furball_exchange/benefits` 的 `benefits[]` 与绑定响应 `benefit`）。
final class OrdersFurballBenefit {
  const OrdersFurballBenefit({
    required this.benefitId,
    required this.itemCode,
    required this.status,
    required this.redeemedAt,
    required this.deviceId,
    required this.deviceName,
    required this.petId,
    required this.boundAt,
    required this.startAt,
    required this.endAt,
  });

  final String benefitId;
  final String itemCode;
  final OrdersFurballBenefitStatus status;
  final DateTime redeemedAt;

  /// 已绑定设备的用户设备 ID；未绑定时为空串。
  final String deviceId;
  final String deviceName;

  /// 项圈权益绑定时项圈当前绑定的宠物 ID；未绑定或非项圈权益时为空串。
  final String petId;

  /// 绑定时刻（等于生效时刻）；未绑定时为 null。
  final DateTime? boundAt;
  final DateTime? startAt;

  /// 过期时刻（绑定时刻 + 目录 `validityDays`）；未绑定时为 null。
  final DateTime? endAt;

  bool get isPending => status == OrdersFurballBenefitStatus.pending;
}

/// 我的权益分页（`GET /orders/furball_exchange/benefits`）。
final class OrdersFurballBenefitsPage {
  OrdersFurballBenefitsPage({
    required List<OrdersFurballBenefit> benefits,
    required this.total,
    required this.page,
    required this.pageSize,
  }) : benefits = List<OrdersFurballBenefit>.unmodifiable(benefits);

  final List<OrdersFurballBenefit> benefits;
  final int total;
  final int page;
  final int pageSize;
}

/// 兑换台账中的一条记录（`GET /orders/furball_exchange/records` 的 `records[]`）。
///
/// `status`/`deviceName` 是这条台账对应权益实例的绑定状态与已绑定设备当前名称，
/// 由服务端随记录一起下发（一次兑换只产生一个权益实例）；旧版本服务端不下发时
/// 落到 [OrdersFurballBenefitStatus.unspecified]，客户端不显示状态。
final class OrdersFurballExchangeRecord {
  const OrdersFurballExchangeRecord({
    required this.recordId,
    required this.itemCode,
    required this.costPoints,
    required this.redeemedAt,
    this.status = OrdersFurballBenefitStatus.unspecified,
    this.deviceName = '',
  });

  /// 兑换记录 ID（UUID v7），可作列表项稳定 Key。
  final String recordId;

  /// 兑换的权益码，客户端据此本地化展示服务图标与标题。
  final String itemCode;

  /// 本次兑换实际消耗的毛球数量快照（正值；记录页以负数形式展示扣减额）。
  final int costPoints;

  /// 兑换完成时刻（Unix 毫秒）。
  final DateTime redeemedAt;

  /// 这条兑换产生的权益实例绑定状态（未绑定设备 / 已绑定设备）；服务端未下发时为
  /// [OrdersFurballBenefitStatus.unspecified]。
  final OrdersFurballBenefitStatus status;

  /// 权益已绑定设备的当前名称；未绑定或服务端未下发时为空串。
  final String deviceName;
}

/// 兑换记录分页（`GET /orders/furball_exchange/records`）。
final class OrdersFurballExchangeRecordsPage {
  OrdersFurballExchangeRecordsPage({
    required List<OrdersFurballExchangeRecord> records,
    required this.total,
    required this.page,
    required this.pageSize,
  }) : records = List<OrdersFurballExchangeRecord>.unmodifiable(records);

  final List<OrdersFurballExchangeRecord> records;
  final int total;
  final int page;
  final int pageSize;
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

/// 订单分类对应的**小图标素材**：只为冻结的测试保留，界面已不再读它。
///
/// 2026-12 图标口径（实色渐变扁平 + 单色负形图形）落地后，`OrderCategoryIcon` 改成
/// 用字形 + 底板色相现画（`ComicIcon(..., plate: true)`），四张位图不再是可见图标；
/// 但 AGENTS §56 全禁测试的口径下 `test/orders/order_icons_asset_test.dart` 与
/// `test/widgets/profile_orders_widgets_test.dart` 冻结在旧口径、仍按分类断言这四个
/// 路径，因此入口与素材都保留，**不要再往新代码里调用**。
String ordersUserOrderCategoryIconAsset(OrdersUserOrderCategory category) =>
    switch (category) {
      OrdersUserOrderCategory.membership => PetAssets.orderIconMembership,
      OrdersUserOrderCategory.points => PetAssets.orderIconPoints,
      OrdersUserOrderCategory.deviceService => PetAssets.orderIconDeviceService,
      OrdersUserOrderCategory.care ||
      OrdersUserOrderCategory.unspecified => PetAssets.orderIconFallback,
    };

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
    required this.planId,
    required this.tier,
    required this.period,
    required this.monthlyPoints,
    required this.cloudPlaybackDays,
    required this.aiLevelCode,
    required this.mallDiscountBasisPoints,
  });

  final String planId;
  final OrdersMembershipTier tier;
  final OrdersMembershipPeriod period;
  final int monthlyPoints;
  final int cloudPlaybackDays;
  final String aiLevelCode;
  final int mallDiscountBasisPoints;
}

/// 毛球购买订单的商品快照（`GET /orders` 的 `orders[].points`）。
final class OrdersUserOrderPoints {
  const OrdersUserOrderPoints({required this.points, this.creditedAt});

  final int points;
  final DateTime? creditedAt;
}

/// 新增订单来源（专属形象解锁 / 小屋软装 / 小屋设备包 / 护理预约）的通用展示快照。
final class OrdersUserOrderExtra {
  const OrdersUserOrderExtra({
    this.productName = '',
    this.productSpec = '',
    this.merchantName = '',
    this.petName = '',
    this.scheduledAt,
    this.itemCount = 0,
    this.bundle = false,
  });

  final String productName;
  final String productSpec;

  /// 门店名称；当前仅护理预约单非空。
  final String merchantName;

  /// 关联宠物名称；账号级订单为空。
  final String petName;

  /// 预约到店时刻；当前仅护理预约单非空。
  final DateTime? scheduledAt;

  /// 购买件数；小屋软装整套为 51、单件为实际件数。
  final int itemCount;

  /// 小屋软装是否购买整套。
  final bool bundle;

  bool get isEmpty =>
      productName.isEmpty &&
      productSpec.isEmpty &&
      merchantName.isEmpty &&
      petName.isEmpty &&
      scheduledAt == null &&
      itemCount == 0 &&
      !bundle;
}

/// 我的订单列表项（`GET /orders` 的 `orders[]`）：覆盖会员、毛球、设备云服务、
/// 专属形象解锁、小屋软装/设备包与护理预约七类订单。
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

  /// 毛球支付的毛球数量；法币支付为 0（小屋软装/设备包的毛球单）。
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
  membershipActivated,
  membershipScheduled,

  /// 设备云服务套餐已开通（`DEVICE_PACKAGE_ACTIVATED`）：服务端按商品 ID 反查
  /// 法币目录，向 `device_service_packages` 写入生效套餐。
  devicePackageActivated,
  unknown,
}

/// App Store 交易校验结果（`POST /furball_home/orders/apple/verify`）。
///
/// 请求体为 `{"signedTransaction":"<JWS>"}`（需登录）；`creditedPoints`/
/// `balance`/`paidAt` 为十进制字符串 int64，客户端解析为整数（`"0"` 视为
/// 未发放/未支付）。[schedule] 与既有会员排期项同构，会员购买时非空。
final class OrdersAppleVerifyResult {
  const OrdersAppleVerifyResult({
    required this.orderId,
    required this.orderNo,
    required this.resultCode,
    required this.creditedPoints,
    required this.balance,
    this.schedule,
    this.paidAt,
  });

  final String orderId;
  final String orderNo;
  final OrdersAppleVerifyResultCode resultCode;
  final int creditedPoints;
  final int balance;
  final OrdersMembershipScheduleItem? schedule;
  final DateTime? paidAt;

  /// 是否会员权益类结算（激活/排期均视为会员已到账）。
  bool get isMembership =>
      resultCode == OrdersAppleVerifyResultCode.membershipActivated ||
      resultCode == OrdersAppleVerifyResultCode.membershipScheduled;
}
