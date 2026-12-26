import '../network/json_reader.dart';

/// C 端「附近门店 / 到店服务」（`/furball_home/merchants/*`）的领域模型。
///
/// 契约见服务端 `docs/merchant_rpc_app_integration_prompt.md`（本文的 §x.y 都指它）。
/// 三条口径贯穿全文件：
/// - **int64 在 JSON 里是字符串**（`distanceMeters` / `*Ms` / `total` /
///   `reviewCount` / `soldCount`…），统一用 [JsonReader] 的 `*Int64` 解析；
/// - **uint32 / double 是数字**（`categoryCode` / `rating` / `latitude` / `page`）；
/// - **本域 2026-11-17 起没有价格体系**：预约是免费到店请求，模型里不再有
///   `priceCents` / `minPriceCents` 一类字段，页面也不展示任何金额。
///
/// 解析器一律 `lenientNumbers: true`：服务端 `jsonpb` 偶尔把 uint32 写成字符串，
/// 这是历史既有口径（与旧护理门店模型同一处理），不影响 int64 的强校验。

/// 营业状态（§3.2）。**由服务端计算，客户端不推导**（§8「不要在前端推导」）。
///
/// 列表只会出现 [online] / [offline]；[suspended] / [closed] 的门店不会进列表，
/// 但门店详情可能因「刚好暂停」返回 [STORE_UNAVAILABLE]，所以枚举保留全量。
/// [unknown] 只服务「服务端加了新状态值」这一种情况：页面按「状态未知」不显示
/// 营业胶囊，而不是猜成休息中。
enum MerchantOpenStatus {
  online('ONLINE'),
  offline('OFFLINE'),
  suspended('SUSPENDED'),
  closed('CLOSED'),
  unknown('');

  const MerchantOpenStatus(this.wireName);

  /// 服务端机器码；未知状态为空串。
  final String wireName;

  static MerchantOpenStatus fromWire(Object? value) => switch (value) {
    'ONLINE' => online,
    'OFFLINE' => offline,
    'SUSPENDED' => suspended,
    'CLOSED' => closed,
    _ => unknown,
  };

  /// 是否营业中（列表 / 详情上的绿色胶囊）。
  bool get isOnline => this == online;

  /// 是否可以提交预约。
  ///
  /// 服务端 `CreateBooking` 在 `business_open=false` 时返回 `STORE_UNAVAILABLE`，
  /// 所以 `OFFLINE`（商家手动打烊 / 暂停接单）必须和 `unknown` 一样置灰，不能再
  /// 让用户选完时段才在提交那一步失败。
  bool get acceptsBooking => this == online;
}

/// 附近门店列表排序（§3.2 `sort`）。`PRICE` 已随价格体系下线（2026-11-17）。
enum MerchantSort {
  distance('DISTANCE'),
  rating('RATING');

  const MerchantSort(this.wireName);

  final String wireName;
}

/// 类目字典项（§3.1）。**code 由服务端下发，客户端不硬编码 1..7**。
final class MerchantCategory {
  const MerchantCategory({
    required this.code,
    required this.name,
    required this.iconUrl,
    required this.sortOrder,
  });

  final int code;
  final String name;
  final String iconUrl;
  final int sortOrder;

  static MerchantCategory fromJson(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    return MerchantCategory(
      code: reader.requiredInt('code'),
      name: reader.requiredString('name'),
      iconUrl: reader.optionalString('iconUrl') ?? '',
      sortOrder: reader.requiredInt('sortOrder'),
    );
  }
}

/// `GET /categories` 响应（§3.1）。
final class MerchantCategoryCatalog {
  MerchantCategoryCatalog({
    required List<MerchantCategory> categories,
    required this.serverTimeUtc,
  }) : categories = List<MerchantCategory>.unmodifiable(categories);

  final List<MerchantCategory> categories;

  /// 服务端时间（UTC）。列表页不用它做任何推导，只透传给排障日志。
  final DateTime? serverTimeUtc;

  /// 按 `sortOrder` 升序的展示顺序（服务端已排好，这里只防御性再排一次）。
  List<MerchantCategory> get sorted {
    final list = List<MerchantCategory>.of(categories)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return List<MerchantCategory>.unmodifiable(list);
  }
}

