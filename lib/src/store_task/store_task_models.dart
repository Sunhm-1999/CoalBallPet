/// 门店任务（线下到店 + 扫码核销）领域模型。
///
/// 业务闭环：任务在任务中心「线下任务」分组展示 → 用户点「去看看」查看任务
/// 介绍与门店位置（可一键拉起第三方地图 App 导航）→ 到店消费后扫描门店核销
/// 二维码 → 服务端校验核销码并自动把奖励毛球入账 → 客户端弹窗反馈实际奖励。
/// 状态与奖励数值全部以服务端下发为准，客户端不硬编码、不本地判定。
///
/// 线下任务没有「领取」这一步：任务下发即可到店核销（`AVAILABLE` 状态同样
/// 允许提交核销码），服务端也保留 `ACCEPTED` 状态以兼容历史数据。
///
/// 契约见 `codex/api/service_gateway_api.md` 第 8.26 节，机器码见
/// `codex/code/code.md` 第 1.6 / 3.4 节。
library;

/// 门店任务状态（服务端 `ORDER_STORE_TASK_STATUS_*`）。
///
/// [unknown] 用于服务端下发未知/缺失枚举时的安全兜底：未知状态按「不可操作」
/// 渲染，绝不猜测成可领取或可核销。
enum StoreTaskStatus {
  /// 可参与：尚未到店核销；线下任务可直接到店扫码核销。
  available,

  /// 进行中：历史数据里已领取但未核销（线下任务流程已取消「领取」步骤，
  /// 该状态仅用于兼容服务端历史/活动任务，可与 [available] 一样直接核销）。
  accepted,

  /// 已完成：已核销且奖励已入账。
  completed,

  /// 已过期：超过有效期未核销，不可再操作。
  expired,

  /// 未知状态兜底。
  unknown;

  static StoreTaskStatus fromServerName(String? name) => switch (name) {
    'ORDER_STORE_TASK_STATUS_AVAILABLE' => StoreTaskStatus.available,
    'ORDER_STORE_TASK_STATUS_ACCEPTED' => StoreTaskStatus.accepted,
    'ORDER_STORE_TASK_STATUS_COMPLETED' => StoreTaskStatus.completed,
    'ORDER_STORE_TASK_STATUS_EXPIRED' => StoreTaskStatus.expired,
    _ => StoreTaskStatus.unknown,
  };
}

/// 门店任务业务失败分类（HTTP code + 机器码统一归类）。
///
/// 页面据 [StoreTaskFailureKind] 选择文案与是否允许重扫，不解析服务端文本；
/// 归类实现见 `store_task_repository.dart` 的 `mapStoreTaskFailure`，
/// 文案见 `StoreTaskMessageCatalog.failureMessage`。
enum StoreTaskFailureKind {
  /// 任务不存在或不属于当前账号（`ORDER_STORE_TASK_NOT_FOUND`）。
  notFound,

  /// 任务状态不允许当前动作（已完成重复核销、任务已下线等）。
  stateConflict,

  /// 任务已过有效期（`ORDER_STORE_TASK_EXPIRED`）。
  expired,

  /// 核销码无效、已失效或不属于该门店（`ORDER_STORE_TASK_QR_INVALID`）。
  invalidQr,

  /// 同一幂等键被用于不同参数（`ORDER_IDEMPOTENCY_CONFLICT`）。
  idempotencyConflict,

  unauthenticated,
  rateLimited,
  serviceUnavailable,

  /// 本次调用没有产生结果且无需提示：同一次动作重复触发、被更新的请求取代，
  /// 或请求在返回前状态已被刷新（页面静默处理，不弹提示）。
  cancelled,
  timeout,
  connection,
  contract,
  other,
}

/// 一条门店任务。
///
/// [storeName]/[storeBranchName]/[storeAddress]/[serviceName] 属于门店内容数据
/// （服务端下发，可能随运营调整），客户端只负责与本地化模板拼接，不写死门店。
/// [storeLatitude]/[storeLongitude] 为门店位置的 GCJ-02 坐标（与高德地图同源），
/// 供详情页「导航」按钮拉起第三方地图 App；门店未下发坐标时详情页不展示导航
/// 按钮，绝不猜坐标。
final class StoreTask {
  const StoreTask({
    required this.taskId,
    required this.taskCode,
    required this.storeName,
    required this.storeBranchName,
    required this.storeAddress,
    required this.serviceName,
    required this.rewardPoints,
    required this.status,
    this.storePhone = '',
    this.storeLatitude,
    this.storeLongitude,
    this.acceptedAtUtc,
    this.expiresAtUtc,
    this.completedAtUtc,
    this.creditedPoints = 0,
  });

  /// 领取/核销接口使用的任务标识。
  final String taskId;

  /// 客户端本地化任务名称的稳定机器码（如 `store_bath_jichongjia`）。
  final String taskCode;

  /// 门店品牌名，例如「极宠家」。
  final String storeName;

  /// 门店分店名，例如「天元西路店」。
  final String storeBranchName;

