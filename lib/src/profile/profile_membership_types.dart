enum ProfileMembershipBillingCycle { month, quarter, year }

enum ProfileMembershipPurchaseIntent { open, upgrade, next }

enum ProfileMembershipOverlay { package, result, pending, manage }

final class ProfileMembershipPurchase {
  const ProfileMembershipPurchase({
    required this.planId,
    required this.cycle,
    required this.intent,
    required this.method,
    required this.orderedAt,
    required this.effectiveAt,
    required this.expiryAt,
    required this.queuePosition,
    required this.amountMinor,
    this.predecessorName,
    this.serverPlanId,
    this.orderId,
    this.idempotencyKey,
    this.appleProductId,
    this.amountDisplayLabel,
  });

  final String planId;
  final ProfileMembershipBillingCycle cycle;
  final ProfileMembershipPurchaseIntent intent;
  final String method;
  final DateTime orderedAt;
  final DateTime effectiveAt;
  final DateTime expiryAt;
  final int queuePosition;
  final int amountMinor;
  final String? predecessorName;
  final String? serverPlanId;
  final String? orderId;
  final String? idempotencyKey;

  /// 是否与 [other] 属于**同一笔订单**（同一服务端套餐 / 周期 / 渠道 / 金额 / 意图）。
  ///
  /// 幂等键复用判定的唯一口径：**只有同一笔订单重试才复用键**。换渠道
  /// （微信 ↔ 支付宝）或换档位 / 周期（`serverPlanId` 与金额随之变）都是另一笔
  /// 订单，必须换新键 —— 否则服务端按「同一幂等键对应不同参数」返回 409
  /// （`ORDER_IDEMPOTENCY_CONFLICT`），用户看到的就是「数据状态已变化，请刷新后
  /// 重试」（从微信返回后再点支付宝即命中，2026-09-21 用户口径）。
  bool sameOrderAs(ProfileMembershipPurchase other) =>
      planId == other.planId &&
      cycle == other.cycle &&
      intent == other.intent &&
      method == other.method &&
      amountMinor == other.amountMinor &&
      serverPlanId == other.serverPlanId;

  /// iOS App Store 内购商品 ID（对应服务端 `OrdersMembershipPlan.appleProductId`）；
  /// 仅 `method == 'apple'` 时携带。
  final String? appleProductId;

  /// 应付金额展示覆盖（iOS 传 StoreKit displayPrice）；为空时按
  /// [amountMinor] 人民币分格式化展示。
  final String? amountDisplayLabel;
}

final class ProfileMembershipEntitlement {
  ProfileMembershipEntitlement({
    required this.planId,
    required this.cycle,
    required this.startedAt,
    required this.expiryAt,
    required this.latestPayment,
    List<ProfileMembershipPurchase>? queue,
  }) : queue = queue ?? <ProfileMembershipPurchase>[];

  final String planId;
  final ProfileMembershipBillingCycle cycle;
  final DateTime startedAt;

  /// 当前生效窗口的到期时刻；叠加购买的排期不在其中。
  final DateTime expiryAt;

  final ProfileMembershipPurchase latestPayment;
  final List<ProfileMembershipPurchase> queue;

  /// 叠加后的最终权益到期时刻：当前生效窗口与所有待生效排期首尾相接（服务端保证
  /// 窗口互不重叠）后到达的队列尾日期。无排期时等于 [expiryAt]；主卡“有效期至”
  /// 应展示该值，让用户看到多次购买叠加后的总有效期。
  DateTime get latestExpiryAt {
    var latest = expiryAt;
    for (final queued in queue) {
      if (queued.expiryAt.isAfter(latest)) latest = queued.expiryAt;
    }
    return latest;
  }
}
