// 设备套餐台账领域模型。
//
// 数据源：`GET /furball_home/orders/devices/service_packages`（按 license 查询，
// 见 `codex/api/service_gateway_api.md`）。该接口是 `device_service_packages`
// 表的对外投影，是 App 判断设备权益（全能 AI / 云回看 / 套餐列表 / 到期时间）
// 的唯一真实来源；客户端不本地硬编码、不从其他接口拼装套餐状态。
// 注意：`expiresAt`/`startAt`/`endAt` 是 protobuf int64，JSON 中一律是
// 十进制字符串，解析成 UTC DateTime 后再使用。

/// 套餐类型（`packageType`）。
enum DeviceServicePackageType {
  /// 云回看 3 天套餐（法币购买）。
  cloudPlayback3d(1, '云回看 3 天套餐'),

  /// 云回看 7 天套餐（法币购买）。
  cloudPlayback7d(2, '云回看 7 天套餐'),

  /// 毛球兑换云回看套餐。
  furballCloudPlayback(3, '毛球兑换云回看套餐'),

  /// 云存储开通套餐（毛球直购）。
  cloudStorage(5, '云存储开通套餐'),

  /// 全能 AI 套餐（毛球直购）。
  allRoundAi(6, '全能 AI 套餐'),

  /// 全能 AI + 云回看组合包。
  allRoundAiAndCloud(7, '全能 AI + 云回看组合包'),

  /// 智能喂食套餐（毛球直购；`packageCode` 形如
  /// `cash-smart-feeding-month/quarter/year`）。
  ///
  /// 目录里的这一档用于「设备详情 → 智能喂食 → 开通」；判定权益不看本枚举，
  /// 只看 `device_rpc` 的智能喂食状态接口（`entitled`）。
  smartFeeding(9, '智能喂食套餐'),

  /// 未知类型（契约外值，防御性兜底）。
  unknown(0, '未知套餐');

  const DeviceServicePackageType(this.value, this.label);

  /// 与后端 `packageType` 一致。
  final int value;

  /// 套餐类型中文名（仅日志/调试用，页面文案走消息目录）。
  final String label;

  static DeviceServicePackageType fromValue(int value) => switch (value) {
    1 => DeviceServicePackageType.cloudPlayback3d,
    2 => DeviceServicePackageType.cloudPlayback7d,
    3 => DeviceServicePackageType.furballCloudPlayback,
    5 => DeviceServicePackageType.cloudStorage,
    6 => DeviceServicePackageType.allRoundAi,
    7 => DeviceServicePackageType.allRoundAiAndCloud,
    9 => DeviceServicePackageType.smartFeeding,
    _ => DeviceServicePackageType.unknown,
  };
}

/// 套餐权益状态（`status`）。
enum DeviceServicePackageStatus {
  /// 待生效。
  pending(1, '待生效'),

  /// 生效中。
  active(2, '生效中'),

  /// 已到期。
  expired(3, '已到期'),

  /// 已取消。
  cancelled(4, '已取消'),

  /// 未知状态（契约外值，防御性兜底）。
  unknown(0, '未知');

  const DeviceServicePackageStatus(this.value, this.label);

  /// 与后端 `status` 一致。
  final int value;

  /// 状态中文名（仅日志/调试用）。
  final String label;

  static DeviceServicePackageStatus fromValue(int value) => switch (value) {
    1 => DeviceServicePackageStatus.pending,
    2 => DeviceServicePackageStatus.active,
    3 => DeviceServicePackageStatus.expired,
    4 => DeviceServicePackageStatus.cancelled,
    _ => DeviceServicePackageStatus.unknown,
  };
}

/// 单条设备套餐记录（含已到期/已取消历史）。
final class DeviceServicePackage {
  const DeviceServicePackage({
    required this.packageId,
    required this.packageType,
    required this.status,
    required this.planCode,
    required this.startAt,
    required this.endAt,
  });

  /// 套餐记录 ID（UUID 字符串，App 透传）。
  final String packageId;

  /// 套餐类型。
  final DeviceServicePackageType packageType;

  /// 套餐权益状态。
  final DeviceServicePackageStatus status;

  /// 套餐码（如 `AI_MONTH_01`、`cloud-7d-month`）；快照缺失时为空串。
  final String planCode;

  /// 权益生效起点（UTC Unix 毫秒）。
  final DateTime startAt;