/// 附近门店卡（§3.2）。
///
/// 字段与契约一一对应；`packages` 那套旧概念（`care_store`）在这里没有对应物，
/// 新链路是「服务即项目」（设计 §9.4），门店卡只给门店资料与可约服务名。
final class MerchantStore {
  const MerchantStore({
    required this.storeId,
    required this.storeCode,
    required this.name,
    required this.shortName,
    required this.category,
    required this.city,
    required this.address,
    required this.phone,
    required this.latitude,
    required this.longitude,
    required this.coverUrl,
    this.avatarUrl = '',
    this.albumUrls = const <String>[],
    this.storeTags = const <String>[],
    required this.tags,
    required this.rating,
    required this.reviewCount,
    required this.businessHours,
    required this.openStatus,
    required this.distanceMeters,
    required this.serviceNames,
  });

  /// 商家系统的门店 ID（`st_xxx`），**不是**旧 `care_store` 的 UUID（§1）。
  final String storeId;
  final String storeCode;
  final String name;
  final String shortName;

  /// 服务端下发的门店类目文案（如「洗护」），与 `categoryCode` 字典不是一回事。
  final String category;
  final String city;
  final String address;
  final String phone;
  final double latitude;
  final double longitude;

  /// 入驻门头照（`merchant_store.storefront_url`）；商家在「门店设置」里换的封面
  /// **不会**写到这里（那是 [avatarUrl]），所以为空不代表门店没图。
  final String coverUrl;

  /// 门店头像绝对地址（`StoreSummary.avatar_url`，商家端「门店设置」上传）；
  /// 未设置 / 素材失效时为空串，客户端按「没有图」处理。
  final String avatarUrl;

  /// 宣传相册绝对地址（`StoreSummary.album_urls`）：顺序即商家设置的展示顺序，
  /// 最多 9 条；未设置时为空列表。URL 带签名参数，必须原样使用，不拼不改。
  final List<String> albumUrls;

  /// 门店能力标签（`StoreSummary.store_tags`：支持猫 / 洗澡 / 支持医保等），
  /// 商家在门店设置里从预设清单勾选，最多 6 个；顺序即展示顺序。
  /// 门店卡与门店详情只展示这一组，不再展示商家级 [tags]。
  final List<String> storeTags;

  /// 商家级标签（平台维护，如「金牌商家」）；保留解析供后续运营位使用，
  /// 当前门店卡 / 详情不展示，避免与门店能力标签混在一起。
  final List<String> tags;
  final double rating;
  final int reviewCount;
  final String businessHours;
  final MerchantOpenStatus openStatus;

  /// 距离（米，GCJ-02 两点直线距离）；未定位 / 门店无坐标时为 0（§3.2）。
  final int distanceMeters;

  /// 服务名（卡片上最多预告两三条，完整清单在详情）。
  final List<String> serviceNames;

  bool get hasLocation => distanceMeters > 0;

  /// 门店是否下发了可用的 GCJ-02 坐标。
  ///
  /// 与 [hasLocation] 不是一回事：后者是「服务端算出了距离」，依赖用户定位；
  /// 坐标本身是门店资料，导航（拉起高德 / 百度 / 腾讯地图）只认这一组值。
  bool get hasCoordinates => latitude != 0 && longitude != 0;

  /// 距离展示：`320m` / `1.2km`；未定位时为空串，卡上不显示距离（§3.2）。
  String get distanceLabel => merchantDistanceText(distanceMeters);

