import 'package:coordtransform_dart/coordtransform_dart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/infrastructure_providers.dart';
import '../app/providers/pet_food_buy_store_providers.dart';
import '../store_task/nearby_store_models.dart';
import 'pet_food_buy_store_models.dart';

/// 「去哪买」补全展示资料用的高德检索关键词：与护理页「附近门店」同一类商家。
///
/// 高德只用来补电话 / 营业时间 / 门店图 / 评分，**不新增门店行**：表的真源是服务端的
/// 购买门店目录（`buy_store`），纯高德商家不进这张表。
const String petFoodBuyStoreSearchKeyword = '宠物店';

enum PetFoodBuyStoresStatus { idle, loading, ready, error }

/// 「去哪买」门店列表状态（不可变，AGENTS §12）。
///
/// [failure] 只用于诊断：页面按 §38 统一展示「附近门店暂时打不开，稍后再试」，
/// 不把服务端错误码或原始文案暴露给用户。
final class PetFoodBuyStoresState {
  const PetFoodBuyStoresState({
    this.status = PetFoodBuyStoresStatus.idle,
    this.stores = const <NearbyStore>[],
    this.failure,
  });

  static const PetFoodBuyStoresState initial = PetFoodBuyStoresState();

  final PetFoodBuyStoresStatus status;

  /// 服务端购买门店 + 同名高德资料合并后的行；顺序沿用服务端返回的距离 / 运营顺序。
  final List<NearbyStore> stores;

  final Object? failure;

  PetFoodBuyStoresState copyWith({
    PetFoodBuyStoresStatus? status,
    List<NearbyStore>? stores,
    Object? failure,
    bool clearFailure = false,
  }) {
    return PetFoodBuyStoresState(
      status: status ?? this.status,
      stores: stores ?? this.stores,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }
}

/// 「能不能吃 · 去哪买」门店列表控制器。
///
/// 取数顺序（与护理页「附近门店」同一套口径）：
/// 1. 手机定位（WGS84）先转 GCJ-02，再带上去请求服务端购买门店目录——服务端按同一
///    坐标系算距离并按距离升序返回；客户端不再自己重算距离，避免两套口径（§56）；
/// 2. 服务端有门店时才发起高德周边检索（关键词 [petFoodBuyStoreSearchKeyword]），
///    用同名商家补电话 / 营业时间 / 门店图 / 评分；
/// 3. 服务端没有门店时**不发高德检索**，直接收口成空态（纯高德商家不进表）。
///
/// generation + dispose 守卫防止过期写入（AGENTS §14）：切页或重新定位后，旧请求回来
/// 不会覆盖新结果。
final class PetFoodBuyStoresNotifier extends Notifier<PetFoodBuyStoresState> {
  int _generation = 0;
  bool _disposed = false;

  @override
  PetFoodBuyStoresState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
    });
    return PetFoodBuyStoresState.initial;
  }

  /// 按手机定位（WGS84）重新拉取「去哪买」门店列表；重复调用以最后一次为准。
  Future<void> load({
    required double latitude,
    required double longitude,
  }) async {
    if (_disposed) return;
    final generation = ++_generation;
    state = state.copyWith(
      status: PetFoodBuyStoresStatus.loading,
      clearFailure: true,
    );

    // 高德只理解 GCJ-02；服务端门店坐标（`buy_store.latitude/longitude`）也是 GCJ-02。
    final point = CoordinateTransformUtil.wgs84ToGcj02(longitude, latitude);
    final List<PetFoodBuyStore> catalog;
    try {
      catalog = await ref
          .read(petFoodBuyStoreApiProvider)
          .listStores(latitude: point[1], longitude: point[0]);
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      state = PetFoodBuyStoresState(
        status: PetFoodBuyStoresStatus.error,
        stores: state.stores,
        failure: error,
      );
      return;
    }
    if (_disposed || generation != _generation) return;
    if (catalog.isEmpty) {
      // 附近没有合作门店：不发高德检索（纯高德商家不进表），直接收口成空态。
      state = const PetFoodBuyStoresState(status: PetFoodBuyStoresStatus.ready);
      return;
    }

    final search = ref.read(
      nearbyStoreSearchProvider(petFoodBuyStoreSearchKeyword).notifier,
    );
    await search.search(latitude: latitude, longitude: longitude);
    if (_disposed || generation != _generation) return;
    final places = ref
        .read(nearbyStoreSearchProvider(petFoodBuyStoreSearchKeyword))
        .places;
    state = PetFoodBuyStoresState(
      status: PetFoodBuyStoresStatus.ready,
      stores: buildPetFoodBuyStores(stores: catalog, places: places),
    );
  }
}
