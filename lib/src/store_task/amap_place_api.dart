import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../activity/activity_amap_config.dart';

/// 高德周边检索（`/v3/place/around`）失败分类。
///
/// 页面只区分「有门店可展示」与「暂时打不开」，这里分类是为了诊断与聚焦测试：
/// key 未开通 / 超额 / 网络失败的处理方式不同，但不向用户展示服务端文本（AGENTS §38）。
enum AmapPlaceFailureKind {
  /// 请求超时。
  timeout,

  /// 连接失败（无网络、DNS、TLS 等非超时错误）。
  connection,

  /// key 无效、过期、未开通周边检索或 IP 白名单不匹配（infocode 10001/10002/10005/10006）。
  unauthorized,

  /// 配额/频率受限：日调用量超限、QPS 超限或账号余额不足（infocode 10003/10004/10044）。
  quotaLimited,

  /// 响应结构与预期不符（无法解析的 JSON 或缺字段）。
  contract,

  /// 高德侧其它服务错误（`status != 1` 且未归类）。
  service,
}

final class AmapPlaceFailure implements Exception {
  const AmapPlaceFailure(this.kind, {this.infoCode = '', this.detail = ''});

  final AmapPlaceFailureKind kind;

  /// 高德 `infocode`（服务侧错误码）；网络失败时为空串。
  final String infoCode;

  /// 诊断用补充信息，不直接展示给用户。
  final String detail;

  @override
  String toString() {
    final parts = <String>[
      'AmapPlaceFailure(${kind.name})',
      if (infoCode.isNotEmpty) 'infocode=$infoCode',
      if (detail.isNotEmpty) detail,
    ];
    return parts.join(' ');
  }
}

/// 一条高德 POI（周边商家）。
///
/// 字段全部按高德原样保留、不做业务推断：坐标是 GCJ-02（与门店任务、地图 SDK 同源），
/// 电话是高德门店数据里的真实号码（可能为空，也可能多个以 `;` 分隔），
/// 图片是高德门店相册里的原图地址，无法解析的坐标保持 `null`
/// （不猜坐标，AGENTS §29/§34 同类口径）。
final class AmapPlace {
  const AmapPlace({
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
    this.type = '',
    this.tags = const <String>[],
    this.businessArea = '',
    this.cityName = '',
    this.districtName = '',
    this.photos = const <String>[],
    this.groupbuyCount = 0,
    this.discountCount = 0,
  });

  /// 高德 POI id（作列表 key 与去重锚点；缺失时回退商家名）。
  final String id;

  /// 商家名，例如「极宠家(天元西路店)」。
  final String name;

  /// 详细地址；高德未提供时为空串。
  final String address;

  /// 门店电话（已按 `;` 拆成多条并去掉空项）；高德未提供时为空列表。
  final List<String> phones;

  /// 门店坐标纬度（GCJ-02）；未提供时为 null。
  final double? latitude;

  /// 门店坐标经度（GCJ-02）；未提供时为 null。
  final double? longitude;

  /// 高德按请求中心点算出的直线距离（米）；非周边检索或未提供时为 null。
  final int? distanceMeters;

  /// 高德评分（如 4.3）；未提供时为 null。
  final double? rating;

  /// 人均消费（元）；高德未提供时为空。
  final double? cost;

  /// 营业时间文案（如「周一至周日 09:00-18:00」）；未提供时为空串。
  final String openTime;

  /// 高德分类，如「购物服务;专卖店;宠物用品店」。
  final String type;

  /// 门店标签（如「宠物店」）；未提供时为空列表。
  final List<String> tags;

  /// 所属商圈（如「湖北路」）；未提供时为空串。
  final String businessArea;

  /// 城市 / 区县：地址只有街道时用于拼出完整位置描述。
  final String cityName;
  final String districtName;

  /// 门店相册原图地址（高德官方图床，可直接展示）；无图时为空列表。
  final List<String> photos;

  /// 团购 / 优惠券数量；高德未提供时为 0。
  final int groupbuyCount;
  final int discountCount;

  bool get hasPhone => phones.isNotEmpty;

  /// 首个电话号码：拨号与展示都以它为主号码。
  String get phone => phones.isEmpty ? '' : phones.first;

  bool get hasLocation => latitude != null && longitude != null;