  static MerchantStore fromJson(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    return MerchantStore(
      storeId: reader.requiredString('storeId'),
      storeCode: reader.optionalString('storeCode') ?? '',
      name: reader.requiredString('name'),
      shortName: reader.optionalString('shortName') ?? '',
      category: reader.optionalString('category') ?? '',
      city: reader.optionalString('city') ?? '',
      address: reader.optionalString('address') ?? '',
      phone: reader.optionalString('phone') ?? '',
      latitude: reader.optionalDouble('latitude') ?? 0,
      longitude: reader.optionalDouble('longitude') ?? 0,
      coverUrl: reader.optionalString('coverUrl') ?? '',
      avatarUrl: reader.optionalString('avatarUrl') ?? '',
      // 相册比 `tags` 更需要容错：灰度 / 素材清理期可能出现 `null` 元素，用
      // `stringList` 会抛 `FormatException` 把**整页**打成加载失败，而契约只要求
      // 「跳过这一条」（§6「允许某条为 404 / 空串」）。顺序原样保留，不排序不去重。
      albumUrls: _mediaUrlList(reader.source['albumUrls']),
      storeTags: reader.stringList('storeTags'),
      tags: reader.stringList('tags'),
      rating: reader.optionalDouble('rating') ?? 0,
      reviewCount: reader.optionalInt64('reviewCount')?.toInt() ?? 0,
      businessHours: reader.optionalString('businessHours') ?? '',
      openStatus: MerchantOpenStatus.fromWire(reader.source['openStatus']),
      distanceMeters: reader.optionalInt64('distanceMeters')?.toInt() ?? 0,
      serviceNames: reader.stringList('serviceNames'),
    );
  }
}

/// `GET /stores` 一页（§3.2）。
final class MerchantStoresPage {
  MerchantStoresPage({
    required List<MerchantStore> stores,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.serverTimeUtc,
  }) : stores = List<MerchantStore>.unmodifiable(stores);

  final List<MerchantStore> stores;
  final int total;
  final int page;
  final int pageSize;
  final DateTime? serverTimeUtc;

  /// 已拿到本页后是否还有下一页（口径与 `CareAppointmentsPage.hasMore` 一致）。
  bool get hasMore => page * pageSize < total;
}

/// 门店在售服务（§3.3 `services[]` / §3.4）。
///
/// 2026-11-17 起不再有价格：`priceCents` / `originalPriceCents` 已随价格体系下线。
final class MerchantService {
  const MerchantService({
    required this.serviceId,
    required this.name,
    required this.categoryCode,
    required this.categoryName,
    required this.durationMin,
    required this.badge,
    required this.soldCount,
    required this.description,
    this.imageUrl = '',
  });

  final String serviceId;
  final String name;
  final int categoryCode;
  final String categoryName;

  /// 服务时长（分钟）。0 表示服务端没配，页面按 [MerchantSlotsWindow.defaultDurationMin] 兜底。
  final int durationMin;
  final String badge;
  final int soldCount;
  final String description;

  /// 商家设置的服务封面地址；空串 = 未设置封面。
  ///
  /// 可能是**短期预签名地址**（按 `COS.BaseURL` 配置，约 60 分钟有效）：
  /// 只用于本次渲染，不持久化、不当缓存键、也不在页面里拼 COS 地址——每次进页面 /
  /// 下拉刷新由服务端重新下发。加载失败按「无封面」处理，不阻断服务卡。
  final String imageUrl;

  static MerchantService fromJson(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    return MerchantService(
      serviceId: reader.requiredString('serviceId'),
      name: reader.requiredString('name'),
      categoryCode: _intOf(reader.source['categoryCode']),
      categoryName: reader.optionalString('categoryName') ?? '',
      durationMin: _intOf(reader.source['durationMin']),
      badge: reader.optionalString('badge') ?? '',
      soldCount: reader.optionalInt64('soldCount')?.toInt() ?? 0,
      description: reader.optionalString('description') ?? '',
      imageUrl: reader.optionalString('imageUrl') ?? '',
    );
  }
}

/// 服务详情页的一个图文区块（契约 §3.15）。
///
/// 后端只输出 TEXT / IMAGE 两类；IMAGE 的 [imageUrl] 为空表示素材已失效，
/// 页面直接跳过该块，不渲染破图。
enum MerchantServiceDetailBlockType { text, image }

final class MerchantServiceDetailBlock {
  const MerchantServiceDetailBlock({
    required this.type,
    this.text = '',
    this.imageUrl = '',
    this.width = 0,
    this.height = 0,
  });

  final MerchantServiceDetailBlockType type;
  final String text;
  final String imageUrl;

  /// 图片像素宽高；0 表示服务端没给，页面按 4:3 兜底占位。
  final int width;
  final int height;

  bool get isImage => type == MerchantServiceDetailBlockType.image;

