import '../config/app_config.dart';
import 'merchant_booking_models.dart';
import 'merchant_failure.dart';
import 'merchant_models.dart';

/// 「附近门店 / 到店服务」的文案目录（页面不散写业务文案，AGENTS §27）。
///
/// 与 `CareFlowMessages` 同一口径：中文是主口径，英文给同一句话的简短对应，
/// 避免英文环境整屏中文；数值 / 店名 / 距离由调用方拼进来，目录只给句式。
final class MerchantMessages {
  const MerchantMessages(this.language);

  const MerchantMessages.chinese() : language = AppLanguage.chinese;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  /// 页面里需要按语言分支时读它，不直接比较枚举名。
  bool get isEnglish => _english;

  // ------------------------------------------------------------------ 页面标题

  String get storesTitle => _english ? 'Nearby stores' : '附近门店';
  String get storeTitle => _english ? 'Store' : '门店详情';
  String get timeTitle => _english ? 'Pick a time' : '选择时间';
  String get reviewsTitle => _english ? 'Reviews' : '全部评价';

  // ------------------------------------------------------------------ 定位 / 城市

  String get locationNearby => _english ? 'Nearby' : '附近门店';

  /// 定位行读数：`附近 12 家可约` / `12 nearby`。
  String nearbyCount(int count) => _english ? '$count nearby' : '附近 $count 家可约';

  String get locating => _english ? 'Locating…' : '正在获取位置…';
  String get locationDenied => _english ? 'Location unavailable' : '定位暂时不可用';
  String get useCityInstead => _english ? 'Search by city' : '按城市找店';

  /// 未定位空态里的「去开启」：跳到系统定位服务 / 本 App 权限页。
  ///
  /// 2026-11-17 用户口径（逐字）：「下面是一个去开启的按钮，点击后到对应的应用权限页面」。
  String get openLocationSettings => _english ? 'Open settings' : '去开启';
  String get citySheetTitle => _english ? 'Which city?' : '在哪个城市？';
  String get cityFieldLabel => _english ? 'City name' : '城市名';
  String get cityFieldHint => _english ? 'e.g. Nanjing' : '例如：南京';
  String get cityConfirm => _english ? 'Search' : '查找';
  String get cancel => _english ? 'Cancel' : '取消';
  String get retry => _english ? 'Retry' : '重试';

  /// 按城市展示时的来源说明：距离不可用（服务端 `distanceMeters` 为 `"0"`）。
  String get cityModeHint => _english
      ? 'Distances need location; showing stores in this city.'
      : '未开启定位，按城市展示，不显示距离。';

  // ------------------------------------------------------------------ 类目 / 标签 / 排序

  String get allCategories => _english ? 'All' : '全部';
  String get allStoreTags => _english ? 'All tags' : '全部标签';

  /// 筛选条两枚下拉触发的弹层标题。
  String get filterSortTitle => _english ? 'Sort by' : '排序方式';
  String get filterTagTitle => _english ? 'Store tags' : '门店标签';

  String sortLabel(MerchantSort sort) => switch (sort) {
    MerchantSort.distance => _english ? 'Nearest' : '离我最近',
    MerchantSort.rating => _english ? 'Top rated' : '评分优先',
  };

  // ------------------------------------------------------------------ 门店卡

  String reviewCount(int count) => _english ? '$count reviews' : '$count 条评价';

  String get openNow => _english ? 'Open' : '营业中';
  String get closedNow => _english ? 'Resting' : '休息中';

  /// 暂停营业（`SUSPENDED`）：不可下单，不能和「休息中」共用一句。
  String get suspendedNow => _english ? 'Paused' : '暂停营业';

  /// 已关闭（`CLOSED`）：门店下线，不可下单。
  String get closedShop => _english ? 'Closed' : '已关闭';

  /// 营业胶囊文案：一档一文案（§3.2 四态）。
  String openStatusLabel(MerchantOpenStatus status) => switch (status) {
    MerchantOpenStatus.online => openNow,
    MerchantOpenStatus.offline => closedNow,
    MerchantOpenStatus.suspended => suspendedNow,
    MerchantOpenStatus.closed => closedShop,
    MerchantOpenStatus.unknown => '',
  };

  // ------------------------------------------------------------------ 列表状态

  /// `STORE_NOT_FOUND` / `BOOKING_NOT_FOUND` 的返回动作（契约 §2）。
  String get backToStores => _english ? 'Back to stores' : '返回门店列表';

