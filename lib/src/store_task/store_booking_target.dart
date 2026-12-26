import 'nearby_store_models.dart';
import 'store_task_models.dart';

/// 「门店信息 / 预约」底部弹层的展示数据。
///
/// 弹层有两个入口，共用同一份骨架，差异只在 [task]：
/// - 门店任务（服务端目录）：展示 服务 / 到店能领 / 有效期，并允许扫码核销；
/// - 附近商家（高德周边检索）：展示 距离 / 评分 / 营业时间，只做电话预约与导航。
///
/// 电话与坐标都只取真值：两个来源都没有时 [hasPhone]/[hasLocation] 为 false，
/// 按钮转禁用态并给出说明，不猜号码、不猜坐标。
final class StoreBookingTarget {
  const StoreBookingTarget({
    required this.title,
    required this.address,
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

  /// 门店任务详情页 / 护理页门店任务行的入口。
  factory StoreBookingTarget.fromTask(StoreTask task) {
    return StoreBookingTarget(
      title: task.storeDisplayName,
      address: task.storeAddress,
      phones: task.hasStorePhone
          ? List<String>.unmodifiable(<String>[task.storePhone.trim()])
          : const <String>[],
      latitude: task.storeLatitude,
      longitude: task.storeLongitude,
      task: task,
    );
  }

  /// 附近门店列表行的入口（门店任务行与纯高德商家行共用）。
  factory StoreBookingTarget.fromNearbyStore(NearbyStore store) {
    return StoreBookingTarget(
      title: store.name,
      address: store.address,
      phones: store.phones,
      latitude: store.latitude,
      longitude: store.longitude,
      distanceMeters: store.distanceMeters,
      rating: store.rating,
      cost: store.cost,
      openTime: store.openTime,
      category: store.category,
      tags: store.tags,
      businessArea: store.businessArea,
      photos: store.photos,
      groupbuyCount: store.groupbuyCount,
      discountCount: store.discountCount,
      amapPoiId: store.amapPoiId,
      task: store.task,
    );
  }

  /// 门店展示名（含分店）。
  final String title;
  final String address;

  /// 门店电话（主号码在前）；无真值时为空列表。
  final List<String> phones;

  /// 门店坐标（GCJ-02）。
  final double? latitude;
  final double? longitude;

  /// 与手机的直线距离（米）；未取得定位或无坐标时为 null。
  final double? distanceMeters;

  /// 高德评分；非高德来源时为 null。
  final double? rating;

  /// 人均消费（元）；非高德来源时为 null。
  final double? cost;

  /// 高德营业时间；未提供时为空串。
  final String openTime;

  /// 分类叶子节点（如「宠物用品店」）；非高德来源时为空串。
  final String category;

  /// 门店标签（如「宠物店」）；未提供时为空列表。
  final List<String> tags;

  /// 所属商圈；未提供时为空串。
  final String businessArea;

  /// 高德门店相册；无图时为空列表。
  final List<String> photos;

  /// 团购 / 优惠券数量；非高德来源时为 0。
  final int groupbuyCount;
  final int discountCount;

  /// 高德 POI id（打开高德地图时带上）；非高德来源时为空串。
  final String amapPoiId;

  /// 门店任务；纯高德商家为 null（此时不提供扫码核销）。
  final StoreTask? task;

  bool get hasPhone => phones.isNotEmpty;

  /// 主号码（拨号用）。
  String get phone => phones.isEmpty ? '' : phones.first;

  bool get hasLocation => latitude != null && longitude != null;

  /// 只有门店任务才可扫码核销：高德商家没有服务端核销码。
  bool get canScanCheckIn => task?.isActionable ?? false;

  bool get hasPhotos => photos.isNotEmpty;

  /// 优惠数量合计（团购 + 优惠券）。
  int get dealCount => groupbuyCount + discountCount;
}