  /// 宽高比；数据不完整时用 4:3，避免 0/0 让 AspectRatio 崩掉。
  double get aspectRatio {
    if (width <= 0 || height <= 0) return 4 / 3;
    return width / height;
  }

  static MerchantServiceDetailBlock? fromJson(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    final type = (reader.optionalString('type') ?? '').trim().toUpperCase();
    if (type == 'TEXT') {
      final text = (reader.optionalString('text') ?? '').trim();
      if (text.isEmpty) return null;
      return MerchantServiceDetailBlock(
        type: MerchantServiceDetailBlockType.text,
        text: text,
      );
    }
    if (type != 'IMAGE') return null;
    final imageUrl = (reader.optionalString('imageUrl') ?? '').trim();
    if (imageUrl.isEmpty) return null;
    return MerchantServiceDetailBlock(
      type: MerchantServiceDetailBlockType.image,
      imageUrl: imageUrl,
      width: _intOf(reader.source['width']),
      height: _intOf(reader.source['height']),
    );
  }
}

/// 门店服务详情（契约 §3.15）：服务投影 + 商家配置的图文介绍。
///
/// 图文未配置时 [blocks] 为空，页面展示空态，不是错误。
final class MerchantServiceDetail {
  MerchantServiceDetail({
    required this.service,
    required List<MerchantServiceDetailBlock> blocks,
    required this.updatedAt,
    required this.serverTimeUtc,
  }) : blocks = List<MerchantServiceDetailBlock>.unmodifiable(blocks);

  final MerchantService service;
  final List<MerchantServiceDetailBlock> blocks;

  /// 商家最近保存详情的时刻（UTC）；从未配置为 null。
  final DateTime? updatedAt;
  final DateTime? serverTimeUtc;

  bool get hasContent => blocks.isNotEmpty;

  static MerchantServiceDetail fromJson(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    final blocks = <MerchantServiceDetailBlock>[];
    for (final raw in reader.objectList('blocks')) {
      final block = MerchantServiceDetailBlock.fromJson(raw);
      if (block != null) blocks.add(block);
    }
    // 契约：从未配置时 updatedAtMs 是 "0"，按 null 处理（不要显示 1970）。
    final updatedAt = reader.optionalUnixDateTime('updatedAtMs');
    return MerchantServiceDetail(
      service: MerchantService.fromJson(reader.requiredObject('service')),
      blocks: blocks,
      updatedAt: updatedAt == null || updatedAt.millisecondsSinceEpoch <= 0
          ? null
          : updatedAt,
      serverTimeUtc: reader.optionalUnixDateTime('serverTimeUtcMs'),
    );
  }
}

/// 评价摘要（§3.3 `reviewSummary` / §3.6 `summary`）。
final class MerchantReviewSummary {
  MerchantReviewSummary({
    required this.rating,
    required this.displayRating,
    required this.isDefault,
    required this.count,
    required Map<int, int> distribution,
  }) : distribution = Map<int, int>.unmodifiable(distribution);

  /// **实际**平均分（1 位小数；无评价为 0）。
  ///
  /// 只用于「星级分布 + 平均分」的真实值，页面大号分数用 [displayRating]。
  final double rating;

  /// 展示分：无评价时服务端下发 `5.0`，有评价时等于 [rating]。
  ///
  /// 门店详情 / 评价页的大号分数用它；门店**列表卡**仍读 `MerchantStore.rating`
  /// （无评价 = 0 不显示），两处口径不同，不要混。
  final double displayRating;

  /// `true` 表示 [displayRating] 是「无评价默认 5.0」，卡片上要标注「暂无评价」。
  final bool isDefault;

  /// 可见评价数。
  final int count;

  /// 星级分布：星级（5..1）→ 条数；服务端固定下发五档，缺档按 0 处理。
  final Map<int, int> distribution;

  const MerchantReviewSummary._({
    required this.rating,
    required this.displayRating,
    required this.isDefault,
    required this.count,
    required this.distribution,
  });

  /// 空店 / 缺字段时的兜底：展示口径就是「默认 5.0 + 暂无评价」。
  static const MerchantReviewSummary empty = MerchantReviewSummary._(
    rating: 0,
    displayRating: 5.0,
    isDefault: true,
    count: 0,
    distribution: <int, int>{},
  );