  String get emptyStores =>
      _english ? 'No stores to book nearby yet' : '附近还没有可预约的门店';
  String get emptyStoresHint => _english
      ? 'Try a wider city search, or come back later.'
      : '换一个城市看看，或稍后再来。';
  String get emptyStoresWithTagHint => _english
      ? 'Try another tag, or clear the tag filter.'
      : '换一个标签看看，或清除标签筛选。';

  /// 附近门店整页空态的那句结论（毛小球下方）。
  ///
  /// 2026-11-10 用户口径（逐字）：「附近门店，如果没有店铺不要显示内容以及不在了，
  /// 而是整个附近门店下面的部分都是空白，有个毛小球的形象，和一个暂无合作门店的
  /// 提示文案」——不再用 [emptyStores] / [emptyStoresHint] 那两行文字，改用这一句。
  String get emptyPartnerStores =>
      _english ? 'No partner stores yet' : '暂无合作门店';
  String get storesFailed => _english ? 'Stores are unavailable' : '门店暂时打不开';
  String get loadFailedHint =>
      _english ? 'Check your connection and try again.' : '检查一下网络，再试一次。';
  String get loadMore => _english ? 'Load more' : '加载更多';
  String get loadMoreFailed => _english ? 'Could not load more' : '加载更多失败';

  // ------------------------------------------------------------------ 门店详情

  String get announcementTitle => _english ? 'Notice' : '门店公告';

  /// 门店头像的无障碍标签（头像图本身不带文字）。
  String get storeAvatarLabel => _english ? 'Store avatar' : '门店头像';

  /// 门店宣传相册区块标题。
  String get storeAlbumTitle => _english ? 'Photos' : '门店相册';

  /// 相册第 [index] 张（从 1 开始）的无障碍标签。
  String storeAlbumPhotoLabel(int index) =>
      _english ? 'Photo $index of the store' : '门店相册第 $index 张';

  String get servicesTitle => _english ? 'Services' : '服务套餐';
  String get servicesHint => _english ? 'Upgrade in store' : '到店可升级';

  /// 门店没有上架服务时的空态（不画一张空白服务卡）。
  String get servicesEmpty =>
      _english ? 'No services available yet' : '门店暂未上架服务';

  /// 门店资料里的营业时间标签。
  String get businessHoursLabel => _english ? 'Hours' : '营业时间';

  /// 门店详情信息卡上的距离读数：`距你 859m`；[distance] 已格式化。
  String distanceAway(String distance) =>
      _english ? '$distance away' : '距你 $distance';

  /// 门店详情两个快捷动作：导航 / 电话（参考门店页的地址行动作）。
  String get navigate => _english ? 'Directions' : '导航';
  String get callShort => _english ? 'Call' : '电话';

  /// 导航弹层标题与两条失败文案；与运动健康 / 线下门店共用同一套交互。
  String get navigateSheetTitle => _english ? 'Choose a map app' : '选择导航地图';
  String get navigateAppUnavailable =>
      _english ? 'No map app available' : '未检测到可用的地图 App';
  String get navigateFailed =>
      _english ? 'Could not open the map. Try again later' : '打开地图失败，请稍后重试';

  String durationMinutes(int minutes) =>
      _english ? '~$minutes min' : '约 $minutes 分钟';
  String soldCount(int count) => _english ? '$count sold' : '已售 $count';

  /// 封面左下角的服务方式胶囊。
  String get storeServiceBadge => _english ? 'In-store service' : '到店服务';

  /// 门店套餐页底栏小标：`已选套餐`。
  String get selectedServiceLabel => _english ? 'Selected' : '已选套餐';

  /// 门店套餐页底栏主按钮：`选时间`。
  String get chooseTimeCta => _english ? 'Pick a time' : '选时间';

  /// 服务说明卡里的加粗前缀：`服务包含：`。
  String get packageIncludesLead => _english ? 'Includes: ' : '服务包含：';

  /// 服务说明卡的正文（前缀之后的那段）。
  String packageIncludesBody(String description) => _english
      ? '$description. The store will confirm any change before service.'
      : '$description。到店后如服务内容有调整，门店会先说明并确认。';

  /// 门店页脚注：只写真实链路（预约 → 商家接单 → 到店），不提退款口径。
  String get packagesFootnote => _english
      ? 'Free reschedule up to 2 hours before service.'
      : '预约成功后可在服务前 2 小时免费改约。';

