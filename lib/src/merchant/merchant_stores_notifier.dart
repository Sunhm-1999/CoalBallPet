import 'package:coordtransform_dart/coordtransform_dart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/infrastructure_providers.dart';
import '../app/providers/merchant_providers.dart';
import 'merchant_failure.dart';
import 'merchant_models.dart';

/// 附近门店列表的加载阶段。
///
/// [locating] 与 [loading] 分开：前者在等系统定位（可能弹权限），后者在等门店
/// 接口；两者文案不同，合成一个「加载中」会让用户以为网络卡住（AGENTS §38）。
enum MerchantStoresPhase { idle, locating, loading, ready, error }

/// 附近门店列表的唯一状态（类别 / 标签 / 排序 / 定位 / 分页 / 失败）。
///
/// 不可变，集合 `List.unmodifiable`（AGENTS §12）；页面只读这一份，不自己留副本。
final class MerchantStoresState {
  const MerchantStoresState({
    this.phase = MerchantStoresPhase.idle,
    this.categories = const <MerchantCategory>[],
    this.stores = const <MerchantStore>[],
    this.availableStoreTags = const <String>[],
    this.selectedStoreTag = '',
    this.selectedCategoryCode = 0,
    this.sort = MerchantSort.distance,
    this.total = 0,
    this.page = 0,
    this.pageSize = MerchantStoresNotifier.pageSize,
    this.loadingMore = false,
    this.loadMoreFailed = false,
    this.failure,
    this.locationDenied = false,
    this.city = '',
    this.latitude,
    this.longitude,
  });

  static const MerchantStoresState initial = MerchantStoresState();

  final MerchantStoresPhase phase;
  final List<MerchantCategory> categories;
  final List<MerchantStore> stores;

  /// 已加载门店里出现过的门店能力标签（去重保序），用于筛选条。
  /// 只增不减：切换标签后列表可能只剩命中项，筛选条不能因此消失。
  final List<String> availableStoreTags;

  /// 当前选中的门店标签；空串 = 全部标签。
  final String selectedStoreTag;

  /// 当前类目；0 = 全部（契约 §3.1）。
  final int selectedCategoryCode;
  final MerchantSort sort;
  final int total;
  final int page;
  final int pageSize;
  final bool loadingMore;
  final bool loadMoreFailed;

  /// 首屏 / 刷新的失败分类；`null` 表示没有失败。
  final MerchantFailureKind? failure;

  /// 定位没拿到（拒绝权限 / 服务关闭 / 非移动端），页面据此给「按城市找店」。
  final bool locationDenied;

  /// 未定位时用户选的城市；空串表示「没有城市兜底」。
  final String city;

  /// 当前用于查询的 GCJ-02 坐标；`null` 表示走城市口径（门店详情也用它算距离）。
  final double? latitude;
  final double? longitude;

  bool get isLoading => phase == MerchantStoresPhase.loading;
  bool get isLocating => phase == MerchantStoresPhase.locating;
  bool get hasError => phase == MerchantStoresPhase.error;
  bool get isEmpty => phase == MerchantStoresPhase.ready && stores.isEmpty;

  /// 是否按城市展示（此时服务端不算距离，卡上不显示距离）。
  bool get usesCity => city.isNotEmpty;

  bool get hasMore => page > 0 && page * pageSize < total;

  MerchantStoresState copyWith({
    MerchantStoresPhase? phase,
    List<MerchantCategory>? categories,
    List<MerchantStore>? stores,
    List<String>? availableStoreTags,
    String? selectedStoreTag,
    int? selectedCategoryCode,
    MerchantSort? sort,
    int? total,
    int? page,
    int? pageSize,
    bool? loadingMore,
    bool? loadMoreFailed,
    MerchantFailureKind? failure,
    bool clearFailure = false,
    bool? locationDenied,
    String? city,
    double? latitude,
    double? longitude,
    bool clearLocation = false,
  }) {
    return MerchantStoresState(
      phase: phase ?? this.phase,
      categories: categories ?? this.categories,
      stores: stores ?? this.stores,
      availableStoreTags: availableStoreTags ?? this.availableStoreTags,
      selectedStoreTag: selectedStoreTag ?? this.selectedStoreTag,
      selectedCategoryCode: selectedCategoryCode ?? this.selectedCategoryCode,
      sort: sort ?? this.sort,
      total: total ?? this.total,
      page: page ?? this.page,
      pageSize: pageSize ?? this.pageSize,
      loadingMore: loadingMore ?? this.loadingMore,
      loadMoreFailed: loadMoreFailed ?? this.loadMoreFailed,
      failure: clearFailure ? null : (failure ?? this.failure),
      locationDenied: locationDenied ?? this.locationDenied,
      city: city ?? this.city,
      latitude: clearLocation ? null : (latitude ?? this.latitude),
      longitude: clearLocation ? null : (longitude ?? this.longitude),
    );
  }
}