  /// 从 5 星到 1 星的分布（缺失档位补 0），给分布条用。
  List<int> get countsByStar => <int>[
    for (var star = 5; star >= 1; star--) distribution[star] ?? 0,
  ];

  static MerchantReviewSummary fromJson(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    final raw = reader.optionalObject('distribution');
    final distribution = <int, int>{};
    if (raw != null) {
      for (final entry in raw.entries) {
        final star = int.tryParse(entry.key);
        final value = entry.value;
        if (star == null) continue;
        // 契约里分布值是 int64 字符串；这里同时容忍数字，避免首次联调就解析炸。
        final count = value is String
            ? int.tryParse(value) ?? 0
            : value is int
            ? value
            : 0;
        distribution[star] = count;
      }
    }
    final rating = reader.optionalDouble('rating') ?? 0;
    final count = reader.optionalInt64('count')?.toInt() ?? 0;
    return MerchantReviewSummary(
      rating: rating,
      // 缺省回落实际平均分（无评价的空店由服务端显式下发 5.0）。
      displayRating: reader.optionalDouble('displayRating') ?? rating,
      isDefault: reader.optionalBool('isDefault') ?? count == 0,
      count: count,
      distribution: distribution,
    );
  }
}

/// 门店详情（§3.3）。
final class MerchantStoreDetail {
  MerchantStoreDetail({
    required this.store,
    required List<MerchantService> services,
    required this.announcement,
    required this.reviewSummary,
    required this.nextAvailableAt,
    required this.openTime,
    required this.closeTime,
  }) : services = List<MerchantService>.unmodifiable(services);

  final MerchantStore store;
  final List<MerchantService> services;

  /// 门店公告；空串表示没有。
  final String announcement;
  final MerchantReviewSummary reviewSummary;

  /// 最近可约时间（UTC）；null 表示近期约满。
  final DateTime? nextAvailableAt;

  /// 营业时段（`HH:mm`）。
  final String openTime;
  final String closeTime;

  MerchantService? serviceById(String serviceId) {
    for (final service in services) {
      if (service.serviceId == serviceId) return service;
    }
    return null;
  }

  static MerchantStoreDetail fromJson(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    final summary = reader.optionalObject('reviewSummary');
    return MerchantStoreDetail(
      store: MerchantStore.fromJson(reader.requiredObject('store')),
      services: reader
          .objectList('services')
          .map(MerchantService.fromJson)
          .toList(growable: false),
      announcement: reader.optionalString('announcement') ?? '',
      reviewSummary: summary == null
          ? MerchantReviewSummary.empty
          : MerchantReviewSummary.fromJson(summary),
      nextAvailableAt: reader.optionalUnixDateTime('nextAvailableAtMs'),
      openTime: reader.optionalString('openTime') ?? '',
      closeTime: reader.optionalString('closeTime') ?? '',
    );
  }
}

/// 一个可约时段（§3.5）。
final class MerchantSlot {
  const MerchantSlot({
    required this.slotId,
    required this.startTime,
    required this.endTime,
    required this.capacity,
    required this.remaining,
    required this.open,
  });

  final String slotId;

  /// `HH:mm`（业务时区 Asia/Shanghai）。
  final String startTime;
  final String endTime;
  final int capacity;
  final int remaining;

  /// 服务端标记的开放状态；`remaining == 0` 或 `open == false` 都不可选（§3.5）。
  final bool open;

  bool get isSelectable => open && remaining > 0;

  /// 时段展示：`10:00-11:30`（契约示例的短横线口径）。
  String get rangeLabel => '$startTime-$endTime';

  static MerchantSlot fromJson(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    return MerchantSlot(
      slotId: reader.requiredString('slotId'),
      startTime: reader.requiredString('startTime'),
      endTime: reader.requiredString('endTime'),
      capacity: _intOf(reader.source['capacity']),
      remaining: _intOf(reader.source['remaining']),
      open: reader.optionalBool('open') ?? true,
    );
  }
}