  /// 门店详细地址，例如「南京市江宁区天元西路 88 号」。
  final String storeAddress;

  /// 服务端门店联系电话；缺失时禁用电话预约。
  final String storePhone;

  bool get hasStorePhone => storePhone.trim().isNotEmpty;

  /// 门店展示名（品牌 · 分店）；分店缺失时只显示品牌。
  ///
  /// 「附近门店」列表行、门店弹层标题与语义标签共用同一口径。
  String get storeDisplayName =>
      storeBranchName.isEmpty ? storeName : '$storeName · $storeBranchName';

  /// 到店服务名，例如「洗澡」。
  final String serviceName;

  /// 核销后发放的毛球奖励。
  final int rewardPoints;

  /// 门店纬度（GCJ-02）；为空表示服务端未下发门店坐标。
  final double? storeLatitude;

  /// 门店经度（GCJ-02）；为空表示服务端未下发门店坐标。
  final double? storeLongitude;

  final StoreTaskStatus status;

  /// 领取时刻（服务端下发；未领取为空）。
  final DateTime? acceptedAtUtc;

  /// 任务有效期截止时刻（为空表示服务端未设置有效期）。
  final DateTime? expiresAtUtc;

  /// 核销完成时刻（未完成为空）。
  final DateTime? completedAtUtc;

  /// 核销实际发放的毛球（服务端记录口径，可能因运营配置与
  /// [rewardPoints] 不同；未核销为 0）。
  final int creditedPoints;

  bool get isAvailable => status == StoreTaskStatus.available;
  bool get isAccepted => status == StoreTaskStatus.accepted;
  bool get isCompleted => status == StoreTaskStatus.completed;
  bool get isExpired => status == StoreTaskStatus.expired;

  /// 是否还能点击进做任务（已完成/已过期/未知状态不可操作）。
  bool get isActionable => isAvailable || isAccepted;

  /// 门店是否带可导航坐标：经纬度都下发且不为默认原点时才提供导航入口。
  bool get hasStoreLocation {
    final latitude = storeLatitude;
    final longitude = storeLongitude;
    return latitude != null &&
        longitude != null &&
        latitude != 0 &&
        longitude != 0;
  }

  /// 核销后已到账的毛球展示值：已核销时优先展示服务端实际发放值。
  int get grantedPoints =>
      isCompleted && creditedPoints > 0 ? creditedPoints : rewardPoints;

  StoreTask copyWith({
    String? taskId,
    String? taskCode,
    String? storeName,
    String? storeBranchName,
    String? storeAddress,
    String? storePhone,
    String? serviceName,
    int? rewardPoints,
    double? storeLatitude,
    double? storeLongitude,
    StoreTaskStatus? status,
    DateTime? acceptedAtUtc,
    DateTime? expiresAtUtc,
    DateTime? completedAtUtc,
    int? creditedPoints,
  }) {
    return StoreTask(
      taskId: taskId ?? this.taskId,
      taskCode: taskCode ?? this.taskCode,
      storeName: storeName ?? this.storeName,
      storeBranchName: storeBranchName ?? this.storeBranchName,
      storeAddress: storeAddress ?? this.storeAddress,
      storePhone: storePhone ?? this.storePhone,
      serviceName: serviceName ?? this.serviceName,
      rewardPoints: rewardPoints ?? this.rewardPoints,
      storeLatitude: storeLatitude ?? this.storeLatitude,
      storeLongitude: storeLongitude ?? this.storeLongitude,
      status: status ?? this.status,
      acceptedAtUtc: acceptedAtUtc ?? this.acceptedAtUtc,
      expiresAtUtc: expiresAtUtc ?? this.expiresAtUtc,
      completedAtUtc: completedAtUtc ?? this.completedAtUtc,
      creditedPoints: creditedPoints ?? this.creditedPoints,
    );
  }
}

/// `GET /furball_home/orders/store_tasks` 成功响应。
final class StoreTaskSnapshot {
  StoreTaskSnapshot({
    required this.balance,
    required this.serverTimeUtc,
    required List<StoreTask> tasks,
  }) : tasks = List<StoreTask>.unmodifiable(tasks);

  /// 同步的毛球余额（任务区与钱包共用同一真源）。
  final int balance;

  final DateTime serverTimeUtc;

  /// 当前账号可见的门店任务，按服务端稳定顺序（进行中优先，其次可领取）。
  final List<StoreTask> tasks;
}

/// `POST /furball_home/orders/store_tasks/{taskId}/check_in` 成功响应。
///
/// [alreadyVerified] 为 true 表示该任务此前已完成核销（同幂等键重试回放或
/// 重复扫码），奖励不会重复发放，[creditedPoints] 为首次核销实际发放值。
final class StoreTaskCheckInResult {
  const StoreTaskCheckInResult({
    required this.task,
    required this.creditedPoints,
    required this.balance,
    required this.verifiedAtUtc,
    required this.alreadyVerified,
  });

  final StoreTask task;
  final int creditedPoints;
  final int balance;
  final DateTime verifiedAtUtc;
  final bool alreadyVerified;
}
