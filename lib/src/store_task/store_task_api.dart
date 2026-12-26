import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';
import 'store_task_models.dart';

/// 门店任务网关契约（见 `codex/api/service_gateway_api.md` 第 8.26 节）。
///
/// 两条接口构成完整线下闭环：
/// - `GET /orders/store_tasks` 拉取当前账号可见的门店任务与同步余额；
/// - `POST /orders/store_tasks/{taskId}/check_in` 提交扫码得到的核销码，
///   服务端校验后把奖励毛球幂等入账并返回已完成任务。
///
/// 线下任务没有「领取」步骤（产品口径：点「去看看」查看任务与门店位置，到店
/// 扫码核销即可），因此客户端不再调用 `accept` 接口。
final class StoreTaskApi {
  const StoreTaskApi(this._client);

  /// `GET /furball_home/orders/store_tasks`
  static const snapshotPath = '/furball_home/orders/store_tasks';

  final AuthenticatedApiClient _client;

  /// `POST /furball_home/orders/store_tasks/{taskId}/check_in`
  static String checkInPath(String taskId) =>
      '/furball_home/orders/store_tasks/$taskId/check_in';

  /// 拉取门店任务快照（任务列表 + 同步余额）。
  Future<StoreTaskSnapshot> fetchSnapshot({
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      snapshotPath,
      cancellation: cancellation,
    );
    return parseStoreTaskSnapshot(response);
  }

  /// 提交门店核销码完成核销并发放奖励。
  ///
  /// [checkInToken] 必须是扫码解析出的 43 位不透明核销码（见
  /// `StoreTaskCheckInCode.tryParse`），不是完整二维码 URI。
  Future<StoreTaskCheckInResult> checkIn({
    required String taskId,
    required String checkInToken,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      checkInPath(taskId),
      <String, Object?>{
        'checkInToken': checkInToken,
        'idempotencyKey': idempotencyKey,
      },
      cancellation: cancellation,
    );
    return parseStoreTaskCheckInResult(response);
  }
}

/// 解析 `GET /orders/store_tasks` 成功响应。
StoreTaskSnapshot parseStoreTaskSnapshot(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return StoreTaskSnapshot(
    balance: reader.requiredInt64('balance'),
    serverTimeUtc: reader.requiredUnixDateTime('serverTimeUtcMs'),
    tasks: reader
        .objectList('tasks')
        .map(parseStoreTask)
        .toList(growable: false),
  );
}

/// 解析 `POST /check_in` 成功响应。
StoreTaskCheckInResult parseStoreTaskCheckInResult(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return StoreTaskCheckInResult(
    task: parseStoreTask(reader.requiredObject('task')),
    creditedPoints: reader.requiredInt64('creditedPoints'),
    balance: reader.requiredInt64('balance'),
    verifiedAtUtc: reader.requiredUnixDateTime('verifiedAtUtcMs'),
    alreadyVerified: reader.requiredBool('alreadyVerified'),
  );
}

/// 解析单条门店任务。
StoreTask parseStoreTask(Map<String, Object?> json) {
  final reader = _jsonReader(json);
  return StoreTask(
    taskId: reader.requiredString('taskId'),
    taskCode: reader.requiredString('taskCode'),
    storeName: reader.requiredString('storeName'),
    storeBranchName: reader.optionalString('storeBranchName') ?? '',
    storeAddress: reader.optionalString('storeAddress') ?? '',
    storePhone: reader.optionalString('storePhone') ?? '',
    serviceName: reader.requiredString('serviceName'),
    rewardPoints: reader.requiredInt64('rewardPoints'),
    storeLatitude: reader.optionalDouble('storeLatitude'),
    storeLongitude: reader.optionalDouble('storeLongitude'),
    status: StoreTaskStatus.fromServerName(reader.optionalString('status')),
    acceptedAtUtc: reader.optionalUnixDateTime('acceptedAtUtcMs'),
    expiresAtUtc: reader.optionalUnixDateTime('expiresAtUtcMs'),
    completedAtUtc: reader.optionalUnixDateTime('completedAtUtcMs'),
    creditedPoints: reader.optionalInt64('creditedPoints') ?? 0,
  );
}

/// 本 feature 的 JSON 解析配置：空串保持原样（门店地址允许为空串），
/// Unix 时间戳 `0` 按 1970-01-01 处理（与其他订单类接口一致）。
JsonReader _jsonReader(Map<String, Object?> source) =>
    JsonReader(source, optionalStringEmptyToNull: false, unixZeroIsEpoch: true);
