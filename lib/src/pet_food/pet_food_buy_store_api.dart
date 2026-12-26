import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';
import 'pet_food_buy_store_models.dart';

/// 「能不能吃 · 去哪买」线下购买门店目录接口。
///
/// Gateway 契约见 `codex/api/service_gateway_api.md` 8.36：只读目录，空结果返回
/// `{"stores":[]}` 而不是 404；门店来自平台自己维护的 `buy_store` 表，高德只在画面上
/// 补电话 / 营业时间 / 门店图，不再是列表来源。
final class PetFoodBuyStoreApi {
  const PetFoodBuyStoreApi(this._client);

  static const String storesPath = '/furball_home/orders/buy_stores';

  final AuthenticatedApiClient _client;

  /// 附近购买门店目录。
  ///
  /// 定位可选（GCJ-02）：两边同时给时服务端计算距离、按半径筛选并按距离升序返回；
  /// 未传时按运营顺序返回。`radiusMeters` / `limit` 不传表示用服务端默认值
  /// （5 公里 / 8 家），客户端不重复表达这份策略。
  Future<List<PetFoodBuyStore>> listStores({
    double? latitude,
    double? longitude,
    RequestCancellation? cancellation,
  }) async {
    final hasLocation = latitude != null && longitude != null;
    final response = await _client.getJson(
      storesPath,
      query: <String, String>{
        if (hasLocation) ...<String, String>{
          'latitude': '$latitude',
          'longitude': '$longitude',
        },
      },
      cancellation: cancellation,
    );
    final reader = JsonReader(response, lenientNumbers: true);
    return reader
        .objectList('stores')
        .map(PetFoodBuyStore.fromJson)
        .toList(growable: false);
  }
}
