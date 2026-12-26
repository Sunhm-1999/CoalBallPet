import '../network/json_reader.dart';
import '../store_task/amap_place_api.dart';
import '../store_task/nearby_store_models.dart';

/// 「能不能吃 · 去哪买」服务端购买门店投影（`GET /furball_home/orders/buy_stores`）。
///
/// 服务端只下发平台自己维护的合作门店目录（见 `pet_food_buy_store_api.dart`）；
/// 距离由服务端按上传的 GCJ-02 定位算好，客户端不再自己重算，避免两套距离口径（§56）。
final class PetFoodBuyStore {
  const PetFoodBuyStore({
    required this.storeId,
    required this.storeCode,
    required this.name,
    required this.shortName,
    required this.address,
    required this.phone,
    required this.latitude,
    required this.longitude,
    required this.businessHours,
    required this.rating,
    required this.reviewCount,
    required this.tags,
    required this.coverUrl,
    required this.distanceMeters,
  });

  /// 门店标识（服务端 `buy_store.id`，规范 UUID v7）。
  final String storeId;

  /// 门店稳定业务码（与护理门店同口径），客户端据此映射包内配图。
  final String storeCode;

  /// 门店完整名称（含分店，如「极宠家 · 天元西路店」）。
  final String name;

  /// 门店短名 / 品牌名（如「极宠家」）；与高德同名商家匹配用它。
  final String shortName;

  final String address;

  /// 门店电话；服务端未维护时为空串（不编造号码）。
  final String phone;

  /// GCJ-02 坐标；服务端未维护时为 null。
  final double? latitude;
  final double? longitude;

  final String businessHours;
  final double rating;
  final int reviewCount;
  final List<String> tags;

  /// 门店封面；服务端未维护时为空串（回退高德门店图或包内占位图）。
  final String coverUrl;

  /// 与服务端的定位距离（米）；请求未带定位时为 0（按缺失处理）。
  final int distanceMeters;

  static PetFoodBuyStore fromJson(Map<String, Object?> source) {
    final reader = JsonReader(source, lenientNumbers: true);
    return PetFoodBuyStore(
      storeId: reader.requiredString('storeId'),
      storeCode: reader.optionalString('storeCode') ?? '',
      name: reader.requiredString('name'),
      shortName: reader.optionalString('shortName') ?? '',
      address: reader.optionalString('address') ?? '',
      phone: reader.optionalString('phone') ?? '',
      latitude: reader.optionalDouble('latitude'),
      longitude: reader.optionalDouble('longitude'),
      businessHours: reader.optionalString('businessHours') ?? '',
      rating: reader.optionalDouble('rating') ?? 0,
      reviewCount: reader.optionalInt64('reviewCount')?.toInt() ?? 0,
      tags: reader.stringList('tags'),
      coverUrl: reader.optionalString('coverUrl') ?? '',
      distanceMeters: reader.optionalInt64('distanceMeters')?.toInt() ?? 0,
    );
  }
}

/// 把「服务端购买门店」与「同名高德商家」合并成列表行（与护理页同一套口径）。
///
/// - **以服务端购买门店为主表**：每个服务端门店一行，顺序沿用服务端返回的运营 / 距离
///   顺序；高德周边检索只补展示资料（电话、营业时间、门店图、评分、团购优惠）；
/// - 搜不到同名高德商家的合作门店仍保留，展示服务端维护的店名、地址与坐标；
/// - **纯高德商家不进表**：门店必须是平台合作门店，高德只做资料补全；
/// - 电话 / 坐标 / 评分只取真值，缺的一方为空，不猜号码、不猜坐标。
List<NearbyStore> buildPetFoodBuyStores({
  required List<PetFoodBuyStore> stores,
  List<AmapPlace> places = const <AmapPlace>[],
}) {
  return List<NearbyStore>.unmodifiable(
    stores.map((store) {
      final matched = _matchingPlace(store, places);
      final phones = <String>[];
      final serverPhone = store.phone.trim();
      if (serverPhone.isNotEmpty) phones.add(serverPhone);
      if (matched != null) {
        for (final phone in matched.phones) {
          if (!phones.contains(phone)) phones.add(phone);
        }
      }
      final latitude = store.latitude ?? matched?.latitude;
      final longitude = store.longitude ?? matched?.longitude;
      final photos = <String>[
        if (store.coverUrl.isNotEmpty) store.coverUrl,
        if (matched != null) ...matched.photos,
      ];
      return NearbyStore(
        id: 'buy_store:${store.storeId}',
        name: store.name,
        address: store.address.isNotEmpty
            ? store.address
            : (matched?.locationLine ?? ''),
        phones: List<String>.unmodifiable(phones),
        latitude: latitude,
        longitude: longitude,
        // 服务端已按上传定位算好距离；0 表示没算（没有定位或门店无坐标），按缺失展示。
        distanceMeters: store.distanceMeters > 0
            ? store.distanceMeters.toDouble()
            : null,
        rating: store.rating > 0 ? store.rating : matched?.rating,
        cost: matched?.cost,
        openTime: store.businessHours.isNotEmpty
            ? store.businessHours
            : (matched?.openTime ?? ''),
        category: matched?.category ?? '',
        tags: store.tags.isNotEmpty
            ? store.tags
            : (matched?.tags ?? const <String>[]),
        businessArea: matched?.businessArea ?? '',
        photos: List<String>.unmodifiable(photos),
        groupbuyCount: matched?.groupbuyCount ?? 0,
        discountCount: matched?.discountCount ?? 0,
        amapPoiId: matched?.id ?? '',
      );
    }),
  );
}

/// 服务端购买门店对应的同名高德商家；没有匹配返回 null。
AmapPlace? _matchingPlace(PetFoodBuyStore store, List<AmapPlace> places) {
  for (final place in places) {
    if (petFoodBuyStoreMatchesPlace(store, place.name)) return place;
  }
  return null;
}

/// 服务端购买门店与高德商家名是否同一家店：品牌 + 分店都要对上。
///
/// 复用门店任务那份判据（`storeNameMatchesPlace`），不另写一套名称归一化：
/// 服务端门店名是「品牌 · 分店」，高德商家名常见「品牌(分店)」或品牌全称。
bool petFoodBuyStoreMatchesPlace(PetFoodBuyStore store, String placeName) {
  final brand = store.shortName.trim().isNotEmpty
      ? store.shortName.trim()
      : store.name;
  return storeNameMatchesPlace(
    storeName: brand,
    branchName: _branchNameOf(store),
    placeName: placeName,
  );
}

/// 从「品牌 · 分店」里取出分店段；服务端门店名没有分店段时返回空串。
///
/// 只在门店名里出现品牌之后的那一段取分店，避免把品牌名本身当成"分店"再去比对。
String _branchNameOf(PetFoodBuyStore store) {
  final brand = store.shortName.trim();
  if (brand.isEmpty) return '';
  final name = store.name.trim();
  final index = name.indexOf(brand);
  if (index < 0) return '';
  return name.substring(index + brand.length);
}
