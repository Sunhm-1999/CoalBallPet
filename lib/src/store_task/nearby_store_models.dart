import 'amap_place_api.dart';
import 'store_task_models.dart';

/// 门店距离查询：入参是门店坐标（GCJ-02），返回米。
///
/// 由调用方注入真实距离算法（生产用 `Geolocator.distanceBetween`），
/// 纯函数本身不依赖平台通道，便于聚焦测试。
typedef NearbyStoreDistanceLookup =
    double Function(double latitude, double longitude);

/// 「附近门店」列表里的一行。
///
/// 数据有三个来源，可能是同一家门店：
/// 1. 服务端门店任务（`store_task_catalog`，带奖励与到店核销）；
/// 2. 服务端购买门店目录（`buy_store`，只服务「能不能吃 · 去哪买」，不带任务与核销）；
/// 3. 高德周边检索的高德 POI（真实商家，带真实电话/评分/营业时间）。
///
/// 服务端门店与高德商家匹配到同一家店时合并成一行——门店资料（电话、坐标、评分、
/// 营业时间）取两边的并集，缺的用另一边的真值补，绝不用估算值填充。
final class NearbyStore {
  const NearbyStore({
    required this.id,
    required this.name,
    this.address = '',
    this.phones = const <String>[],
    this.latitude,
    this.longitude,
    this.distanceMeters,
    this.rating,
    this.cost,
    this.openTime = '',
    this.category = '',
    this.tags = const <String>[],
    this.businessArea = '',
    this.photos = const <String>[],
    this.groupbuyCount = 0,
    this.discountCount = 0,
    this.amapPoiId = '',
    this.task,
  });

  /// 列表 key：门店任务行用 taskId，购买门店行用 `buy_store:<storeId>`，
  /// 纯高德行用 `amap:<poiId>`。
  final String id;

  /// 门店展示名（门店任务行含分店名，如「极宠家 · 天元西路店」）。
  final String name;

  /// 完整地址：门店任务地址（服务端维护、已含省市）原样用；高德地址常常只有街道，
  /// 建行时已用高德的城市 + 区县补全（见 `AmapPlace.locationLine`）。
  final String address;

  /// 门店电话（按主号码在前排列）；两个来源都没有时为空列表。
  final List<String> phones;

  /// 门店坐标（GCJ-02）；两边都没有坐标时为 null（此时不展示导航）。
  final double? latitude;
  final double? longitude;

  /// 与手机的直线距离（米）；无定位或无坐标时为 null（不伪造距离）。
  final double? distanceMeters;

  /// 高德评分；仅高德来源提供时为 null。
  final double? rating;

  /// 人均消费（元）；仅高德来源提供时为 null。
  final double? cost;

  /// 高德营业时间；未提供时为空串。
  final String openTime;

  /// 分类叶子节点（如「宠物用品店」）；高德未提供时为空串。
  final String category;

  /// 门店标签（如「宠物店」）；未提供时为空列表。
  final List<String> tags;

  /// 所属商圈；未提供时为空串。
  final String businessArea;

  /// 门店相册原图地址；无图时为空列表。
  final List<String> photos;

  /// 团购 / 优惠券数量；高德未提供时为 0。
  final int groupbuyCount;
  final int discountCount;

  /// 高德 POI id（打开高德地图时带上，便于直接落到该门店）；无高德来源时为空串。
  final String amapPoiId;

  /// 该门店对应的服务端门店任务；购买门店行与纯高德商家为 null（不提供扫码核销）。
  final StoreTask? task;

  bool get hasPhone => phones.isNotEmpty;

  /// 主号码：拨号与展示都以它为准。
  String get phone => phones.isEmpty ? '' : phones.first;

  bool get hasLocation => latitude != null && longitude != null;

  bool get isTaskBacked => task != null;

  bool get hasPhotos => photos.isNotEmpty;

  /// 优惠数量合计（团购 + 优惠券），>0 表示门店在高德有在售优惠。
  int get dealCount => groupbuyCount + discountCount;
}

/// 合并「服务端门店任务」与「高德匹配商家」，得到护理页合作门店列表。
///
/// **以服务端已合作门店任务为主表**：
/// - 每个门店任务一行；高德周边检索里有同名同分店时，用高德真值补电话 / 评分 /
///   营业时间 / 图片等展示资料；
/// - 搜不到同名高德商家的合作门店仍保留，展示服务端维护的店名、地址、电话与坐标；
/// - 高德检索到的非合作商家不进这张表；
/// - 全表按距离由近到远排序（无距离的行保持原有顺序排在末尾）。
List<NearbyStore> buildNearbyStores({
  required List<StoreTask> tasks,
  List<AmapPlace> places = const <AmapPlace>[],
  NearbyStoreDistanceLookup? distanceFromDevice,
}) {
  final rows = <_NearbyStoreRow>[
    for (final task in tasks)
      _NearbyStoreRow.fromTask(task)
        ..attachPlace(matchingPlaceForTask(places, task)),
  ];

  final order = <String, int>{
    for (var index = 0; index < rows.length; index++) rows[index].id: index,
  };
  rows.sort((a, b) {
    final byDistance = a
        .distanceFrom(distanceFromDevice)
        .compareTo(b.distanceFrom(distanceFromDevice));
    return byDistance == 0 ? order[a.id]!.compareTo(order[b.id]!) : byDistance;
  });
  return List<NearbyStore>.unmodifiable(
    rows.map((row) => row.toStore(distanceFromDevice)),
  );
}

