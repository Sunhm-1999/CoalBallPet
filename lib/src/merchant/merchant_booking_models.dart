import '../network/json_reader.dart';
import 'merchant_models.dart';

/// 预约单状态（契约 §3.7 / §4.3，**2026-11-17 merchant_rpc 免支付新契约**）。
///
/// `status` 原样透出 `merchant_order.status`：主状态只由商家端写
/// （`PENDING_ACCEPT → WAITING → SERVING → DONE`），服务端**不按**预约时间推导，
/// 客户端更不推导（契约 §8）。
///
/// `PENDING_PAYMENT` / `PENDING_VERIFY` / `REFUNDED` 只在**历史订单**里出现
/// （2026-11-17 支付与核销下线前的存量单）：新单不会再产生，页面按「历史订单 /
/// 已结束」中性展示，不提供支付与核销入口。
enum MerchantBookingStatus {
  pendingPayment('PENDING_PAYMENT'),
  pendingAccept('PENDING_ACCEPT'),
  pendingReschedule('PENDING_RESCHEDULE'),
  waiting('WAITING'),
  serving('SERVING'),
  pendingVerify('PENDING_VERIFY'),
  done('DONE'),
  noShow('NO_SHOW'),
  cancelled('CANCELLED'),
  refunded('REFUNDED'),
  unknown('');

  const MerchantBookingStatus(this.wireName);

  final String wireName;

  static MerchantBookingStatus fromWire(Object? value) => switch (value) {
    'PENDING_PAYMENT' => pendingPayment,
    'PENDING_ACCEPT' => pendingAccept,
    'PENDING_RESCHEDULE' => pendingReschedule,
    'WAITING' => waiting,
    'SERVING' => serving,
    'PENDING_VERIFY' => pendingVerify,
    'DONE' => done,
    'NO_SHOW' => noShow,
    'CANCELLED' => cancelled,
    'REFUNDED' => refunded,
    _ => unknown,
  };

  /// 能否取消（`PENDING_ACCEPT` / `WAITING`，后端已支持；2026-11-17 起客户端自判）。
  bool get canCancel => this == pendingAccept || this == waiting;

  /// 能否改约（`PENDING_ACCEPT` / `WAITING`，以及商家拒绝后的 `PENDING_RESCHEDULE`）。
  bool get canReschedule =>
      this == pendingAccept || this == pendingReschedule || this == waiting;

  /// 能否「再次预约」（`DONE` / `NO_SHOW`）。
  bool get canRebook => this == done || this == noShow;

  /// 终态（不再变化，不必轮询）。
  bool get isTerminal =>
      this == done ||
      this == noShow ||
      this == cancelled ||
      this == refunded ||
      this == unknown;
}

/// 一张预约单（契约 §3.7 `booking` / §3.8 / §3.9 同构）。
///
/// 2026-11-17 起没有金额、支付渠道、核销码与退款：`*Ms` 字段补齐成 [DateTime]
/// （0 视为「还没有」），历史单里已删除的支付字段一律按缺省处理。
final class MerchantBooking {
  const MerchantBooking({
    required this.orderNo,
    required this.status,
    required this.storeId,
    required this.storeCode,
    required this.storeName,
    required this.storeAvatarUrl,
    required this.storeAddress,
    required this.storePhone,
    required this.serviceId,
    required this.serviceName,
    required this.durationMin,
    required this.petId,
    required this.petName,
    required this.petBreed,
    required this.appointmentDate,
    required this.slotStart,
    required this.appointmentAt,
    required this.createdAt,
    required this.completedAt,
    required this.reviewRating,
    required this.reviewTags,
    required this.reviewedAt,
    required this.canReview,
    required this.cancelReason,
    required this.cancelledAt,
    required this.rejectReasonCode,
    required this.rejectReasonText,
    this.cancelReasonCode = '',
  });

  /// 订单号（`MB` 前缀，与旧 `CR` 前缀无关；只做展示与路径参数）。
  final String orderNo;
  final MerchantBookingStatus status;
  final String storeId;
  final String storeCode;
  final String storeName;

  /// 门店图片（「我的预约」卡左侧那枚圆形图）：优先 `storeAvatarUrl`（商家端
  /// 「门店设置」上传的头像），没有时退回 `storeCoverUrl`（入驻门头照）；两者都空
  /// = 这家店没有图，页面画默认图标。
  ///
  /// **为什么由服务端下发、而不是下单时由 App 带着传**：Booking 已经带 `storeId`，
  /// 服务端取当前门店头像即可（契约 §15.3）。客户端传只能覆盖之后新下的单——历史单
  /// 仍是默认图；头像又是客户端可写字段，且商家换头像后老单不会跟着更新。
  /// 字段缺失（老服务端）按空串处理，不抛异常。
  final String storeAvatarUrl;
  final String storeAddress;
  final String storePhone;
  final String serviceId;
  final String serviceName;
  final int durationMin;
  final String petId;
  final String petName;
  final String petBreed;

  /// 业务日期 `YYYY-MM-DD`（Asia/Shanghai）。
  final String appointmentDate;

  /// `HH:MM`（业务时区）。
  final String slotStart;

  /// 预约开始时刻（UTC 毫秒）：**只用于展示**，不参与状态推导（2026-11-06 契约）。
  final DateTime? appointmentAt;
  final DateTime? createdAt;

  /// 完成时刻（`merchant_order.completed_at`）：**真正的完成时间**，只有 `DONE` 非空。
  final DateTime? completedAt;