/// 某一天的可约时段（§3.5 `days[]`）。
final class MerchantSlotDay {
  MerchantSlotDay({
    required this.date,
    required this.weekday,
    required List<MerchantSlot> slots,
  }) : slots = List<MerchantSlot>.unmodifiable(slots);

  /// `YYYY-MM-DD`（业务时区）。
  final String date;

  /// 1=周一 … 7=周日（服务端下发，客户端不自己算星期）。
  final int weekday;
  final List<MerchantSlot> slots;

  bool get hasSelectable => slots.any((slot) => slot.isSelectable);

  static MerchantSlotDay fromJson(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    return MerchantSlotDay(
      date: reader.requiredString('date'),
      weekday: _intOf(reader.source['weekday']),
      slots: reader
          .objectList('slots')
          .map(MerchantSlot.fromJson)
          .toList(growable: false),
    );
  }
}

/// `GET /stores/{storeId}/slots` 响应（§3.5）。
final class MerchantSlotsWindow {
  MerchantSlotsWindow({
    required List<MerchantSlotDay> days,
    required this.openTime,
    required this.closeTime,
    required this.defaultDurationMin,
    required this.serverTimeUtc,
  }) : days = List<MerchantSlotDay>.unmodifiable(days);

  final List<MerchantSlotDay> days;
  final String openTime;
  final String closeTime;

  /// 门店默认服务时长（分钟），服务没配 `durationMin` 时兜底。
  final int defaultDurationMin;
  final DateTime? serverTimeUtc;

  static MerchantSlotsWindow empty() => MerchantSlotsWindow(
    days: const <MerchantSlotDay>[],
    openTime: '',
    closeTime: '',
    defaultDurationMin: 0,
    serverTimeUtc: null,
  );

  static MerchantSlotsWindow fromJson(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    return MerchantSlotsWindow(
      days: reader
          .objectList('days')
          .map(MerchantSlotDay.fromJson)
          .toList(growable: false),
      openTime: reader.optionalString('openTime') ?? '',
      closeTime: reader.optionalString('closeTime') ?? '',
      defaultDurationMin: _intOf(reader.source['defaultDurationMin']),
      serverTimeUtc: reader.optionalUnixDateTime('serverTimeUtcMs'),
    );
  }
}

/// 一条门店评价（§3.6）。
final class MerchantReview {
  MerchantReview({
    required this.reviewId,
    required this.rating,
    required this.content,
    required List<String> tags,
    required List<String> images,
    required this.customerName,
    required this.merchantReply,
    required this.merchantRepliedAt,
    required this.serviceName,
    required this.petName,
    required this.createdAt,
  }) : tags = List<String>.unmodifiable(tags),
       images = List<String>.unmodifiable(images);

  final String reviewId;

  /// 1..5 星（服务端是 int32，不是字符串）。
  final int rating;
  final String content;
  final List<String> tags;
  final List<String> images;
  final String customerName;

  /// 商家回复；空串表示没回复。
  final String merchantReply;

  /// 商家最近一次回复时间；null = 未回复（历史回复可能只有内容、没有时间，
  /// 契约里的 `"0"` 由 `JsonReader.optionalUnixDateTime` 归一成 null）。
  final DateTime? merchantRepliedAt;

  /// 提交评价时的服务名快照；空串 = 历史数据没有快照。
  final String serviceName;

  /// 宠物名快照；空串 = 历史数据没有快照。
  final String petName;
  final DateTime? createdAt;

  static MerchantReview fromJson(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    return MerchantReview(
      reviewId: reader.requiredString('reviewId'),
      rating: _intOf(reader.source['rating']),
      content: reader.optionalString('content') ?? '',
      tags: reader.stringList('tags'),
      images: reader.stringList('images'),
      customerName: reader.optionalString('customerName') ?? '',
      merchantReply: reader.optionalString('merchantReply') ?? '',
      merchantRepliedAt: reader.optionalUnixDateTime('merchantRepliedAtMs'),
      serviceName: reader.optionalString('serviceName') ?? '',
      petName: reader.optionalString('petName') ?? '',
      createdAt: reader.optionalUnixDateTime('createdAtMs'),
    );
  }
}