/// 服务端门店对应的同名高德商家；没有匹配返回 null。
AmapPlace? matchingPlaceForTask(List<AmapPlace> places, StoreTask task) {
  for (final place in places) {
    if (storeTaskMatchesPlaceName(task, place.name)) return place;
  }
  return null;
}

/// 门店名匹配：品牌名互相包含，且带分店时分店也要对上。
///
/// 护理页门店任务与「能不能吃 · 去哪买」购买门店目录共用这一份判据：两边的服务端门店
/// 都只保存「品牌 + 分店」两段，高德商家名则是「品牌(分店)」或品牌全称，归一化后比对。
bool storeNameMatchesPlace({
  required String storeName,
  required String placeName,
  String branchName = '',
}) {
  final normalizedPlace = normalizeStoreName(placeName);
  final normalizedStore = normalizeStoreName(storeName);
  if (normalizedPlace.isEmpty || normalizedStore.isEmpty) return false;
  if (!normalizedPlace.contains(normalizedStore) &&
      !normalizedStore.contains(normalizedPlace)) {
    return false;
  }
  final branch = normalizeStoreName(branchName);
  return branch.isEmpty || normalizedPlace.contains(branch);
}

/// 门店任务与高德商家名是否同一家店：品牌 + 分店都要对上。
///
/// 分店必须对上是为了避免「同品牌不同分店」串号（把太平门店的任务挂到北门桥店）。
bool storeTaskMatchesPlaceName(StoreTask task, String placeName) =>
    storeNameMatchesPlace(
      storeName: task.storeName,
      branchName: task.storeBranchName,
      placeName: placeName,
    );

/// 合并过程中的可变暂存行（对外只暴露不可变的 [NearbyStore]）。
final class _NearbyStoreRow {
  _NearbyStoreRow({
    required this.id,
    required this.name,
    this.address = '',
    List<String> phones = const <String>[],
    this.latitude,
    this.longitude,
    this.task,
  }) : phones = List<String>.of(phones);

  factory _NearbyStoreRow.fromTask(StoreTask task) {
    return _NearbyStoreRow(
      id: task.taskId,
      name: task.storeDisplayName,
      address: task.storeAddress,
      phones: task.hasStorePhone
          ? <String>[task.storePhone.trim()]
          : const <String>[],
      latitude: task.storeLatitude,
      longitude: task.storeLongitude,
      task: task,
    );
  }

  String id;
  String name;
  StoreTask? task;
  String address;
  final List<String> phones;
  double? latitude;
  double? longitude;
  int? amapDistanceMeters;
  double? rating;
  double? cost;
  String openTime = '';
  String category = '';
  List<String> tags = <String>[];
  String businessArea = '';
  List<String> photos = <String>[];
  int groupbuyCount = 0;
  int discountCount = 0;
  String amapPoiId = '';

  /// 把同名高德商家的展示资料补到这条服务端合作门店上。
  ///
  /// 门店任务口径优先：展示名、地址、电话与坐标都先用任务里的权威值，任务没给的
  /// 字段再取高德真值；高德仅作补全，不会新增非合作门店行。
  void attachPlace(AmapPlace? matched) {
    if (matched == null) return;
    if (address.isEmpty) address = matched.locationLine;
    for (final phone in matched.phones) {
      if (!phones.contains(phone)) phones.add(phone);
    }
    latitude ??= matched.latitude;
    longitude ??= matched.longitude;
    amapDistanceMeters = matched.distanceMeters;
    rating = matched.rating;
    cost = matched.cost;
    openTime = matched.openTime;
    category = matched.category;
    tags = List<String>.of(matched.tags);
    businessArea = matched.businessArea;
    photos = List<String>.of(matched.photos);
    groupbuyCount = matched.groupbuyCount;
    discountCount = matched.discountCount;
    amapPoiId = matched.id;
  }

  double distanceFrom(NearbyStoreDistanceLookup? lookup) {
    final lat = latitude;
    final lng = longitude;
    if (lookup != null && lat != null && lng != null) {
      return lookup(lat, lng);
    }
    return (amapDistanceMeters ?? double.infinity).toDouble();
  }

  NearbyStore toStore(NearbyStoreDistanceLookup? lookup) {
    final measured = distanceFrom(lookup);
    return NearbyStore(
      id: id,
      name: name,
      address: address,
      phones: List<String>.unmodifiable(phones),
      latitude: latitude,
      longitude: longitude,
      distanceMeters: measured.isFinite ? measured : null,
      rating: rating,
      cost: cost,
      openTime: openTime,
      category: category,
      tags: List<String>.unmodifiable(tags),
      businessArea: businessArea,
      photos: List<String>.unmodifiable(photos),
      groupbuyCount: groupbuyCount,
      discountCount: discountCount,
      amapPoiId: amapPoiId,
      task: task,
    );
  }
}

/// 门店名归一化：去掉空白、括号与间隔符，便于「极宠家·天元西路店」与
/// 「极宠家(天元西路店)」判为同一家。
///
/// 购买门店目录（`pet_food_buy_store_models.dart`）也用这一份归一化做同名匹配，
/// 因此对外公开，避免第二份判据漂移（§56）。
String normalizeStoreName(String value) => value
    .replaceAll(RegExp(r'[\s\u3000·・,，、()（）\[\]【】\-—_/\\|]+'), '')
    .toLowerCase();