  final int reviewRating;
  final List<String> reviewTags;
  final DateTime? reviewedAt;

  /// 能否评价：**唯一口径由服务端下发**（2026-11-17 起 = `status=DONE` 且未评价）。
  /// 客户端不用 `status == DONE && !isReviewed` 自行推导。
  final bool canReview;
  final String cancelReason;
  final DateTime? cancelledAt;
  final String rejectReasonCode;
  final String rejectReasonText;

  /// 取消原因码（仅 `CANCELLED` 有值，如 `USER_CANCEL`；`PAY_TIMEOUT` /
  /// `PAY_PARAM_FAILED` 只可能出现在历史（支付时代）订单上）。缺失按空串处理。
  final String cancelReasonCode;

  /// `CANCELLED` + `cancelReasonCode=PAY_TIMEOUT`（历史支付单）：文案显示「已过期」。
  bool get isPaymentTimedOut =>
      status == MerchantBookingStatus.cancelled &&
      cancelReasonCode == 'PAY_TIMEOUT';

  /// 是否「商家超时未接单」：状态落在 `PENDING_RESCHEDULE`，原因码是
  /// `ACCEPT_TIMEOUT`（2026-11-09 新口径：超时不自动关单，改用原订单重新预约）。
  ///
  /// 普通「商家拒绝」同样是 `PENDING_RESCHEDULE`，但原因码不是这个值；
  /// 页面文案与主按钮必须靠它区分，不能只看状态。
  bool get isAcceptTimedOut =>
      status == MerchantBookingStatus.pendingReschedule &&
      rejectReasonCode == 'ACCEPT_TIMEOUT';

  /// 是否已评价（一单一评，契约 §3.13）。
  ///
  /// 只用于展示「已评价」；能不能评价看 [canReview]。
  bool get isReviewed => reviewedAt != null || reviewRating > 0;

  /// 到店时间里的日期部分（解析失败返回 null，页面直接显示原始字符串）。
  DateTime? get appointmentDay => merchantParseDate(appointmentDate);

  static MerchantBooking fromJson(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    return MerchantBooking(
      orderNo: reader.requiredString('orderNo'),
      status: MerchantBookingStatus.fromWire(reader.source['status']),
      storeId: reader.optionalString('storeId') ?? '',
      storeCode: reader.optionalString('storeCode') ?? '',
      storeName: reader.optionalString('storeName') ?? '',
      storeAvatarUrl: _storeImageUrl(reader),
      storeAddress: reader.optionalString('storeAddress') ?? '',
      storePhone: reader.optionalString('storePhone') ?? '',
      serviceId: reader.optionalString('serviceId') ?? '',
      serviceName: reader.optionalString('serviceName') ?? '',
      durationMin: reader.optionalInt('durationMin') ?? 0,
      petId: reader.optionalString('petId') ?? '',
      petName: reader.optionalString('petName') ?? '',
      petBreed: reader.optionalString('petBreed') ?? '',
      appointmentDate: reader.optionalString('appointmentDate') ?? '',
      slotStart: reader.optionalString('slotStart') ?? '',
      appointmentAt: reader.optionalUnixDateTime('appointmentAtMs'),
      createdAt: reader.optionalUnixDateTime('createdAtMs'),
      completedAt: reader.optionalUnixDateTime('completedAtMs'),
      reviewRating: reader.optionalInt('reviewRating') ?? 0,
      reviewTags: reader.stringList('reviewTags'),
      reviewedAt: reader.optionalUnixDateTime('reviewedAtMs'),
      canReview: reader.optionalBool('canReview') ?? false,
      cancelReason: reader.optionalString('cancelReason') ?? '',
      cancelledAt: reader.optionalUnixDateTime('cancelledAtMs'),
      rejectReasonCode: reader.optionalString('rejectReasonCode') ?? '',
      rejectReasonText: reader.optionalString('rejectReasonText') ?? '',
      cancelReasonCode: reader.optionalString('cancelReasonCode') ?? '',
    );
  }
}

/// `GET /bookings` 一页（契约 §3.8）。
final class MerchantBookingsFeed {
  MerchantBookingsFeed({
    required List<MerchantBooking> bookings,
    required this.total,
    required this.page,
    required this.pageSize,
  }) : bookings = List<MerchantBooking>.unmodifiable(bookings);

  final List<MerchantBooking> bookings;
  final int total;
  final int page;
  final int pageSize;

  bool get hasMore => page * pageSize < total;

  static MerchantBookingsFeed fromJson(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    return MerchantBookingsFeed(
      bookings: reader
          .objectList('bookings')
          .map(MerchantBooking.fromJson)
          .toList(growable: false),
      total: reader.optionalInt64('total')?.toInt() ?? 0,
      page: reader.optionalInt('page') ?? 1,
      pageSize: reader.optionalInt('pageSize') ?? 20,
    );
  }
}

/// 预约单里的门店图片：`storeAvatarUrl` 优先，其次 `storeCoverUrl`（门头照兜底）。
///
/// 容错口径与门店模型的 `_mediaUrlList` 一致：缺字段 / `null` / 非字符串一律当
/// 「没有图」，不抛 `FormatException` 把整页打成加载失败（灰度期服务端可能还没下发）。
/// 地址带签名参数，原样使用，不拼域名、不截断、不改写。
String _storeImageUrl(JsonReader reader) {
  for (final key in const <String>['storeAvatarUrl', 'storeCoverUrl']) {
    final value = reader.source[key];
    if (value is String && value.trim().isNotEmpty) return value;
  }
  return '';
}
