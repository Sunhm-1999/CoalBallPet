import '../network/api_client.dart';

/// 商户链路失败的**语义分类**（页面按它取文案，不解析 message / 不看 HTTP status）。
///
/// 与 `OrdersFailureKind` 同一套做法：API 层把 `ApiException` 归一成业务分类，
/// 文案目录（`MerchantMessages`）负责把它翻成给用户看的一句话，页面只在
/// `cancelled` 这一档静默丢弃（AGENTS §38）。
///
/// 分类依据是契约 §2 的错误码表——**按 `code` 分支**，HTTP status 只做兜底；
/// 同一个业务 code 可能是 400 / 409 / 412。`UNIMPLEMENTED` 单独一档：灰度期网关
/// Mapping 还没开时就是这个码，页面据此降级提示「当前暂不可用」，不当成网络故障。
enum MerchantFailureKind {
  cancelled,

  /// 网络 / 超时 / 平台不支持这类「重试可能就好了」的失败。
  network,

  /// 登录态失效：交给全局会话链路处理，页面不自己弹（§17）。
  unauthenticated,

  /// `STORE_NOT_FOUND`：门店不存在或已下线，回列表并提示。
  storeNotFound,

  /// `STORE_UNAVAILABLE`：门店暂停 / 关闭，不可下单。
  storeUnavailable,

  /// `SERVICE_NOT_FOUND` / `SERVICE_UNAVAILABLE`：服务下架，提示刷新详情。
  serviceUnavailable,

  /// `SLOT_NOT_AVAILABLE` / `SLOT_FULL`：时段不可约 / 已满，提示刷新时段。
  slotUnavailable,

  /// 其他 `NOT_FOUND` 类（评价 / 订单）。
  notFound,

  /// `BOOKING_STATE_CONFLICT` 这类「状态变了」：刷新订单后按新状态置灰。
  conflict,

  /// `BOOKING_ALREADY_REVIEWED`：一单一评，评价入口该消失（契约 §3.13）。
  alreadyReviewed,

  /// `PET_ACCESS_DENIED`：宠物不属于当前账号 / 已删除。
  petUnavailable,

  /// 同一个幂等键的请求仍在处理中（`IDEMPOTENCY_IN_PROGRESS`）：稍等刷新，不要换 key。
  requestPending,

  /// 字段非法 / 同一时段改约 / 评价内容超限等服务端校验失败。
  invalidRequest,

  /// `PAYMENT_AMOUNT_MISMATCH`：价格变动，必须回门店页刷新价目后重新确认（§2）。
  amountMismatch,

  /// `UNIMPLEMENTED`：服务端该接口尚未上线——只提示「当前暂不可用」，不回退旧链路
  /// （旧 `care/*` 已删除）。
  unimplemented,

  /// 其余 5xx / 未知。
  server,
}

/// 把 [ApiException] 归一成 [MerchantFailureKind]。
///
/// 刻意**不看 message**：契约 §2 明确错误体只有 `{"code":"MACHINE_CODE"}`。
MerchantFailureKind merchantFailureKindOf(Object error) {
  if (error is! ApiException) return MerchantFailureKind.server;
  return switch (error.failure) {
    ApiCancelledFailure() => MerchantFailureKind.cancelled,
    ApiTimeoutFailure() ||
    ApiConnectionFailure() ||
    ApiUnsupportedFailure() => MerchantFailureKind.network,
    ApiContractFailure() => MerchantFailureKind.server,
    ApiServerFailure(:final statusCode, :final code) => _serverFailureKind(
      statusCode,
      code,
    ),
  };
}

MerchantFailureKind _serverFailureKind(int statusCode, String? code) {
  return switch (code) {
    'AUTH_UNAUTHENTICATED' ||
    'AUTH_REFRESH_TOKEN_INVALID' ||
    'COMMON_UNAUTHENTICATED' => MerchantFailureKind.unauthenticated,
    'STORE_NOT_FOUND' => MerchantFailureKind.storeNotFound,
    'STORE_UNAVAILABLE' => MerchantFailureKind.storeUnavailable,
    'SERVICE_NOT_FOUND' ||
    'SERVICE_UNAVAILABLE' => MerchantFailureKind.serviceUnavailable,
    'SLOT_NOT_AVAILABLE' || 'SLOT_FULL' => MerchantFailureKind.slotUnavailable,
    'BOOKING_NOT_FOUND' => MerchantFailureKind.notFound,
    'PET_ACCESS_DENIED' => MerchantFailureKind.petUnavailable,
    'IDEMPOTENCY_IN_PROGRESS' => MerchantFailureKind.requestPending,
    'IDEMPOTENCY_KEY_REQUIRED' ||
    'IDEMPOTENCY_KEY_REUSED' ||
    'REQUEST_FIELD_INVALID' ||
    'RESCHEDULE_SAME_TIME' ||
    'REVIEW_RATING_INVALID' ||
    'REVIEW_CONTENT_TOO_LONG' ||
    'REVIEW_IMAGE_INVALID' ||
    'REVIEW_IMAGE_TOO_LARGE' => MerchantFailureKind.invalidRequest,
    'PAYMENT_AMOUNT_MISMATCH' => MerchantFailureKind.amountMismatch,
    'BOOKING_ALREADY_REVIEWED' => MerchantFailureKind.alreadyReviewed,
    'REVIEW_IMAGE_LIMIT_REACHED' => MerchantFailureKind.conflict,
    'BOOKING_STATE_CONFLICT' ||
    'BOOKING_ALREADY_PAID' => MerchantFailureKind.conflict,
    'UNIMPLEMENTED' => MerchantFailureKind.unimplemented,
    'RATE_LIMITED' ||
    'UPSTREAM_TIMEOUT' ||
    'UPSTREAM_UNAVAILABLE' ||
    'INTERNAL_ERROR' => MerchantFailureKind.server,
    _ when statusCode == 401 => MerchantFailureKind.unauthenticated,
    _ when statusCode == 404 => MerchantFailureKind.notFound,
    _ when statusCode == 409 || statusCode == 412 =>
      MerchantFailureKind.conflict,
    _ => MerchantFailureKind.server,
  };
}
