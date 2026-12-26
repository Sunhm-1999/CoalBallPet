import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';
import 'merchant_booking_models.dart';
import 'merchant_models.dart';

/// C 端「附近门店 / 到店服务」接口（`/furball_home/merchants/*`）。
///
/// 只做 HTTP 路径、query 拼装与 JSON → 领域模型解析，不含页面语义（AGENTS §36）：
/// - 全部接口都要登录，鉴权由 [AuthenticatedApiClient] 统一带上（契约 §2）；
/// - 成功响应**没有** `{code,data}` 包装，响应体就是业务 JSON 本体；
/// - 失败是「HTTP 非 2xx + `{"code":"MACHINE_CODE"}`」，**按 code 分支**，不给页面
///   暴露 message / HTTP status（契约 §2 错误码表）。
///
/// 2026-11-17 起本域**没有价格与支付**（推荐到店 + 预约接单）：预约是免费的到店
/// 请求，提交后直接进入 `PENDING_ACCEPT`，没有金额、支付渠道、核销码与退款。
/// 本文件因此**不再 import 任何支付 / 订单类型**（`orders_*` / `payments/*`），
/// merchant 域与支付彻底解耦。
final class MerchantApi {
  const MerchantApi(this._client);

  /// 网关前缀（契约 §2）。本地联调地址由 `AppConfig` 的 base URL 决定。
  static const String basePath = '/furball_home/merchants';

  /// 契约 §3.2：半径默认 5000，最大 20000。
  static const int defaultRadiusMeters = 5000;
  static const int maxRadiusMeters = 20000;

  /// 契约 §2：`pageSize` 默认 20、最大 50。
  static const int defaultPageSize = 20;
  static const int maxPageSize = 50;

  /// 评价图片上传超时：单张 ≤5 MiB，与学业素材上传同一档 120 秒。
  static const Duration reviewImageUploadTimeout = Duration(seconds: 120);

  /// 一张评价最多几张图（/review_images 服务端上限，App 同步收口）。
  static const int maxReviewImages = 9;

  final AuthenticatedApiClient _client;

  /// 类目字典（§3.1）。`categoryCode=0` 表示全部，由调用方传。
  Future<MerchantCategoryCatalog> listCategories({
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '$basePath/categories',
      cancellation: cancellation,
    );
    final reader = _reader(response);
    return MerchantCategoryCatalog(
      categories: reader
          .objectList('categories')
          .map(MerchantCategory.fromJson)
          .toList(growable: false),
      serverTimeUtc: reader.optionalUnixDateTime('serverTimeUtcMs'),
    );
  }

  /// 附近门店列表（§3.2）。
  ///
  /// 坐标是 **GCJ-02**（与高德 / App 地图同一坐标系）；未定位时传 [city]。
  /// 两者都不传时服务端返回空列表（契约 §3.2 注），调用方不要发这种请求。
  /// [storeTag] 为空表示不筛选；非空按单个门店能力标签精确匹配。
  Future<MerchantStoresPage> listStores({
    double? latitude,
    double? longitude,
    String? city,
    int categoryCode = 0,
    String storeTag = '',
    String keyword = '',
    MerchantSort sort = MerchantSort.distance,
    int page = 1,
    int pageSize = defaultPageSize,
    int radiusMeters = defaultRadiusMeters,
    RequestCancellation? cancellation,
  }) async {
    final trimmedCity = city?.trim() ?? '';
    final trimmedStoreTag = storeTag.trim();
    final trimmedKeyword = keyword.trim();
    final response = await _client.getJson(
      '$basePath/stores',
      query: <String, String>{
        if (latitude != null && longitude != null) ...<String, String>{
          'latitude': _decimal(latitude),
          'longitude': _decimal(longitude),
        },
        if (trimmedCity.isNotEmpty) 'city': trimmedCity,
        if (categoryCode > 0) 'categoryCode': '$categoryCode',
        if (trimmedStoreTag.isNotEmpty) 'storeTag': trimmedStoreTag,
        if (trimmedKeyword.isNotEmpty) 'keyword': trimmedKeyword,
        'sort': sort.wireName,
        'page': '$page',
        'pageSize': '${pageSize.clamp(1, maxPageSize)}',
        'radiusMeters': '${radiusMeters.clamp(1, maxRadiusMeters)}',
      },
      cancellation: cancellation,
    );
    return _storesPage(_reader(response));
  }