  bool get hasPhotos => photos.isNotEmpty;

  /// 分类叶子节点（「购物服务;专卖店;宠物用品店」→「宠物用品店」）。
  String get category {
    final parts = type
        .split(';')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList(growable: false);
    return parts.isEmpty ? '' : parts.last;
  }

  /// 完整位置描述：城市 + 区县 + 街道地址（高德 `address` 常常只有街道）。
  String get locationLine {
    final parts = <String>[
      if (cityName.isNotEmpty) cityName,
      if (districtName.isNotEmpty) districtName,
      if (address.isNotEmpty) address,
    ];
    return parts.join('');
  }
}

/// 高德 Web 服务「周边检索」客户端（`restapi.amap.com/v3/place/around`）。
///
/// 直接走高德 Web 服务 key（与 Android/iOS SDK key 相互独立，见
/// [activityAmapWebServiceKey]），与 `activity_reverse_geocoder.dart` 同一套做法：
/// 只读检索、不写任何数据。后端若改为经网关代理高德，只需替换
/// `amapPlaceApiProvider` 的装配，页面与控制器不动。
final class AmapPlaceApi {
  const AmapPlaceApi({
    this.client,
    this.webServiceKey = activityAmapWebServiceKey,
    this.timeout = const Duration(seconds: 8),
    this.enabled = true,
  });

  static const host = 'restapi.amap.com';
  static const path = '/v3/place/around';

  /// 全城检索路径（`/v3/place/text`）：按城市 + 关键词找机构，**没有 50km 半径上限**。
  static const textPath = '/v3/place/text';

  /// 检索半径（米）：5 公里覆盖城市里带宠物洗澡/美容服务的门店。
  static const defaultRadiusMeters = 5000;

  /// 周边检索的半径上限（高德硬限制 50km）：需要更远范围（如整座城市的宠物训练
  /// 机构）时必须改用 [searchCityText]，不能靠调大这个值。
  static const maxRadiusMeters = 50000;

  /// 单页最大条数（高德上限 25）；默认只取最近 8 家，避免护理页被门店列表撑长。
  static const maxOffset = 25;
  static const defaultOffset = 8;

  /// 全城检索的单页条数：一次拿满高德上限，少发几次请求。
  static const defaultTextOffset = maxOffset;

  /// 注入的 HTTP client；为空时每次调用创建并关闭（生产装配注入共享 client）。
  final http.Client? client;

  /// 地图能力开关关闭时传 `false`：检索直接返回空列表，绝不发请求。
  ///
  /// 由 `amapPlaceApiProvider` 统一装配，调用点不需要各自判断。
  final bool enabled;

  final String webServiceKey;
  final Duration timeout;

