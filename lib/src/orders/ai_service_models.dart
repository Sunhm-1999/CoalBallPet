// 毛球「全能 AI」权益开通领域模型。
//
// 契约来源：`docs/全能AI链路接口契约.md`（2026-08-27，Mock 后端阶段）。
// 开通使用毛球余额，交互语义与云存储权益开通保持一致
// （`OrdersCloudStorageOverview` / `OrdersCloudStorageActivationResult`）。

/// 全能 AI 服务类型（套餐 serviceId）。
enum AiServiceKind {
  allRoundAi(1, '全能 AI'),
  allRoundAiCloud(2, '全能 AI + 云回看'),
  unknown(-1, '其他');

  const AiServiceKind(this.serviceId, this.label);

  final int serviceId;
  final String label;

  static AiServiceKind fromServiceId(int value) => switch (value) {
    1 => AiServiceKind.allRoundAi,
    2 => AiServiceKind.allRoundAiCloud,
    _ => AiServiceKind.unknown,
  };
}

/// 全能 AI 套餐目录项（`GET /orders/ai_service` 的 `plans[]`）。
/// `discountBasisPoints`/`payableCostPoints` 是服务端按当前账号会员档位下发的兑换折扣
/// （10000=不打折、青铜/免费会员恒为 10000）；服务端未下发（旧版本/本地兜底）时
/// [payableCost] 回退到目录原价，行为与折扣前一致。
final class AiServicePackage {
  const AiServicePackage({
    required this.planCode,
    required this.serviceId,
    required this.name,
    required this.cycleLabel,
    required this.durationDays,
    required this.costPoints,
    required this.originalPricePoints,
    required this.autoRenew,
    required this.label,
    required this.discountLabel,
    this.discountBasisPoints = 10000,
    this.payableCostPoints = 0,
  });

  /// 稳定套餐码（如 `AI_MONTH_01`），开通请求原样回传。
  final String planCode;

  /// 1 = 全能 AI；2 = 全能 AI + 云回看。
  final int serviceId;

  /// 套餐展示名称。
  final String name;

  /// 时长文案（1 个月 / 12 个月）。
  final String cycleLabel;

  /// 本次开通的有效天数。
  final int durationDays;

  /// 开通所需毛球数量（目录标准价）。
  final int costPoints;

  /// 划线原价（毛球）。
  final int originalPricePoints;

  /// 是否连续包月自动续订。
  final bool autoRenew;

  /// 营销角标（如 `推荐` / `超值`）；空串不展示。
  final String label;

  /// 折扣角标文案（如 `77`，展示为 `77折`）；空串不展示。
  final String discountLabel;

  /// 当前会员档位的兑换折扣基点，10000 表示不打折。
  final int discountBasisPoints;

  /// 当前会员档位折后实扣毛球数；服务端未下发时为 0。
  final int payableCostPoints;

  /// 展示与余额预检应使用的实扣毛球数：优先折后值，未下发时回退目录原价。
  int get payableCost => payableCostPoints > 0 ? payableCostPoints : costPoints;

  /// 会员兑换折扣是否生效（false 表示按原价，与折扣前行为一致）。
  bool get hasMemberDiscount => discountBasisPoints < 10000;

  AiServiceKind get kind => AiServiceKind.fromServiceId(serviceId);
}

/// 目标设备当前生效的 AI 权益状态（`GET /orders/ai_service` 的 `deviceState`）。
final class AiServiceDeviceState {
  const AiServiceDeviceState({
    required this.deviceId,
    required this.hasAllRoundAi,
    required this.hasAiAndCloud,
  });

  final String deviceId;

  /// 是否已开通全能 AI（含组合包）。
  final bool hasAllRoundAi;

  /// 是否已开通「全能 AI + 云回看」组合包。
  final bool hasAiAndCloud;
}

/// 全能 AI 开通页概览：当前余额 + 套餐目录 + 设备状态。
final class AiServiceOverview {
  AiServiceOverview({
    required this.balance,
    required List<AiServicePackage> packages,
    this.deviceState,
  }) : packages = List<AiServicePackage>.unmodifiable(packages);

  final int balance;
  final List<AiServicePackage> packages;
  final AiServiceDeviceState? deviceState;
}

/// 开通全能 AI 结果（`POST /orders/ai_service/activate`）。
final class AiServiceActivationResult {
  const AiServiceActivationResult({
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

  /// 本次开通权益的生效起点与到期时刻（Unix 毫秒）。
  final DateTime? startAt;
  final DateTime? endAt;
  final bool autoRenew;
}
