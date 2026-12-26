import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'store_task_api.dart';
import 'store_task_check_in_code.dart';
import 'store_task_models.dart';

/// 把仓储抛出的 [ApiException]/[FormatException]/[PreviewStoreTaskRejected]
/// 归类为稳定业务失败类型（[StoreTaskFailureKind] 定义见 `store_task_models.dart`）。
StoreTaskFailureKind mapStoreTaskFailure(Object error) {
  if (error is PreviewStoreTaskRejected) return error.kind;
  if (error is ApiException) {
    return switch (error.failure) {
      ApiServerFailure(:final code) => switch (code) {
        'ORDER_STORE_TASK_NOT_FOUND' => StoreTaskFailureKind.notFound,
        'ORDER_STORE_TASK_STATE_CONFLICT' ||
        'ORDER_STATE_CONFLICT' => StoreTaskFailureKind.stateConflict,
        'ORDER_STORE_TASK_EXPIRED' => StoreTaskFailureKind.expired,
        'ORDER_STORE_TASK_QR_INVALID' => StoreTaskFailureKind.invalidQr,
        'ORDER_IDEMPOTENCY_CONFLICT' =>
          StoreTaskFailureKind.idempotencyConflict,
        'AUTH_UNAUTHENTICATED' => StoreTaskFailureKind.unauthenticated,
        'RATE_LIMITED' => StoreTaskFailureKind.rateLimited,
        'UPSTREAM_UNAVAILABLE' ||
        'AUTH_SERVICE_UNAVAILABLE' => StoreTaskFailureKind.serviceUnavailable,
        _ => StoreTaskFailureKind.other,
      },
      ApiCancelledFailure() => StoreTaskFailureKind.cancelled,
      ApiTimeoutFailure() => StoreTaskFailureKind.timeout,
      ApiConnectionFailure() => StoreTaskFailureKind.connection,
      ApiUnsupportedFailure() => StoreTaskFailureKind.other,
      ApiContractFailure() => StoreTaskFailureKind.contract,
    };
  }
  if (error is FormatException) return StoreTaskFailureKind.contract;
  return StoreTaskFailureKind.other;
}

/// 门店任务数据源（`GET/POST /furball_home/orders/store_tasks*`，
/// 见 `codex/api/service_gateway_api.md` 第 8.26 节）。
///
/// 失败时抛出 `ApiException` / `FormatException`，由调用方 Notifier 归类为
/// [StoreTaskFailureKind] 并转错误态，页面只消费已分类结果。
abstract interface class StoreTaskRepository {
  /// 拉取门店任务快照（任务列表 + 同步余额）。
  Future<StoreTaskSnapshot> fetchSnapshot({RequestCancellation? cancellation});

  /// 提交门店核销码，服务端校验后把奖励毛球幂等入账并完成任务。
  Future<StoreTaskCheckInResult> checkIn({
    required String taskId,
    required String checkInToken,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  });
}

/// 按契约实现的后端仓库；生产装配使用本实现。
final class RemoteStoreTaskRepository implements StoreTaskRepository {
  const RemoteStoreTaskRepository(this._api);

  final StoreTaskApi _api;

  @override
  Future<StoreTaskSnapshot> fetchSnapshot({
    RequestCancellation? cancellation,
  }) => _api.fetchSnapshot(cancellation: cancellation);

  @override
  Future<StoreTaskCheckInResult> checkIn({
    required String taskId,
    required String checkInToken,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) => _api.checkIn(
    taskId: taskId,
    checkInToken: checkInToken,
    idempotencyKey: idempotencyKey,
    cancellation: cancellation,
  );
}

/// 页面 UI 闭环与测试使用的本地预览数据源，不依赖后端。
///
/// 同一 Provider 实例保留本次会话的核销结果，因此任务中心「线下任务」列表、
/// 任务详情页、扫码页与完成弹窗看到同一份状态（与签到
/// `PreviewCheckInRepository` 同思路）。
///
/// 预览规则：
/// - 核销码按 [previewTokenFor] 由任务 id 确定性生成，只接受属于该任务的核销码
///   （用于演示「扫错门店码」的失败路径）；核销码格式校验与线上一致；
/// - 核销奖励按任务 `rewardPoints` 一次性计入余额，重复核销返回
///   `alreadyVerified: true` 且不再加钱（与线上幂等口径一致）；
/// - 线下任务没有「领取」步骤：`AVAILABLE` 与 `ACCEPTED` 都允许直接核销，
///   已完成任务重复核销走幂等回放。
final class PreviewStoreTaskRepository implements StoreTaskRepository {
  PreviewStoreTaskRepository({
    DateTime Function()? now,
    int initialBalance = 1280,
    List<StoreTask> initialTasks = const <StoreTask>[],
  }) : _now = now ?? DateTime.now,
       _balance = initialBalance,
       _tasks = initialTasks.isEmpty
           ? List<StoreTask>.of(previewDefaultStoreTasks)
           : List<StoreTask>.of(initialTasks);