/// `GET /stores/{storeId}/reviews` 一页（§3.6）。
///
/// 契约里这一页**只有** `reviews` / `summary` / `total` / `serverTimeUtcMs`——没有
/// `page` / `pageSize`（服务端 proto 同样没有），所以分页台账由请求方（notifier）持有，
/// 这里不解析、也不猜这两个字段。
final class MerchantReviewsFeed {
  MerchantReviewsFeed({
    required List<MerchantReview> reviews,
    required this.summary,
    required this.total,
    required this.serverTimeUtc,
  }) : reviews = List<MerchantReview>.unmodifiable(reviews);

  final List<MerchantReview> reviews;
  final MerchantReviewSummary summary;
  final int total;
  final DateTime? serverTimeUtc;

  static MerchantReviewsFeed fromJson(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    final summary = reader.optionalObject('summary');
    return MerchantReviewsFeed(
      reviews: reader
          .objectList('reviews')
          .map(MerchantReview.fromJson)
          .toList(growable: false),
      summary: summary == null
          ? MerchantReviewSummary.empty
          : MerchantReviewSummary.fromJson(summary),
      total: reader.optionalInt64('total')?.toInt() ?? 0,
      serverTimeUtc: reader.optionalUnixDateTime('serverTimeUtcMs'),
    );
  }
}

/// 一张评价图片上传成功后的服务端回执（契约 §3.16，2026-11-09 新增）。
///
/// [imageUrl] 是**长期可读**的公开地址，客户端原样存下、提交评价时放进 `images`；
/// [objectKey] 只用于日志 / 排查，不回填业务字段。
final class MerchantReviewImageUpload {
  const MerchantReviewImageUpload({
    required this.imageUrl,
    required this.objectKey,
    required this.mimeType,
  });

  final String imageUrl;
  final String objectKey;
  final String mimeType;

  static MerchantReviewImageUpload fromJson(
    Map<String, Object?> source,
    String fallbackMimeType,
  ) {
    final reader = JsonReader(source, lenientNumbers: true);
    return MerchantReviewImageUpload(
      imageUrl: reader.requiredString('imageUrl'),
      objectKey: reader.optionalString('objectKey') ?? '',
      mimeType: reader.optionalString('mimeType') ?? fallbackMimeType,
    );
  }
}

/// 距离（米）→ 展示文案：`<1000` 用米，否则一位小数的公里（§3.2）。
///
/// [MerchantStore.distanceLabel] 与门店详情页的来源说明共用这一份，避免两处各算一遍。
String merchantDistanceText(int meters) {
  if (meters <= 0) return '';
  if (meters < 1000) return '${meters}m';
  return '${(meters / 1000).toStringAsFixed(1)}km';
}

/// `YYYY-MM-DD` → [DateTime]（本地零点）；格式不对返回 null。
///
/// 契约里的 `date` 是业务时区（Asia/Shanghai）的自然日，只用于展示，不参与时区换算。
DateTime? merchantParseDate(String value) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value.trim());
  if (match == null) return null;
  return DateTime(
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
    int.parse(match.group(3)!),
  );
}

/// uint32 / int32 字段的容错读取：契约里它们是数字，但 `jsonpb` 在个别版本会把
/// 它们写成字符串（旧 `care/*` 接口就出现过）。缺字段 / 解析不出来时退回
/// [fallback]，避免一个可选字段把整页打成「加载失败」。
int _intOf(Object? value, {int fallback = 0}) => switch (value) {
  int value => value,
  double value => value.toInt(),
  String value => int.tryParse(value.trim()) ?? fallback,
  _ => fallback,
};

/// 媒体地址列表（`albumUrls`）的容错读取：缺字段 / `null` / 非数组 → 空列表；
/// 数组里**非字符串**的元素跳过（不抛异常、不把整页判死）。
///
/// 空串元素**保留**：契约允许某条素材失效，页面按「占位格」渲染（§6），跳过会让
/// 商家设置的第 n 张悄悄消失、后面几张的序号也整体前移。
/// 顺序即商家设置顺序，不排序、不去重、不改写地址。
List<String> _mediaUrlList(Object? value) {
  if (value is! List) return const <String>[];
  final urls = <String>[];
  for (final item in value) {
    if (item is! String) continue;
    urls.add(item);
  }
  return List<String>.unmodifiable(urls);
}