  /// 服务说明的兜底：服务端 `description` 为空时只写一句「暂无说明」。
  String get serviceNoDescription => _english ? 'No description yet' : '暂无服务说明';

  // ------------------------------------------------------------------ 服务详情

  String get serviceDetailTitle => _english ? 'Service details' : '服务详情';

  /// 服务卡右下角入口：点整张卡片进详情页。
  String get serviceDetailLink => _english ? 'Details' : '查看详情';

  String get serviceInfoTitle => _english ? 'Service info' : '服务信息';
  String get serviceDescriptionTitle => _english ? 'Description' : '服务说明';

  /// 商家配置的图文介绍区块（契约 §3.15）。
  String get serviceDetailSection => _english ? 'Details' : '图文介绍';

  /// 商家未配置图文时的空态。
  String get serviceDetailEmpty =>
      _english ? 'The merchant hasn’t added details yet.' : '商家暂未提供图文介绍';

  /// 图文介绍加载失败：只影响这一块，服务信息仍可读。
  String get serviceDetailLoadFailed =>
      _english ? 'Couldn’t load the details.' : '图文介绍加载失败';

  String get serviceNoticeTitle => _english ? 'Before you book' : '预约须知';
  String get serviceStoreTitle => _english ? 'Store' : '适用门店';
  String get otherServicesTitle => _english ? 'More from this store' : '本店其他服务';

  String get serviceModeLabel => _english ? 'Type' : '服务方式';
  String get serviceModeValue => _english ? 'In store' : '到店服务';
  String get serviceDurationLabel => _english ? 'Duration' : '服务时长';
  String get serviceCategoryLabel => _english ? 'Category' : '服务类目';
  String get serviceStoreLabel => _english ? 'Store' : '适用门店';
  String get serviceHoursLabel => _english ? 'Hours' : '营业时间';
  String get serviceSaleCountLabel => _english ? 'Sold' : '已售';

  /// 好评率：4 / 5 星占全部可见评价的比例（0 条评价时不展示）。
  String positiveRate(int percent) =>
      _english ? '$percent% positive' : '好评率 $percent%';

  /// 预约须知：只陈述客户端真实链路（提交预约 → 商家接单 → 到店服务），
  /// 不写服务端未承诺的「随时退 / 过期退」等口径。
  List<String> get bookingNoticeItems => _english
      ? const <String>[
          'Submit a booking for a time slot; the store then accepts it.',
          'Each booking covers one pet. Please arrive within your time slot.',
          'Show your booking at the store. Cancel or reschedule from the '
              'booking page before the appointment.',
        ]
      : const <String>[
          '选好可约时段并提交预约后，等待商家接单。',
          '每张预约单对应 1 只宠物，请按预约时段到店。',
          '到店出示预约单；取消或改约请在预约单页操作。',
        ];

  String get reviewsSectionTitle => _english ? 'Reviews' : '用户评价';
  String get seeAllReviews => _english ? 'All reviews' : '全部评价';
  String get noReviews => _english ? 'No reviews yet' : '还没有评价';

  /// 空店展示分（`displayRating` 默认 5.0）下方的说明（契约 §1.1）。
  String get defaultRatingHint => _english ? 'No reviews yet' : '暂无评价';
  String get reviewNoContent => _english ? 'No comment' : '此用户没有填写评价';
  String get merchantReplyLabel => _english ? 'Store reply' : '商家回复';

  /// 商家回复时间前缀：`回复于 2026-11-04`。
  String get repliedAtLabel => _english ? 'Replied on' : '回复于';

  /// 评分分布条左侧星级：`5 星`。
  String starLabel(int star) => _english ? '$star star' : '$star 星';

  String get slotsTitle => _english ? 'Available times' : '可约时段';
  String get slotsEmpty =>
      _english ? 'No open slots in the next few days' : '这几天都约满了';
  String get slotFull => _english ? 'Full' : '约满';
  String slotRemaining(int remaining) =>
      _english ? '$remaining left' : '余 $remaining';

  String get bookingCta => _english ? 'Book now' : '去预约';

  // ------------------------------------------------------------------ 选择时间

  /// 日期格第一行：今天 / 明天 / 后天（超出三天时回落到星期）。
  String get dayToday => _english ? 'Today' : '今天';
  String get dayTomorrow => _english ? 'Tomorrow' : '明天';
  String get dayAfterTomorrow => _english ? 'Day after' : '后天';