  final DateTime Function() _now;
  int _balance;
  final List<StoreTask> _tasks;

  /// 极宠家（天元西路店）门店位置（GCJ-02）。
  static const double _jichongjiaLatitude = 31.9455;
  static const double _jichongjiaLongitude = 118.8265;
  static const String _jichongjiaPreviewPhone = '025-00000000';

  /// 珍爱宠物医院（双龙大道店）门店位置（GCJ-02）。
  static const double _zhenaiLatitude = 31.9390;
  static const double _zhenaiLongitude = 118.8350;

  /// 预览默认线下任务：需求给出的三家到店场景 + 主动拓展的门店服务。
  ///
  /// 门店内容（门店名/分店/地址/坐标/服务名/奖励）与线上一致按服务端口径建模，
  /// 客户端只拼文案；任务顺序固定，便于演示与用例稳定断言。
  static const List<StoreTask> previewDefaultStoreTasks = <StoreTask>[
    StoreTask(
      taskId: 'preview-store-task-jichongjia-bath',
      taskCode: 'store_bath_jichongjia',
      storeName: '极宠家',
      storeBranchName: '天元西路店',
      storeAddress: '南京市江宁区天元西路 88 号',
      storePhone: _jichongjiaPreviewPhone,
      serviceName: '洗澡',
      rewardPoints: 12000,
      storeLatitude: _jichongjiaLatitude,
      storeLongitude: _jichongjiaLongitude,
      status: StoreTaskStatus.available,
    ),
    StoreTask(
      taskId: 'preview-store-task-jichongjia-consume',
      taskCode: 'store_consume_jichongjia',
      storeName: '极宠家',
      storeBranchName: '天元西路店',
      storeAddress: '南京市江宁区天元西路 88 号',
      storePhone: _jichongjiaPreviewPhone,
      serviceName: '消费',
      rewardPoints: 12000,
      storeLatitude: _jichongjiaLatitude,
      storeLongitude: _jichongjiaLongitude,
      status: StoreTaskStatus.available,
    ),
    StoreTask(
      taskId: 'preview-store-task-jichongjia-grooming',
      taskCode: 'store_grooming_jichongjia',
      storeName: '极宠家',
      storeBranchName: '天元西路店',
      storeAddress: '南京市江宁区天元西路 88 号',
      storePhone: _jichongjiaPreviewPhone,
      serviceName: '美容造型',
      rewardPoints: 12000,
      storeLatitude: _jichongjiaLatitude,
      storeLongitude: _jichongjiaLongitude,
      status: StoreTaskStatus.available,
    ),
    StoreTask(
      taskId: 'preview-store-task-jichongjia-deworm',
      taskCode: 'store_deworm_jichongjia',
      storeName: '极宠家',
      storeBranchName: '天元西路店',
      storeAddress: '南京市江宁区天元西路 88 号',
      storePhone: _jichongjiaPreviewPhone,
      serviceName: '驱虫护理',
      rewardPoints: 12000,
      storeLatitude: _jichongjiaLatitude,
      storeLongitude: _jichongjiaLongitude,
      status: StoreTaskStatus.available,
    ),
    StoreTask(
      taskId: 'preview-store-task-zhenai-therapy',
      taskCode: 'store_therapy_zhenai',
      storeName: '珍爱宠物医院',
      storeBranchName: '双龙大道店',
      storeAddress: '南京市江宁区双龙大道 1234 号',
      serviceName: '理疗',
      rewardPoints: 12000,
      storeLatitude: _zhenaiLatitude,
      storeLongitude: _zhenaiLongitude,
      status: StoreTaskStatus.available,
    ),
    StoreTask(
      taskId: 'preview-store-task-zhenai-checkup',
      taskCode: 'store_checkup_zhenai',
      storeName: '珍爱宠物医院',
      storeBranchName: '双龙大道店',
      storeAddress: '南京市江宁区双龙大道 1234 号',
      serviceName: '年度体检',
      rewardPoints: 12000,
      storeLatitude: _zhenaiLatitude,
      storeLongitude: _zhenaiLongitude,
      status: StoreTaskStatus.available,
    ),
    StoreTask(
      taskId: 'preview-store-task-zhenai-vaccine',
      taskCode: 'store_vaccine_zhenai',
      storeName: '珍爱宠物医院',
      storeBranchName: '双龙大道店',
      storeAddress: '南京市江宁区双龙大道 1234 号',
      serviceName: '疫苗接种',
      rewardPoints: 12000,
      storeLatitude: _zhenaiLatitude,
      storeLongitude: _zhenaiLongitude,
      status: StoreTaskStatus.available,
    ),
    StoreTask(
      taskId: 'preview-store-task-zhenai-dental',
      taskCode: 'store_dental_zhenai',
      storeName: '珍爱宠物医院',
      storeBranchName: '双龙大道店',
      storeAddress: '南京市江宁区双龙大道 1234 号',
      serviceName: '洗牙护理',
      rewardPoints: 12000,
      storeLatitude: _zhenaiLatitude,
      storeLongitude: _zhenaiLongitude,
      status: StoreTaskStatus.available,
    ),
  ];