  /// 按关键词检索 [latitude]/[longitude]（**GCJ-02**）附近的商家，按距离由近到远。
  Future<List<AmapPlace>> searchAround({
    required double latitude,
    required double longitude,
    required String keywords,
    int radiusMeters = defaultRadiusMeters,
    int page = 1,
    int offset = defaultOffset,
  }) async {
    final trimmed = keywords.trim();
    if (trimmed.isEmpty) return const <AmapPlace>[];
    // 地图能力关闭（默认关、失败关）：直接返回空列表，不构造请求。
    if (!enabled) return const <AmapPlace>[];
    // Web 端不直连高德：key 会暴露在浏览器请求里，且 CORS 行为不可控（与逆地理一致）。
    if (kIsWeb) return const <AmapPlace>[];

    final uri = Uri.https(host, path, <String, String>{
      'key': webServiceKey,
      'location':
          '${longitude.toStringAsFixed(6)},${latitude.toStringAsFixed(6)}',
      'keywords': trimmed,
      'radius': '$radiusMeters',
      'page': '$page',
      'offset': '${offset.clamp(1, maxOffset)}',
      'extensions': 'all',
      'output': 'JSON',
    });

    final requestClient = client ?? http.Client();
    try {
      final response = await requestClient.get(uri).timeout(timeout);
      if (response.statusCode != 200) {
        throw AmapPlaceFailure(
          AmapPlaceFailureKind.service,
          detail: 'http ${response.statusCode}',
        );
      }
      return parseAmapPlaces(
        jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true)),
      );
    } on TimeoutException {
      throw const AmapPlaceFailure(AmapPlaceFailureKind.timeout);
    } on AmapPlaceFailure {
      rethrow;
    } on FormatException catch (error) {
      throw AmapPlaceFailure(AmapPlaceFailureKind.contract, detail: '$error');
    } on Object catch (error) {
      throw AmapPlaceFailure(AmapPlaceFailureKind.connection, detail: '$error');
    } finally {
      if (client == null) requestClient.close();
    }
  }

  /// 按**城市**检索机构（`restapi.amap.com/v3/place/text`）：整座城市范围内按关键词找，
  /// 不受周边检索 50km 半径上限约束（用户口径 2026-09-21：宠物训练机构要「全城市
  /// 100 公里之内」，周边检索在市区外/远郊必然漏）。
  ///
  /// - [city] 由逆地理编码拿到的城市名（高德也接受 citycode / adcode）；
  /// - `citylimit=true` 把结果锁在这座城市里，避免关键词命中外地同名机构；
  /// - 不带 `location` 排序偏置：**距离由调用方用自己的定位真算**——文本检索的 POI
  ///   本来就不带 `distance` 字段（那是周边检索专有的），所以调用方要么能算距离，
  ///   要么接受「没有距离」，绝不拿别处的值凑。
  Future<List<AmapPlace>> searchCityText({
    required String city,
    required String keywords,
    int page = 1,
    int offset = defaultTextOffset,
  }) async {
    final trimmedCity = city.trim();
    final trimmed = keywords.trim();
    if (trimmedCity.isEmpty || trimmed.isEmpty) return const <AmapPlace>[];
    // 地图能力关闭（默认关、失败关）：直接返回空列表，不构造请求。
    if (!enabled) return const <AmapPlace>[];
    // Web 端不直连高德：key 会暴露在浏览器请求里，且 CORS 行为不可控（与逆地理一致）。
    if (kIsWeb) return const <AmapPlace>[];

    final uri = Uri.https(host, textPath, <String, String>{
      'key': webServiceKey,
      'keywords': trimmed,
      'city': trimmedCity,
      'citylimit': 'true',
      'page': '$page',
      'offset': '${offset.clamp(1, maxOffset)}',
      'extensions': 'all',
      'output': 'JSON',
    });

    final requestClient = client ?? http.Client();
    try {
      final response = await requestClient.get(uri).timeout(timeout);
      if (response.statusCode != 200) {
        throw AmapPlaceFailure(
          AmapPlaceFailureKind.service,
          detail: 'http ${response.statusCode}',
        );
      }
      return parseAmapPlaces(
        jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true)),
      );
    } on TimeoutException {
      throw const AmapPlaceFailure(AmapPlaceFailureKind.timeout);
    } on AmapPlaceFailure {
      rethrow;
    } on FormatException catch (error) {
      throw AmapPlaceFailure(AmapPlaceFailureKind.contract, detail: '$error');
    } on Object catch (error) {
      throw AmapPlaceFailure(AmapPlaceFailureKind.connection, detail: '$error');
    } finally {
      if (client == null) requestClient.close();
    }
  }
}