  /// 小节行：`选个到店时间` / `门店实时余位`。
  String get timeSectionTitle => _english ? 'When to come' : '选个到店时间';
  String get timeSectionHint => _english ? 'Live availability' : '门店实时余位';

  /// 预约信息卡四行。
  String get bookingFor => _english ? 'For' : '为谁预约';
  String get bookingStore => _english ? 'Store' : '门店';
  String get bookingAddress => _english ? 'Address' : '地址';
  String get bookingTime => _english ? 'Time' : '到店时间';

  /// 选择时间页底栏主按钮：`提交预约`（免费到店请求，没有支付步骤）。
  String get submitBooking => _english ? 'Submit booking' : '提交预约';

  /// 提交预约的兜底失败文案（按 `MerchantFailureKind` 的专用文案优先）。
  String get submitFailed =>
      _english ? 'The booking was not submitted. Try again.' : '预约没提交成功，再试一次。';

  /// 当日没有可约时段。
  String get dayFull => _english ? 'This day is full' : '这一天约满了';
  String get dayFullHint => _english ? 'Try another date' : '换个日期看看';

  /// 休息中的门店不可下单（服务端 CreateBooking 会返回 STORE_UNAVAILABLE）。
  String get storeClosedNow => _english
      ? 'This store is closed for now. Try again when it opens.'
      : '门店休息中，暂不可预约。';
  String get selectPetLabel => _english ? 'Pet' : '宠物';
  String get changePet => _english ? 'Change' : '更换';
  String get pickPetTitle => _english ? 'Which pet?' : '给哪只宠物预约？';
  String get petLockedAfterOrder => _english
      ? 'The booking already exists. Cancel it before changing the pet.'
      : '订单已创建，换宠物请先取消这张预约单。';
  String get callStore => _english ? 'Call store' : '联系门店';
  String get callStoreFailed =>
      _english ? 'Could not open the dialer.' : '暂时无法拉起拨号。';

  /// `PENDING_RESCHEDULE` 的提示：商家拒绝原因 + 「可以用这张单重新选时段」。
  String rejectRescheduleInfo(String reason) {
    final why = reason.trim().isEmpty
        ? (_english ? 'The store declined this booking.' : '商家这次接不了这个时段。')
        : (_english ? 'The store declined: $reason' : '商家拒绝原因：$reason');
    return _english
        ? '$why Pick another time with this booking.'
        : '$why 可以用这张预约单重新选个时段。';
  }

  /// `PENDING_RESCHEDULE` + `rejectReasonCode=ACCEPT_TIMEOUT` 的提示。
  ///
  /// 超时不自动关单，所以不能复用 [rejectRescheduleInfo] 里的拒绝口吻。
  String get acceptTimeoutInfo => _english
      ? 'The store did not accept in time. Rebook with this booking and the store will contact you.'
      : '商家超时未接单，请用这张预约单重新预约，商家也会联系你。';

  /// 还没选服务时底栏的占位：`请先选择服务`。
  String get selectServiceHint => _english ? 'Pick a service first' : '请先选择服务';

  /// 本阶段（只读链路）下单还没接，按钮禁用时就地说明，不留死路。
  String get bookingComingSoon =>
      _english ? 'Booking opens in the next release.' : '预约下单正在接入，下个版本开放。';

  // ------------------------------------------------------------------ 日期 / 星期