/// 附近门店列表控制器：定位、类目、门店标签、排序、首屏与分页。
///
/// 只依赖 `MerchantApi`（页面不直接拼 HTTP，AGENTS §36）与共享定位
/// [phoneLocationProvider]（与护理「附近门店」同一条定位链路，§9）。
/// 每次请求带 generation 快照，旧请求晚到不覆盖新一轮（§14）；
/// 坐标一律先由 WGS84 转 **GCJ-02** 再发给服务端（契约 §2「定位」）。
final class MerchantStoresNotifier extends Notifier<MerchantStoresState> {
  static const int pageSize = 20;

  int _generation = 0;
  bool _disposed = false;
  bool _categoriesLoaded = false;

  /// 最近一次解析到的 GCJ-02 坐标；为空表示当前是「城市模式」。
  double? _latitude;
  double? _longitude;

  @override
  MerchantStoresState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
    });
    return MerchantStoresState.initial;
  }

  /// 首次进入：先定位，再拉类目与第一页。
  ///
  /// 类目**一律从「全部」（code = 0）开始**：2026-11-18 用户口径（逐字）「为啥进入
  /// 附近门店页面，加载完成后，默认选择的是洗澡分签，应该是全部呀」——此前入口会把
  /// 护理项名带进来做类目预选（例如从「洗澡美容」笔记进来就选中洗澡），现在不再预选，
  /// 用户想筛自己点。
  Future<void> load({bool refreshLocation = false}) async {
    final generation = ++_generation;
    state = state.copyWith(
      phase: MerchantStoresPhase.locating,
      loadingMore: false,
      loadMoreFailed: false,
      clearFailure: true,
    );
    // 首次进入**不弹**系统定位权限框（2026-12-03 收敛口径，与全 App 其它页面一致）：
    // 页面进入、Tab 切换这类被动链路只做静默检查（vivo 审核场景 7）。没有坐标时
    // 页面落到「定位服务暂不可用 + 去开启」空态，用户点该按钮才走授权（见
    // `merchant_stores_page.dart` 的 `_enableLocation`），授权成功直接重新定位。
    // 权限已授予时静默检查同样拿得到坐标，进页即有列表。
    final located = await _resolveLocation(
      force: refreshLocation,
      requestPermission: false,
    );
    if (_disposed || generation != _generation) return;
    if (!located) {
      // 没有坐标也没有城市：停在「定位不可用」，由页面让用户输城市。
      if (state.city.isEmpty) {
        state = state.copyWith(
          phase: MerchantStoresPhase.ready,
          stores: const <MerchantStore>[],
          total: 0,
          page: 0,
          locationDenied: true,
        );
        return;
      }
    }
    await _ensureCategories(generation);
    if (_disposed || generation != _generation) return;
    // 不按入口护理项预选类目：保持初始的 0 = 全部。
    await _fetchFirstPage(generation);
  }

  /// 下拉刷新 / 失败重试：保留类目、排序与定位，只重拉第一页。
  ///
  /// 没有坐标也没有城市时会回到 [load]：该路径同样**不申请**系统定位权限，
  /// 下拉刷新不是「我要授权」的明确意图，授权入口只留空态里的「去开启」。
  Future<void> refresh() async {
    final generation = ++_generation;
    state = state.copyWith(clearFailure: true, loadMoreFailed: false);
    if (_latitude == null && _longitude == null && state.city.isEmpty) {
      await load(refreshLocation: true);
      return;
    }
    await _fetchFirstPage(generation);
  }

  /// 重新定位（定位行「重新定位」、从系统设置返回时用）。
  ///
  /// [requestPermission] 默认 true（用户主动动作可以弹系统授权框）。从设置页返回
  /// 属于被动恢复，传 false：只静默检查，用户在设置里没开定位就停在空态，
  /// 不在回前台的瞬间再弹一次系统框。
  Future<void> refreshLocation({bool requestPermission = true}) async {
    final generation = ++_generation;
    state = state.copyWith(
      phase: MerchantStoresPhase.locating,
      clearFailure: true,
    );
    final located = await _resolveLocation(
      force: true,
      requestPermission: requestPermission,
    );
    if (_disposed || generation != _generation) return;
    if (!located && state.city.isEmpty) {
      state = state.copyWith(
        phase: MerchantStoresPhase.ready,
        locationDenied: true,
        stores: const <MerchantStore>[],
        total: 0,
        page: 0,
      );
      return;
    }
    await _fetchFirstPage(generation);
  }

  /// 切类目：带新 `categoryCode` 重新从第一页请求（契约 §4.1-3）。
  Future<void> selectCategory(int code) async {
    if (code == state.selectedCategoryCode) return;
    state = state.copyWith(selectedCategoryCode: code, clearFailure: true);
    final generation = ++_generation;
    await _fetchFirstPage(generation);
  }

  /// 切门店标签：空串 = 全部标签；服务端按单个标签精确筛选。
  ///
  /// 与类目 / 排序同一套 generation 机制：旧请求晚到不会覆盖新一轮结果。
  Future<void> selectStoreTag(String tag) async {
    final normalized = tag.trim();
    if (normalized == state.selectedStoreTag) return;
    state = state.copyWith(
      selectedStoreTag: normalized,
      clearFailure: true,
      loadMoreFailed: false,
    );
    final generation = ++_generation;
    await _fetchFirstPage(generation);
  }

  /// 切排序：`DISTANCE` / `RATING`（`PRICE` 已随价格体系下线，契约 §3.2）。
  Future<void> selectSort(MerchantSort sort) async {
    if (sort == state.sort) return;
    state = state.copyWith(sort: sort, clearFailure: true);
    final generation = ++_generation;
    await _fetchFirstPage(generation);
  }

  /// 未定位时按城市找店（契约 §4.1-2）。
  Future<void> searchCity(String city) async {
    final trimmed = city.trim();
    if (trimmed.isEmpty) return;
    _latitude = null;
    _longitude = null;
    state = state.copyWith(
      city: trimmed,
      locationDenied: true,
      clearLocation: true,
    );
    final generation = ++_generation;
    // 类目字典与定位无关：`load()` 在「没坐标也没城市」时会提前返回、走不到这里，
    // 所以按城市找店这条路上必须自己补一次，否则整条类目 tab 永远不出现（契约 §4.1-3）。
    await _ensureCategories(generation);
    if (_disposed || generation != _generation) return;
    await _fetchFirstPage(generation);
  }

  /// 追加下一页；同一时刻只允许一个加载更多，失败保留已加载内容。
  Future<void> loadMore() async {
    if (state.phase != MerchantStoresPhase.ready ||
        state.loadingMore ||
        !state.hasMore) {
      return;
    }
    final generation = _generation;
    final nextPage = state.page + 1;
    state = state.copyWith(loadingMore: true, loadMoreFailed: false);
    try {
      final page = await ref
          .read(merchantApiProvider)
          .listStores(
            latitude: _latitude,
            longitude: _longitude,
            city: state.usesCity ? state.city : null,
            categoryCode: state.selectedCategoryCode,
            storeTag: state.selectedStoreTag,
            sort: state.sort,
            page: nextPage,
            pageSize: state.pageSize,
          );
      if (_disposed || generation != _generation) return;
      final seen = <String>{for (final store in state.stores) store.storeId};
      final merged = <MerchantStore>[
        ...state.stores,
        for (final store in page.stores)
          if (seen.add(store.storeId)) store,
      ];
      state = state.copyWith(
        phase: MerchantStoresPhase.ready,
        stores: List<MerchantStore>.unmodifiable(merged),
        availableStoreTags: _mergeStoreTags(
          state.availableStoreTags,
          page.stores,
        ),
        total: page.total,
        page: page.page,
        loadingMore: false,
      );
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      final kind = merchantFailureKindOf(error);
      if (kind == MerchantFailureKind.cancelled) {
        state = state.copyWith(loadingMore: false);
        return;
      }
      state = state.copyWith(loadingMore: false, loadMoreFailed: true);
    }
  }

  // ------------------------------------------------------------------ 内部

  /// 把本页门店里的能力标签并进筛选条：去重、保序、只增不减。
  ///
  /// 标签筛选生效后列表只剩命中项；如果每页都从当前列表重建，筛选条会自己消失，
  /// 用户就没法切回「全部标签」。
  List<String> _mergeStoreTags(
    List<String> current,
    List<MerchantStore> stores,
  ) {
    final merged = <String>[...current];
    final seen = current.toSet();
    for (final store in stores) {
      for (final raw in store.storeTags) {
        final tag = raw.trim();
        if (tag.isEmpty || !seen.add(tag)) continue;
        merged.add(tag);
      }
    }
    return List<String>.unmodifiable(merged);
  }

  Future<void> _fetchFirstPage(int generation) async {
    state = state.copyWith(
      phase: MerchantStoresPhase.loading,
      loadingMore: false,
      loadMoreFailed: false,
      clearFailure: true,
    );
    try {
      final page = await ref
          .read(merchantApiProvider)
          .listStores(
            latitude: _latitude,
            longitude: _longitude,
            city: state.usesCity ? state.city : null,
            categoryCode: state.selectedCategoryCode,
            storeTag: state.selectedStoreTag,
            sort: state.sort,
            page: 1,
            pageSize: state.pageSize,
          );
      if (_disposed || generation != _generation) return;
      state = state.copyWith(
        phase: MerchantStoresPhase.ready,
        stores: List<MerchantStore>.unmodifiable(page.stores),
        availableStoreTags: _mergeStoreTags(
          state.availableStoreTags,
          page.stores,
        ),
        total: page.total,
        page: page.page,
        pageSize: page.pageSize,
        locationDenied: _latitude == null && _longitude == null,
      );
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      final kind = merchantFailureKindOf(error);
      if (kind == MerchantFailureKind.cancelled) {
        state = state.copyWith(
          phase: state.stores.isEmpty
              ? MerchantStoresPhase.idle
              : MerchantStoresPhase.ready,
        );
        return;
      }
      state = state.copyWith(
        phase: MerchantStoresPhase.error,
        failure: kind,
        loadingMore: false,
      );
    }
  }

  /// 类目字典只拉一次；失败不阻塞门店列表（只有「全部」一个 tab）。
  Future<void> _ensureCategories(int generation) async {
    if (_categoriesLoaded) return;
    try {
      final catalog = await ref.read(merchantApiProvider).listCategories();
      if (_disposed || generation != _generation) return;
      _categoriesLoaded = true;
      state = state.copyWith(categories: catalog.sorted);
    } on Object {
      // 类目是增强项：拿不到就只显示「全部」，门店列表照常。
    }
  }

  /// 解析当前位置（WGS84 → GCJ-02）；成功返回 true。
  ///
  /// 复用共享的 [phoneLocationProvider]：它已经有「权限弹窗无人应答时 15s 收口」
  /// 的兜底，本模块不再自己写一套（§9）。非移动端 / 用户拒绝时返回 false。
  ///
  /// [requestPermission] 由调用方决定，默认 false（只静默检查）：
  /// * [load] / [refresh]（进入页面、下拉刷新、失败重试）→ false；
  /// * [refreshLocation]（定位行「重新定位」）→ true；从设置页返回 → false。
  ///
  /// 2026-12-03 收口：本页曾经在 [load] 里传 true（2026-11-17 用户口径「进入应该
  /// 就是获取权限」），但「进页即弹系统框」不符合「使用时申请」，商店审核有风险。
  /// 现在授权入口统一由空态「去开启」按钮触发，见 `merchant_stores_page.dart`。
  Future<bool> _resolveLocation({
    required bool force,
    bool requestPermission = false,
  }) async {
    if (!force && _latitude != null && _longitude != null) return true;
    if (!force && state.city.isNotEmpty) return false;

    final service = ref.read(activityLocationServiceProvider);
    if (!service.shouldAttemptPhoneLocation) return false;

    var snapshot = ref.read(phoneLocationProvider).value;
    if (snapshot == null) {
      await ref
          .read(phoneLocationProvider.notifier)
          .refresh(requestPermission: requestPermission);
      snapshot = ref.read(phoneLocationProvider).value;
    }
    if (snapshot == null) return false;

    // 高德 / 契约要 GCJ-02；CoordinateTransformUtil 返回 [经度, 纬度]。
    final gcj = CoordinateTransformUtil.wgs84ToGcj02(
      snapshot.longitude,
      snapshot.latitude,
    );
    _latitude = gcj[1];
    _longitude = gcj[0];
    state = state.copyWith(
      city: '',
      locationDenied: false,
      latitude: _latitude,
      longitude: _longitude,
    );
    return true;
  }
}