  /// 权益到期时刻（UTC Unix 毫秒）。
  final DateTime endAt;

  /// 是否为生效中权益：`status == 2` 且 `startAt <= now < endAt`。
  bool isActiveAt(DateTime now) {
    return status == DeviceServicePackageStatus.active &&
        !startAt.isAfter(now) &&
        now.isBefore(endAt);
  }
}

/// 套餐购买周期（`cycleType`）。
enum DeviceServicePackageCycleType {
  /// 包月。
  monthly(1, '包月'),

  /// 季度。
  quarterly(2, '季度'),

  /// 连续包月（按周期自动续订一次）。
  continuousMonthly(3, '连续包月'),

  /// 包年。
  yearly(4, '包年'),

  /// 未知周期（契约外值，防御性兜底）。
  unknown(0, '未知');

  const DeviceServicePackageCycleType(this.value, this.label);

  /// 与后端 `cycleType` 一致。
  final int value;

  /// 周期中文名（仅日志/调试用，页面文案走服务端下发的 `name`）。
  final String label;

  static DeviceServicePackageCycleType fromValue(int value) => switch (value) {
    1 => DeviceServicePackageCycleType.monthly,
    2 => DeviceServicePackageCycleType.quarterly,
    3 => DeviceServicePackageCycleType.continuousMonthly,
    4 => DeviceServicePackageCycleType.yearly,
    _ => DeviceServicePackageCycleType.unknown,
  };
}

/// 可售法币设备套餐目录项
/// （`GET /furball_home/orders/devices/{deviceId}/service_packages` 的
/// `availablePackages[]` 与 `currentPackage`，两者同结构）。
///
/// **展示文案与价格一律以服务端为准**：`name` / `description` / `priceMinor` /
/// `originalPriceMinor` / `badgeCode` / `retentionDays` / `durationDays` 都由目录
/// 下发，客户端不本地硬编码、不本地换算（避免与运营调价漂移）。
///
/// 注意 `priceMinor` / `originalPriceMinor` 是 protobuf int64，JSON 中是十进制
/// 字符串；DTO 层已解析成 int（分）。
final class DeviceServicePackageOffer {
  const DeviceServicePackageOffer({
    required this.packageId,
    required this.packageCode,
    required this.nameCode,
    required this.name,
    required this.description,
    required this.packageType,
    required this.serviceId,
    required this.cycleType,
    required this.retentionDays,
    required this.durationDays,
    required this.cloudPlaybackDays,
    required this.priceMinor,
    required this.originalPriceMinor,
    required this.currency,
    required this.badgeCode,
    required this.appleProductId,
  });

  /// 套餐标识（UUID v7），下单时原样回传。
  final String packageId;

  /// 稳定套餐码，如 `cash-cloud-7d-month`、`cash-ai-year`。
  final String packageCode;

  /// 本地化名称机器码。
  final String nameCode;

  /// 套餐展示名称（服务端目录下发，客户端直接展示不本地改写）。
  final String name;

  /// 套餐展示描述（副标题）。
  final String description;

  /// 套餐类型：5 云存储 / 6 全能 AI / 7 全能 AI + 云回看组合包 / 9 智能喂食。
  final DeviceServicePackageType packageType;

  /// 全能 AI 服务类型：1 全能 AI / 2 全能 AI + 云回看；非全能 AI 为 0。
  final int serviceId;

  /// 购买周期。
  final DeviceServicePackageCycleType cycleType;

  /// 云回看保留天数（3/7/15）；非云回看套餐为 0。
  final int retentionDays;

  /// 本次开通的有效天数。
  final int durationDays;

  /// 本套餐授予的云回看天数；非云回看套餐为 0。
  final int cloudPlaybackDays;

  /// 法币售价（最小货币单位，人民币按分）。
  final int priceMinor;

  /// 划线原价（分）；`0` 或不高于售价时页面不展示划线价。
  final int originalPriceMinor;

  /// ISO 4217 币种，当前固定 `CNY`。
  final String currency;

  /// 营销角标机器码（如 `recommended`、`best_value`）；空串表示不展示角标。
  final String badgeCode;

  /// App Store 商品 ID；空串表示未上架 iOS，此时 iOS 只走微信/支付宝。
  final String appleProductId;

  /// 是否展示划线价：服务端给了原价且确实高于售价。
  bool get hasStrikethroughPrice => originalPriceMinor > priceMinor;

