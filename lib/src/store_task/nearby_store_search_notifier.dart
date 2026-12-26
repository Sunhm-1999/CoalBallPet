import 'package:coordtransform_dart/coordtransform_dart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/infrastructure_providers.dart';
import 'amap_place_api.dart';

enum NearbyStoreSearchStatus { idle, loading, ready, error }

/// 附近门店检索状态（不可变，AGENTS §12）。
///
/// [failure] 只用于诊断与聚焦测试：页面按 §38 统一展示「门店信息暂时打不开」，
/// 不把高德的服务端文本或错误码暴露给用户。
final class NearbyStoreSearchState {
  const NearbyStoreSearchState({
    this.status = NearbyStoreSearchStatus.idle,
    this.places = const <AmapPlace>[],
    this.failure,
  });

  static const NearbyStoreSearchState initial = NearbyStoreSearchState();

  final NearbyStoreSearchStatus status;

  /// 高德周边商家（按距离由近到远，由高德返回顺序决定）。
  final List<AmapPlace> places;

  final AmapPlaceFailure? failure;

  bool get hasLoaded => status == NearbyStoreSearchStatus.ready;

  NearbyStoreSearchState copyWith({
    NearbyStoreSearchStatus? status,
    List<AmapPlace>? places,
    AmapPlaceFailure? failure,
    bool clearFailure = false,
  }) {
    return NearbyStoreSearchState(
      status: status ?? this.status,
      places: places ?? this.places,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }
}

/// 「附近门店」的高德周边检索控制器。
///
/// 关键词是 family 参数：同一关键词的护理项（如「梳毛」与「剪指甲」都用宠物美容）
/// 共享一次检索结果，翻页回来不重复请求。检索语义：
/// - 入参是手机定位（WGS84），内部转 GCJ-02 后交给高德（与门店任务坐标同源）；
/// - 失败时保留上一次的成功结果（旧列表继续可看可拨号），只记录失败分类；
/// - generation + dispose 守卫防止过期写入（AGENTS §14）。
final class NearbyStoreSearchNotifier extends Notifier<NearbyStoreSearchState> {
  NearbyStoreSearchNotifier(this.keywords);

  /// 高德检索关键词（多个关键词用 `|` 分隔，由 `amapNearbyKeywordsFor` 提供）。
  final String keywords;

  int _generation = 0;
  bool _disposed = false;

  @override
  NearbyStoreSearchState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
    });
    return NearbyStoreSearchState.initial;
  }

  /// 以手机定位为中心检索附近商家；重复调用以最后一次为准。
  Future<void> search({
    required double latitude,
    required double longitude,
  }) async {
    if (_disposed) return;
    final generation = ++_generation;
    state = state.copyWith(
      status: NearbyStoreSearchStatus.loading,
      clearFailure: true,
    );

    // 高德只接受 GCJ-02；CoordinateTransformUtil 返回 [经度, 纬度]。
    final center = CoordinateTransformUtil.wgs84ToGcj02(longitude, latitude);
    try {
      final places = await ref
          .read(amapPlaceApiProvider)
          .searchAround(
            latitude: center[1],
            longitude: center[0],
            keywords: keywords,
          );
      if (_disposed || generation != _generation) return;
      state = NearbyStoreSearchState(
        status: NearbyStoreSearchStatus.ready,
        places: places,
      );
    } on AmapPlaceFailure catch (failure) {
      if (_disposed || generation != _generation) return;
      final kept = state.places;
      state = NearbyStoreSearchState(
        status: kept.isEmpty
            ? NearbyStoreSearchStatus.error
            : NearbyStoreSearchStatus.ready,
        places: kept,
        failure: failure,
      );
    }
  }
}