  /// 周一 … 周日（服务端 `weekday` 1..7）。
  String weekday(int weekday) {
    const zh = <String>['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    const en = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final index = weekday - 1;
    if (index < 0 || index > 6) return '';
    return _english ? en[index] : zh[index];
  }

  /// `11 月 5 日` / `Nov 5`。
  String dateLabel(DateTime day) {
    if (_english) {
      const months = <String>[
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      return '${months[day.month - 1]} ${day.day}';
    }
    return '${day.month} 月 ${day.day} 日';
  }

  /// `11/5`（时段条的日期小字）。
  String shortDate(DateTime day) => '${day.month}/${day.day}';

  /// 评价时间：`2026-11-04`。
  String reviewDate(DateTime day) =>
      '${day.year}-${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  // ------------------------------------------------------------ 提交预约 / 字段

  /// 提交中（按钮 loading 文案）。
  String get submittingLabel => _english ? 'Submitting…' : '提交中…';

  String get storeFieldLabel => _english ? 'Store' : '门店';
  String get timeFieldLabel => _english ? 'Time' : '到店时间';
  String get petFieldLabel => _english ? 'Pet' : '宠物';
  String get addressFieldLabel => _english ? 'Address' : '地址';
  String get phoneFieldLabel => _english ? 'Phone' : '电话';
  String get durationFieldLabel => _english ? 'Duration' : '时长';

  /// 没有宠物档案时不能提交预约（契约 §3.7：`petId` 必填）。
  String get needPetFirst =>
      _english ? 'Add a pet before booking' : '先添加一只宠物再来预约';

  // ------------------------------------------------------------------ 预约单

  String get bookingTitle => _english ? 'Booking' : '预约详情';
  String get bookingsTitle => _english ? 'My bookings' : '我的预约';

  /// 列表小节标题（页面标题已经是「我的预约」，这里不重复一遍）。
  String get bookingsSectionTitle => _english ? 'Bookings' : '预约记录';
  String get orderNoLabel => _english ? 'Order no.' : '订单编号';
  String get copyOrderNo => _english ? 'Copy' : '复制';
  String get orderNoCopied => _english ? 'Copied' : '订单号已复制';

  /// 预约单详情的小节标题（参考「订单详情」版式：凭证 / 使用须知 / 订单信息）。
  String get noticeSectionTitle => _english ? 'Before you arrive' : '使用须知';
  String get orderInfoSectionTitle => _english ? 'Order info' : '订单信息';
  String get createdAtLabel => _english ? 'Placed at' : '下单时间';

  /// 完成时刻（`completedAtMs` = `merchant_order.completed_at`）。
  String get completedAtLabel => _english ? 'Completed at' : '完成时间';
  String get cancelledAtLabel => _english ? 'Cancelled at' : '取消时间';

  /// 订单时间：`2026-11-05 14:35`（本地时区）。
  String dateTimeLabel(DateTime time) {
    final local = time.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  String get filterAll => _english ? 'All' : '全部';
  String bookingCount(int count) =>
      _english ? '$count bookings' : '共 $count 个预约';

  String get bookingsEmpty => _english ? 'No bookings yet' : '还没有预约';
  String get bookingsEmptyHint => _english
      ? 'Pick a nearby store and book a visit; it shows up here.'
      : '在附近门店选一项服务并完成预约后，会在这里看到。';

  /// 「我的预约」毛小球空态的那句结论。
  ///
  /// 2026-11-10 用户口径（逐字）：「我的预约里面也是，不要显示内容已经不在了的提示，
  /// 也要有毛小球形象和暂无预约的文案」——空列表与 `notFound` 都改用它，不再显示
  /// [bookingsEmpty] / [bookingsEmptyHint] 那两行文字，也不再显示「内容已经不在了。」。
  String get bookingsNone => _english ? 'No bookings yet' : '暂无预约';
  String get bookingsFailed =>
      _english ? 'Bookings are unavailable' : '预约暂时打不开';

  /// 状态文案（唯一出处）。
  ///
  /// `PENDING_PAYMENT` / `PENDING_VERIFY` / `REFUNDED` 是**历史值**（支付 / 核销 / 退款
  /// 下线前的存量单，2026-11-17）：按「历史待支付订单 / 历史订单 / 已结束」中性展示，
  /// 既不能显示成「待支付 / 待核销」诱导用户去付款或出码，也不能落到「状态未知」。
  String statusLabel(MerchantBookingStatus status) => switch (status) {
    MerchantBookingStatus.pendingPayment =>
      _english ? 'Past unpaid booking' : '历史待支付订单',
    MerchantBookingStatus.pendingAccept =>
      _english ? 'Awaiting store' : '待商家接单',
    MerchantBookingStatus.pendingReschedule =>
      _english ? 'Needs reschedule' : '待改约',
    MerchantBookingStatus.waiting => _english ? 'Upcoming' : '待服务',
    MerchantBookingStatus.serving => _english ? 'In service' : '服务中',
    MerchantBookingStatus.pendingVerify => _english ? 'Past booking' : '历史订单',
    MerchantBookingStatus.done => _english ? 'Completed' : '已完成',
    MerchantBookingStatus.noShow => _english ? 'No show' : '未到店',
    MerchantBookingStatus.cancelled => _english ? 'Cancelled' : '已取消',
    MerchantBookingStatus.refunded => _english ? 'Ended' : '已结束',
    MerchantBookingStatus.unknown => _english ? 'Unknown' : '状态未知',
  };

  /// 卡片 / 详情的**主状态**文案：只读服务端状态与原因码（绝不按时间推导）。
  ///
  /// 两个细分：
  /// - `CANCELLED` + `cancelReasonCode=PAY_TIMEOUT` → 「已过期」；
  /// - `PENDING_RESCHEDULE` + `rejectReasonCode=ACCEPT_TIMEOUT` → 「商家超时未接单」。
  /// 其余仍由 [statusLabel] 决定。
  String bookingStatusLabel(MerchantBooking booking) {
    if (booking.isAcceptTimedOut) {
      return _english ? 'Store timed out' : '商家超时未接单';
    }
    if (booking.isPaymentTimedOut) {
      return _english ? 'Expired' : '已过期';
    }
    return statusLabel(booking.status);
  }

  /// 预约详情的状态提示；「商家超时未接单」单独一句，不再出现自动退款暗示。
  String bookingStatusHint(MerchantBooking booking) {
    if (booking.isAcceptTimedOut) {
      return _english
          ? 'The store did not accept in time. Rebook below or contact the store.'
          : '商家没有在时限内接单，可以重新预约或联系门店。';
    }
    return statusHint(booking.status);
  }

  String statusHint(MerchantBookingStatus status) => switch (status) {
    MerchantBookingStatus.pendingPayment =>
      _english
          ? 'This is a past booking from before payment was retired. It needs no action.'
          : '这是支付下线前留下的历史订单，无需再处理。',
    MerchantBookingStatus.pendingAccept =>
      _english
          ? 'Waiting for the store to accept your booking.'
          : '已提交预约，等待商家接单',
    MerchantBookingStatus.pendingReschedule =>
      _english
          ? 'The store declined this time. Pick another time with this booking.'
          : '商家这次接不了：可以用这张预约单重新选个时段。',
    MerchantBookingStatus.waiting =>
      _english ? 'Your booking is accepted. See you soon.' : '商家已接单，请按时到店。',
    MerchantBookingStatus.serving =>
      _english ? 'Enjoy the service.' : '服务进行中，注意照看宠物。',
    MerchantBookingStatus.pendingVerify =>
      _english
          ? 'This is a past booking. It needs no action.'
          : '这是一张历史订单，无需再处理。',
    MerchantBookingStatus.done =>
      _english ? 'Thanks for coming.' : '服务已完成，欢迎评价。',
    MerchantBookingStatus.noShow =>
      _english ? 'You did not make it this time.' : '这次没有到店，可以重新预约。',
    MerchantBookingStatus.cancelled =>
      _english ? 'This booking was cancelled.' : '这张预约单已取消。',
    MerchantBookingStatus.refunded =>
      _english ? 'This booking has ended.' : '这张预约单已结束。',
    MerchantBookingStatus.unknown => '',
  };

  /// 已评价的 `DONE` 单：可评入口已经收掉，状态提示改成「已评价」，
  /// 不再说「欢迎评价」（契约 §1.3：用 `reviewRating` / `reviewedAtMs` 显示已评价）。
  String get reviewedHint =>
      _english ? 'You reviewed this visit.' : '已评价，感谢你的反馈。';

  /// `DONE` 但 `canReview=false`（例如已评价 / 已结束）时的提示：
  /// **不能出现「去评价」的暗示**——能不能评价只由服务端 `canReview` 决定。
  String get doneNoReviewHint => _english ? 'Service completed.' : '服务已完成。';

  /// 预约时间：`11 月 5 日 10:00`（日期解析不出来时退回服务端原始串）。
  String appointmentLabel(String date, String slotStart) {
    final day = merchantParseDate(date);
    final dateText = day == null ? date : dateLabel(day);
    if (slotStart.trim().isEmpty) return dateText;
    return '$dateText $slotStart';
  }

  String durationLabel(int minutes) =>
      _english ? '$minutes min' : '$minutes 分钟';

  /// 预约时间行的左侧标签；与地址 / 电话 / 宠物行共用「左标签右读数」版式。
  String get appointmentFieldLabel => _english ? 'Appointment time' : '预约时间';

  // ------------------------------------------------------------------ 预约动作

  String get cancelBooking => _english ? 'Cancel' : '取消预约';
  String get cancelConfirmTitle =>
      _english ? 'Cancel this booking?' : '确定取消这张预约单？';
  String get cancelConfirmBody =>
      _english ? 'The slot is released right away.' : '取消后时段会立即释放。';
  String get cancelReasonLabel => _english ? 'Reason (optional)' : '取消原因（可选）';
  String get keepBooking => _english ? 'Keep it' : '先不取消';
  String get confirmCancel => _english ? 'Cancel booking' : '确认取消';
  String get cancelSucceeded => _english ? 'Booking cancelled' : '预约已取消';

  String get rescheduleBooking => _english ? 'Change time' : '改约';
  String get rescheduleTitle => _english ? 'Pick another time' : '换个时间';
  String get confirmReschedule => _english ? 'Confirm' : '确认改约';
  String get rescheduleSucceeded => _english ? 'Time updated' : '改约成功';

  /// 「商家超时未接单」后主按钮：沿用原预约单重新预约。
  String get rebookTimedOutBooking => _english ? 'Book again' : '重新预约';
  String get rebookTimedOutSucceeded => _english ? 'Rebooked' : '已重新预约';

  String get reviewBooking => _english ? 'Write a review' : '去评价';
  String get rebookBooking => _english ? 'Book again' : '再次预约';

  // ------------------------------------------------------------------ 评价

  String get reviewTitle => _english ? 'Rate this visit' : '评价这次服务';
  String get reviewServiceFallback => _english ? 'In-store service' : '到店服务';
  String get reviewRatingLabel => _english ? 'Overall rating' : '总体评分';

  /// 订单摘要卡右上角的状态胶囊：评价只在 `canReview=true`（`DONE` 且未评价）时开放。
  String get reviewOrderDone => _english ? 'Completed' : '服务已完成';

  /// 星数 → 口语化结论（历史文案，保留给「总体评分」的其它展示位）。
  String reviewRatingText(int rating) => switch (rating) {
    1 => _english ? 'Very poor' : '很不满意',
    2 => _english ? 'Poor' : '不满意',
    3 => _english ? 'Fair' : '一般',
    4 => _english ? 'Good' : '满意',
    _ => _english ? 'Excellent' : '非常满意',
  };

  /// 五颗星下方各带的一档短词（参考美团 / 点评 / 抖音的评价页：
  /// 很差 / 较差 / 一般 / 满意 / 超赞）。英文只取一个单词，窄屏下不会把星列撑破。
  String reviewStarLabel(int star) => switch (star) {
    1 => _english ? 'Awful' : '很差',
    2 => _english ? 'Poor' : '较差',
    3 => _english ? 'Fair' : '一般',
    4 => _english ? 'Good' : '满意',
    _ => _english ? 'Great' : '超赞',
  };

  /// 星级按钮的无障碍语义（把星下的短词一起读出来）。
  String reviewStarSemantic(int star) => _english
      ? 'Rate $star stars, ${reviewStarLabel(star)}'
      : '选择 $star 星，${reviewStarLabel(star)}';

  /// 印象标签区的小标题（参考图里的「选择总体印象」）。
  String get reviewTagsLabel => _english ? 'Overall impression' : '选择总体印象';
  String get reviewTagsHint => _english ? 'Select all' : '可多选';

  /// 印象标签区右侧的总数（参考图「共7个总体印象」）。
  String reviewTagsCount(int count) =>
      _english ? '$count impressions' : '共 $count 个总体印象';

  /// 大输入框里的多问引导语（参考图里那段「亲，……快来分享一下吧～」）。
  String get reviewContentHint => _english
      ? 'How was the service and the store? How is your pet doing now? Share it with other pet parents…'
      : '服务手法怎么样？门店环境还满意吗？宠物回家后状态如何？快来分享一下吧～';
  String get reviewContentOptional => _english ? '(optional)' : '（选填）';

  /// 表单底部的去向 / 隐私说明：评价按脱敏昵称展示在门店评价页
  /// （服务端 `customerName` 只保留首字 + `**`，所以这里不做「匿名」开关的暗示）。
  String get reviewContentGuide => _english
      ? 'Shown on the store page with your name masked.'
      : '评价会以脱敏昵称展示在门店页，帮助更多宠物家长';

  // 评价图片（2026-11-09）：3 列缩略图网格 + 最后一格「添加图片」。
  String get reviewAddImage => _english ? 'Add photo' : '添加图片';
  String get reviewImageUploading =>
      _english ? 'Photos are still uploading.' : '图片还在上传，稍等一下';
  String get reviewImageUploadFailed => _english
      ? 'Some photos failed. Tap to retry or remove them.'
      : '有图片没上传成功，点图片重试或删除';
  String get reviewImageRetry => _english ? 'Retry' : '重试';
  String get reviewImageRemove => _english ? 'Remove photo' : '删除图片';
  String get reviewImagePreview => _english ? 'View photo' : '查看大图';
  String get reviewImagePickFailed =>
      _english ? 'Could not open photos. Try again.' : '选图失败，再试一次';

  String get submitReview => _english ? 'Post' : '发布';
  String get reviewSucceeded => _english ? 'Thanks for the review' : '评价已提交，谢谢';
  String get reviewFailed =>
      _english ? 'Could not submit the review' : '评价没提交成功，再试一次';
  String get reviewAlreadyDone =>
      _english ? 'This booking is already reviewed' : '这张预约单已经评价过了';

  /// `REVIEW_IMAGE_INVALID`：当前 C 端 UI 不开放图片，出现即按「请求非法」提示。
  String get reviewImageInvalid =>
      _english ? 'That image address is not valid.' : '图片地址无效，请重新选择。';

  /// 评价标签候选（点选，多条）。
  List<String> get reviewTagOptions => _english
      ? const <String>[
          'Skilled staff',
          'Clean space',
          'Gentle with pets',
          'Good value',
          'Easy to find',
        ]
      : const <String>['手法专业', '环境干净', '对宠物耐心', '价格实惠', '位置好找'];

  // ------------------------------------------------------------------ 失败文案

  /// 失败分类 → 用户可见文案。
  ///
  /// [MerchantFailureKind.cancelled] / [MerchantFailureKind.unauthenticated] 返回
  /// 空串：前者页面静默丢弃，后者由全局会话链路统一弹一次（AGENTS §17、§38），
  /// 页面不能再补一句。
  String failureText(MerchantFailureKind kind) => switch (kind) {
    MerchantFailureKind.cancelled || MerchantFailureKind.unauthenticated => '',
    MerchantFailureKind.network =>
      _english ? 'Connection looks unstable. Try again.' : '网络不太稳定，再试一次。',
    MerchantFailureKind.storeNotFound =>
      _english ? 'This store is no longer available.' : '这家门店已经下线了。',
    MerchantFailureKind.storeUnavailable =>
      _english ? 'This store has paused bookings.' : '门店暂停营业，暂时不能预约。',
    MerchantFailureKind.serviceUnavailable =>
      _english
          ? 'A service was removed. Refresh for the latest.'
          : '有服务已下架，刷新看看最新服务。',
    MerchantFailureKind.slotUnavailable =>
      _english ? 'That time was just taken. Pick another.' : '这个时段刚被约满，换一个时段吧。',
    MerchantFailureKind.notFound =>
      _english ? 'It is no longer here.' : '内容已经不在了。',
    MerchantFailureKind.conflict =>
      _english ? 'Something changed. Refresh and try again.' : '状态有变化，刷新后再试。',
    MerchantFailureKind.alreadyReviewed =>
      _english ? 'This booking is already reviewed.' : '这张预约单已经评价过了。',
    MerchantFailureKind.petUnavailable =>
      _english
          ? 'This pet is not available. Pick another pet.'
          : '这只宠物不可用，换一只宠物再试。',
    MerchantFailureKind.requestPending =>
      _english
          ? 'This request is still processing. Refresh in a moment.'
          : '上一次提交还在处理中，稍等一下再刷新。',
    MerchantFailureKind.invalidRequest =>
      _english
          ? 'That input is not valid. Check it and try again.'
          : '填写的内容不符合要求，检查后再试。',
    // 价格体系已下线（2026-11-17）：服务端不会再返回 `PAYMENT_AMOUNT_MISMATCH`，
    // 这一档只为保持枚举穷尽而保留，按「状态变化」口径提示。
    MerchantFailureKind.amountMismatch =>
      _english ? 'Something changed. Refresh and try again.' : '状态有变化，刷新后再试。',
    MerchantFailureKind.unimplemented =>
      _english
          ? 'Not available yet. Please try again later.'
          : '这个功能还在接入中，稍后再试。',
    MerchantFailureKind.server =>
      _english ? 'Service is unavailable. Try again later.' : '服务暂时不可用，稍后再试。',
  };
}