  static const String _tokenAlphabet =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

  /// 任务对应的预览核销码（43 位，满足契约格式）；演示二维码与测试共用。
  static String previewTokenFor(String taskId) {
    var value = taskId.codeUnits.fold<int>(
      17,
      (acc, unit) => (acc * 31 + unit) & 0x7fffffff,
    );
    final buffer = StringBuffer();
    for (var index = 0; index < 43; index++) {
      value = (value * 1103515245 + 12345) & 0x7fffffff;
      buffer.write(_tokenAlphabet[value % _tokenAlphabet.length]);
    }
    return buffer.toString();
  }

  StoreTask? _taskById(String taskId) {
    for (final task in _tasks) {
      if (task.taskId == taskId) return task;
    }
    return null;
  }

  void _replace(StoreTask task) {
    final index = _tasks.indexWhere((item) => item.taskId == task.taskId);
    if (index >= 0) _tasks[index] = task;
  }

  @override
  Future<StoreTaskSnapshot> fetchSnapshot({
    RequestCancellation? cancellation,
  }) async {
    return StoreTaskSnapshot(
      balance: _balance,
      serverTimeUtc: _now().toUtc(),
      tasks: List<StoreTask>.of(_tasks),
    );
  }

  @override
  Future<StoreTaskCheckInResult> checkIn({
    required String taskId,
    required String checkInToken,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final task = _taskById(taskId);
    if (task == null) {
      throw const PreviewStoreTaskRejected(StoreTaskFailureKind.notFound);
    }
    if (task.isCompleted) {
      // 幂等回放：已完成任务重复扫码不再发放奖励。
      return StoreTaskCheckInResult(
        task: task,
        creditedPoints: task.creditedPoints,
        balance: _balance,
        verifiedAtUtc: task.completedAtUtc ?? _now().toUtc(),
        alreadyVerified: true,
      );
    }
    if (task.isExpired) {
      throw const PreviewStoreTaskRejected(StoreTaskFailureKind.expired);
    }
    if (!task.isActionable) {
      throw const PreviewStoreTaskRejected(StoreTaskFailureKind.stateConflict);
    }
    if (checkInToken != previewTokenFor(taskId)) {
      throw const PreviewStoreTaskRejected(StoreTaskFailureKind.invalidQr);
    }
    final verifiedAt = _now().toUtc();
    final credited = task.rewardPoints;
    _balance += credited;
    final completed = task.copyWith(
      status: StoreTaskStatus.completed,
      completedAtUtc: verifiedAt,
      creditedPoints: credited,
    );
    _replace(completed);
    return StoreTaskCheckInResult(
      task: completed,
      creditedPoints: credited,
      balance: _balance,
      verifiedAtUtc: verifiedAt,
      alreadyVerified: false,
    );
  }
}

/// 预览数据源拒绝一次动作的稳定失败分类（[StoreTaskCheckInCode] 与之无关，
/// 仅用于把预览侧的校验结果映射到与线上一致的 [StoreTaskFailureKind]）。
final class PreviewStoreTaskRejected implements Exception {
  const PreviewStoreTaskRejected(this.kind);

  final StoreTaskFailureKind kind;

  @override
  String toString() => 'PreviewStoreTaskRejected($kind)';
}