  /// 是否已上架 App Store（有商品 ID）。
  bool get isAvailableOnAppStore => appleProductId.trim().isNotEmpty;
}

/// 设备云服务目录与开通状态
/// （`GET /furball_home/orders/devices/{deviceId}/service_packages` 成功响应）。
final class DeviceServicePackageCatalog {
  DeviceServicePackageCatalog({
    required this.deviceId,
    required this.currentPackage,
    required this.expiresAt,
    required List<DeviceServicePackageOffer> availablePackages,
    required this.applePayEnabled,
  }) : availablePackages = List<DeviceServicePackageOffer>.unmodifiable(
         availablePackages,
       );

  /// 已校验访问权的设备标识（用户设备关系 ID，不是 license）。
  final String deviceId;

  /// 当前生效套餐；无生效套餐时为 `null`。
  final DeviceServicePackageOffer? currentPackage;

  /// 当前套餐到期时刻；无生效套餐时为 `null`（服务端下发 `"0"`）。
  final DateTime? expiresAt;

  /// 启用中的可售法币套餐，已按目录 `sort_order` 升序；无档位时为空列表。
  final List<DeviceServicePackageOffer> availablePackages;

  /// `ApplePayPhones` 手机号白名单逐账号判定结果。语义与会员中心、毛球增购
  /// 完全一致：`false`（含所有 Android）时只展示微信/支付宝；`true` 时额外
  /// 展示 App Store 内购入口。**iOS 上微信/支付宝入口始终保留**。
  final bool applePayEnabled;

  /// 指定套餐类型的可售档位（保持目录顺序）。
  List<DeviceServicePackageOffer> offersOfType(DeviceServicePackageType type) {
    return List<DeviceServicePackageOffer>.unmodifiable(
      availablePackages.where((offer) => offer.packageType == type),
    );
  }

  /// 云回看可售档位（`packageType=5`），云回看落地页取数入口。
  List<DeviceServicePackageOffer> get cloudPlaybackOffers =>
      offersOfType(DeviceServicePackageType.cloudStorage);
}

/// 设备套餐台账（`GET /furball_home/orders/devices/service_packages` 成功响应）。
final class DeviceServicePackageLedger {
  DeviceServicePackageLedger({
    required this.license,
    required this.deviceId,
    required this.hasAllRoundAi,
    required this.hasAiAndCloud,
    required this.hasCloudPlayback,
    required this.expiresAt,
    required List<DeviceServicePackage> packages,
  }) : packages = List<DeviceServicePackage>.unmodifiable(packages);

  /// 回显请求中的设备 license。
  final String license;

  /// 当前账号与该设备有效关系对应的用户设备 ID。
  final String deviceId;

  /// 当前是否有生效中的全能 AI 权益（含组合包，`packageType ∈ {6,7}`）。
  final bool hasAllRoundAi;

  /// 当前是否有生效中的「全能 AI + 云回看」组合包权益（`packageType == 7`）。
  final bool hasAiAndCloud;

  /// 当前是否有生效中的云回看权益（`packageType ∈ {1,2,3,5,7}`）。
  final bool hasCloudPlayback;

  /// 当前生效套餐中最晚的到期时刻；没有任何生效套餐时为 `null`
  /// （后端 `expiresAt` 为 `"0"`）。
  final DateTime? expiresAt;

  /// 该设备当前关系下已开通的全部套餐记录（含历史），按 `endAt` 倒序。
  final List<DeviceServicePackage> packages;

  /// 已连续守护天数：取最早一条生效中全能 AI 套餐（`packageType ∈ {6,7}`）
  /// 的 `startAt` 起算（含当天），没有生效套餐时返回 0。
  int openDayFor(DateTime now) {
    final starts = <DateTime>[];
    for (final package in packages) {
      if (!package.isActiveAt(now)) continue;
      if (package.packageType != DeviceServicePackageType.allRoundAi &&
          package.packageType != DeviceServicePackageType.allRoundAiAndCloud) {
        continue;
      }
      starts.add(package.startAt);
    }
    if (starts.isEmpty) return 0;
    final earliest = starts.reduce(
      (first, second) => first.isBefore(second) ? first : second,
    );
    final days = now.difference(earliest).inDays;
    return days < 0 ? 1 : days + 1;
  }
}