  /// 门店详情（§3.3）：门店资料 + 在售服务 + 评价摘要 + 最近可约。
  ///
  /// 坐标可选，只为让服务端算 `distanceMeters`；不传时距离为 0。
  Future<MerchantStoreDetail> getStore(
    String storeId, {
    double? latitude,
    double? longitude,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '$basePath/stores/${Uri.encodeComponent(storeId)}',
      query: <String, String>{
        if (latitude != null && longitude != null) ...<String, String>{
          'latitude': _decimal(latitude),
          'longitude': _decimal(longitude),
        },
      },
      cancellation: cancellation,
    );
    final reader = _reader(response);
    return MerchantStoreDetail.fromJson(reader.requiredObject('detail'));
  }

  /// 门店在售服务（§3.4）。详情接口已带同一份 `services`，这里供单独刷新用。
  Future<List<MerchantService>> listStoreServices(
    String storeId, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '$basePath/stores/${Uri.encodeComponent(storeId)}/services',
      cancellation: cancellation,
    );
    return _reader(response)
        .objectList('services')
        .map(MerchantService.fromJson)
        .toList(growable: false);
  }

  /// 门店服务详情 + 商家配置的图文介绍（§3.15）。
  ///
  /// 服务必须属于该门店且仍在售；未配置图文时 `blocks` 为空数组，不是错误。
  Future<MerchantServiceDetail> getStoreServiceDetail(
    String storeId,
    String serviceId, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '$basePath/stores/${Uri.encodeComponent(storeId)}/services/${Uri.encodeComponent(serviceId)}',
      cancellation: cancellation,
    );
    return MerchantServiceDetail.fromJson(response);
  }

  /// 未来 N 天可约时段（§3.5）。[days] 默认 3、最大 14；[fromDate] 为空时服务端
  /// 按业务时区今天算。
  Future<MerchantSlotsWindow> listStoreSlots(
    String storeId, {
    DateTime? fromDate,
    int days = 3,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '$basePath/stores/${Uri.encodeComponent(storeId)}/slots',
      query: <String, String>{
        if (fromDate != null) 'fromDate': _dateOnly(fromDate),
        'days': '${days.clamp(1, 14)}',
      },
      cancellation: cancellation,
    );
    return MerchantSlotsWindow.fromJson(response);
  }

  /// 门店评价列表（§3.6）。
  Future<MerchantReviewsFeed> listStoreReviews(
    String storeId, {
    int page = 1,
    int pageSize = defaultPageSize,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '$basePath/stores/${Uri.encodeComponent(storeId)}/reviews',
      query: <String, String>{
        'page': '$page',
        'pageSize': '${pageSize.clamp(1, maxPageSize)}',
      },
      cancellation: cancellation,
    );
    return MerchantReviewsFeed.fromJson(response);
  }

  // ------------------------------------------------------- 预约单（契约 §3.7–§3.13）

  /// 提交到店预约（§3.7，2026-11-17 免支付口径）。
  ///
  /// 免费、无金额、无支付渠道：成功即 `resultCode = BOOKING_CONFIRMED`，
  /// `booking.status` 直接是 `PENDING_ACCEPT`，没有任何 `paymentParams`。
  /// [idempotencyKey] 是 UUID v7，**同一个 body 重试必须复用同一个 key**（§2「幂等」）。
  Future<MerchantBookingCreateResult> createBooking({
    required String storeId,
    required String serviceId,
    required String petId,
    required String petName,
    required String petBreed,
    required DateTime appointmentDate,
    required String slotStart,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client
        .postJson('$basePath/bookings', <String, Object?>{
          'storeId': storeId,
          'serviceId': serviceId,
          'petId': petId,
          'petName': petName,
          'petBreed': petBreed,
          'appointmentDate': _dateOnly(appointmentDate),
          'slotStart': slotStart,
          'idempotencyKey': idempotencyKey,
        }, cancellation: cancellation);
    final reader = _reader(response);
    return MerchantBookingCreateResult(
      booking: MerchantBooking.fromJson(reader.requiredObject('booking')),
      resultCode: reader.optionalString('resultCode') ?? '',
    );
  }

  /// 我的预约（§3.8）。[status] 为空 / `ALL` 表示全部。
  Future<MerchantBookingsFeed> listBookings({
    String status = '',
    int page = 1,
    int pageSize = defaultPageSize,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '$basePath/bookings',
      query: <String, String>{
        if (status.trim().isNotEmpty) 'status': status.trim(),
        'page': '$page',
        'pageSize': '${pageSize.clamp(1, maxPageSize)}',
      },
      cancellation: cancellation,
    );
    return MerchantBookingsFeed.fromJson(response);
  }

  /// 预约详情 / 详情轮询（§3.9）。
  Future<MerchantBooking> getBooking(
    String orderNo, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '$basePath/bookings/${Uri.encodeComponent(orderNo)}',
      cancellation: cancellation,
    );
    final reader = _reader(response);
    return MerchantBooking.fromJson(reader.requiredObject('booking'));
  }

  /// 取消预约（§3.10）。`PENDING_ACCEPT` / `WAITING` 可取消。
  Future<MerchantBooking> cancelBooking(
    String orderNo, {
    String reason = '',
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '$basePath/bookings/${Uri.encodeComponent(orderNo)}/cancel',
      <String, Object?>{if (reason.trim().isNotEmpty) 'reason': reason.trim()},
      cancellation: cancellation,
    );
    final reader = _reader(response);
    return MerchantBooking.fromJson(reader.requiredObject('booking'));
  }

  /// 改约（§3.11）。仅 `PENDING_ACCEPT` / `WAITING` 可改；新时段冲突返回
  /// `SLOT_NOT_AVAILABLE` / `SLOT_FULL`。
  Future<MerchantBooking> rescheduleBooking(
    String orderNo, {
    required DateTime appointmentDate,
    required String slotStart,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '$basePath/bookings/${Uri.encodeComponent(orderNo)}/reschedule',
      <String, Object?>{
        'appointmentDate': _dateOnly(appointmentDate),
        'slotStart': slotStart,
        'idempotencyKey': idempotencyKey,
      },
      cancellation: cancellation,
    );
    final reader = _reader(response);
    return MerchantBooking.fromJson(reader.requiredObject('booking'));
  }

  /// 评价（§3.13）。仅 `canReview=true` 可评、一单一评；重复提交返回
  /// `BOOKING_ALREADY_REVIEWED`。
  Future<MerchantBooking> submitBookingReview(
    String orderNo, {
    required int rating,
    List<String> tags = const <String>[],
    String content = '',
    List<String> images = const <String>[],
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '$basePath/bookings/${Uri.encodeComponent(orderNo)}/review',
      <String, Object?>{
        'rating': rating,
        'tags': tags,
        'content': content,
        'images': images,
      },
      cancellation: cancellation,
    );
    final reader = _reader(response);
    return MerchantBooking.fromJson(reader.requiredObject('booking'));
  }

  /// 上传一张评价图片（契约 §3.16，2026-11-09 新增）。
  ///
  /// 与其它上传接口同一套 multipart 口径（`file` / `mimeType` / `idempotencyKey`）。
  /// 返回的 [MerchantReviewImageUpload.imageUrl] 必须**长期可读**，提交评价时原样
  /// 放进 `images`；服务端负责把它和当前用户 / 预约单绑定，并在 /review 时校验归属。
  Future<MerchantReviewImageUpload> uploadReviewImage(
    String orderNo, {
    required List<int> bytes,
    required String mimeType,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postMultipart(
      '$basePath/bookings/${Uri.encodeComponent(orderNo)}/review_images',
      fields: <String, String>{
        'mimeType': mimeType,
        'idempotencyKey': idempotencyKey,
      },
      files: <MultipartFilePart>[
        MultipartFilePart(
          fieldName: 'file',
          fileName: 'review-$idempotencyKey.jpg',
          bytes: bytes,
          contentType: mimeType,
        ),
      ],
      cancellation: cancellation,
      timeout: reviewImageUploadTimeout,
    );
    return MerchantReviewImageUpload.fromJson(response, mimeType);
  }

  // ------------------------------------------------------------------ 内部

  static MerchantStoresPage _storesPage(JsonReader reader) {
    return MerchantStoresPage(
      stores: reader
          .objectList('stores')
          .map(MerchantStore.fromJson)
          .toList(growable: false),
      total: reader.optionalInt64('total')?.toInt() ?? 0,
      page: reader.requiredInt('page'),
      pageSize: reader.requiredInt('pageSize'),
      serverTimeUtc: reader.optionalUnixDateTime('serverTimeUtcMs'),
    );
  }

  /// 所有解析统一走 lenient 口径（uint32 / 个别 double 可能被写成字符串）。
  static JsonReader _reader(Map<String, Object?> source) =>
      JsonReader(source, lenientNumbers: true);

  /// 坐标按 6 位小数下发（约 0.1m 精度），不把 double 的完整尾数塞进 query。
  static String _decimal(double value) => value.toStringAsFixed(6);

  static String _dateOnly(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

/// `POST /bookings` 的结果（契约 §3.7，2026-11-17 免支付口径）：预约单 + 结果码。
///
/// [resultCode] 固定为 `BOOKING_CONFIRMED`：预约已提交并直接进入 `PENDING_ACCEPT`，
/// 没有支付参数、没有支付动作，调用方拿到 booking 直接进详情页即可。
final class MerchantBookingCreateResult {
  const MerchantBookingCreateResult({
    required this.booking,
    required this.resultCode,
  });

  final MerchantBooking booking;

  /// `BOOKING_CONFIRMED`（旧值 `PAYMENT_PENDING` / `PAYMENT_CONFIRMED` 不再产生）。
  final String resultCode;
}