/// 解析高德检索响应（周边 / 全城文本同一套 POI 结构）；结构与预期不符时抛
/// [AmapPlaceFailure]（contract）。
List<AmapPlace> parseAmapPlaces(Object? body) {
  if (body is! Map) {
    throw const AmapPlaceFailure(
      AmapPlaceFailureKind.contract,
      detail: 'body is not a json object',
    );
  }
  final status = _text(body['status']);
  if (status != '1') {
    final infoCode = _text(body['infocode']);
    throw AmapPlaceFailure(
      _failureKindForInfoCode(infoCode),
      infoCode: infoCode,
      detail: _text(body['info']),
    );
  }
  final pois = body['pois'];
  if (pois == null) return const <AmapPlace>[];
  if (pois is! List) {
    throw const AmapPlaceFailure(
      AmapPlaceFailureKind.contract,
      detail: 'pois is not a list',
    );
  }

  final places = <AmapPlace>[];
  for (final poi in pois) {
    if (poi is! Map) continue;
    final name = _text(poi['name']);
    // 没有名字的条目无法展示，直接跳过；坐标/电话缺失仍保留（不猜值）。
    if (name.isEmpty) continue;
    final id = _text(poi['id']);
    final coordinate = _coordinate(_text(poi['location']));
    final bizExt = poi['biz_ext'];
    final business = bizExt is Map ? bizExt : const <Object?, Object?>{};
    final openTime = _text(business['opentime2']);
    places.add(
      AmapPlace(
        id: id.isEmpty ? name : id,
        name: name,
        address: _text(poi['address']),
        phones: _phones(poi['tel']),
        latitude: coordinate?.latitude,
        longitude: coordinate?.longitude,
        distanceMeters: int.tryParse(_text(poi['distance'])),
        rating: double.tryParse(_text(business['rating'])),
        cost: double.tryParse(_text(business['cost'])),
        openTime: openTime.isEmpty ? _text(business['open_time']) : openTime,
        type: _text(poi['type']),
        tags: _tags(poi),
        businessArea: _text(poi['business_area']),
        cityName: _text(poi['cityname']),
        districtName: _text(poi['adname']),
        photos: _photos(poi['photos']),
        groupbuyCount: int.tryParse(_text(poi['groupbuy_num'])) ?? 0,
        discountCount: int.tryParse(_text(poi['discount_num'])) ?? 0,
      ),
    );
  }
  return List<AmapPlace>.unmodifiable(places);
}

AmapPlaceFailureKind _failureKindForInfoCode(String infoCode) =>
    switch (infoCode) {
      // 日调用量超限 / QPS 超限 / 账号余额不足。
      '10003' || '10004' || '10044' => AmapPlaceFailureKind.quotaLimited,
      // key 无效或过期 / 未开通该服务 / IP 或域名白名单不匹配。
      '10001' ||
      '10002' ||
      '10005' ||
      '10006' ||
      '10007' ||
      '10009' => AmapPlaceFailureKind.unauthorized,
      _ => AmapPlaceFailureKind.service,
    };

/// 高德会把「没有值」写成空串或空数组 `[]`，统一归一化成空串。
String _text(Object? value) {
  if (value is String) {
    final trimmed = value.trim();
    return trimmed == '[]' ? '' : trimmed;
  }
  if (value is num || value is bool) return '$value';
  if (value is List) {
    for (final item in value) {
      final text = _text(item);
      if (text.isNotEmpty) return text;
    }
  }
  return '';
}

/// 门店电话：高德用 `;` 分隔多个号码，也可能是空串或空数组。
List<String> _phones(Object? value) {
  final List<String> raw;
  if (value is String) {
    raw = value.split(';');
  } else if (value is List) {
    raw = value.whereType<String>().toList(growable: false);
  } else {
    raw = const <String>[];
  }
  final phones = <String>[];
  for (final item in raw) {
    final phone = item.trim();
    if (phone.isEmpty || phone == '[]' || phones.contains(phone)) continue;
    phones.add(phone);
  }
  return List<String>.unmodifiable(phones);
}

/// 门店标签：`keytag` 是主标签字符串，`tag` 可能带一组补充标签（常为空数组）。
List<String> _tags(Map<Object?, Object?> poi) {
  final tags = <String>[];
  for (final value in <Object?>[poi['keytag'], poi['tag']]) {
    final raw = value is List ? value : <Object?>[value];
    for (final item in raw) {
      final tag = _text(item);
      if (tag.isEmpty || tags.contains(tag)) continue;
      tags.add(tag);
    }
  }
  return List<String>.unmodifiable(tags);
}

/// 门店相册：高德返回 `[{title, url}]`，无图时是空数组。
List<String> _photos(Object? value) {
  if (value is! List) return const <String>[];
  final photos = <String>[];
  for (final item in value) {
    if (item is! Map) continue;
    final url = _text(item['url']);
    if (url.isEmpty || photos.contains(url)) continue;
    photos.add(url);
  }
  return List<String>.unmodifiable(photos);
}

/// 高德坐标串是 `经度,纬度`（GCJ-02）；解析不出时返回 null。
({double latitude, double longitude})? _coordinate(String value) {
  final parts = value.split(',');
  if (parts.length != 2) return null;
  final longitude = double.tryParse(parts[0].trim());
  final latitude = double.tryParse(parts[1].trim());
  if (longitude == null || latitude == null) return null;
  return (latitude: latitude, longitude: longitude);
}
