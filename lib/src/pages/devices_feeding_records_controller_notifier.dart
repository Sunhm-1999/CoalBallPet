// 喂食记录控制器：按 license 分页拉取 + 全部/计划/手动筛选。
//
// 数据来源：`GET/POST /furball_home/devices/items/{license}/feeding_records`
// （契约见 `docs/喂食记录后端接口需求提示词.md`）。页面只消费状态，
// 不直接调用 API；未装配真实数据源（演示/预览）时走本地 Mock。

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_repository.dart';
import '../device/feeding_record_models.dart';
import '../device/feeding_record_repository.dart';
import '../network/api_transport_types.dart';

const _pageSize = 20;

final class FeedingRecordsState {
  const FeedingRecordsState({
    this.kind,
    this.records = const <FeedingRecord>[],
    this.total = 0,
    this.page = 1,
    this.loading = false,
    this.loadingMore = false,
    this.failure,
    this.loadMoreFailure,
    this.loaded = false,
  });

  /// 当前筛选：null 表示「全部」。
  final FeedingRecordKind? kind;

  final List<FeedingRecord> records;
  final int total;
  final int page;

  /// 首屏 / 切换筛选的加载中（列表整体替换）。
  final bool loading;

  /// 加载更多进行中。
  final bool loadingMore;

  /// 首屏 / 切换筛选失败；列表非空时保留旧值不清空。
  final DeviceFailure? failure;

  /// 加载更多失败（已有列表时只在列表末尾提示重试）。
  final DeviceFailure? loadMoreFailure;

  /// 是否完成过一次成功加载（用于区分「加载中」与「空列表」）。
  final bool loaded;

  bool get hasMore => page * _pageSize < total;

  bool get isEmpty => loaded && records.isEmpty;

  FeedingRecordsState copyWith({
    Object? kind = _unset,
    List<FeedingRecord>? records,
    int? total,
    int? page,
    bool? loading,
    bool? loadingMore,
    Object? failure = _unset,
    Object? loadMoreFailure = _unset,
    bool? loaded,
  }) {
    return FeedingRecordsState(
      kind: identical(kind, _unset) ? this.kind : kind as FeedingRecordKind?,
      records: records == null
          ? this.records
          : List<FeedingRecord>.unmodifiable(records),
      total: total ?? this.total,
      page: page ?? this.page,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as DeviceFailure?,
      loadMoreFailure: identical(loadMoreFailure, _unset)
          ? this.loadMoreFailure
          : loadMoreFailure as DeviceFailure?,
      loaded: loaded ?? this.loaded,
    );
  }

  static const Object _unset = Object();
}

final class FeedingRecordsControllerNotifier
    extends Notifier<FeedingRecordsState> {
  FeedingRecordsControllerNotifier(this.license);

  /// 设备物理标识（不是 deviceId）；预览/演示态可能为空字符串。
  final String license;

  RequestCancellation? _cancellation;
  int _generation = 0;
  bool _disposed = false;
  bool _requested = false;

  @override
  FeedingRecordsState build() {
    // build() 只登记释放逻辑，不发业务请求。
    ref.onDispose(() {
      _disposed = true;
      _cancellation?.cancel();
    });
    return const FeedingRecordsState();
  }

  /// 进入记录页加载一次；重复调用忽略（重试走 [refresh]）。
  Future<void> load() async {
    if (_requested) return;
    _requested = true;
    await _fetchFirstPage();
  }

  /// 强制重新拉取第一页（失败重试 / 手动喂食上报成功后刷新）。
  Future<void> refresh() async {
    _requested = true;
    await _fetchFirstPage();
  }

  /// 切换类型筛选（全部 / 计划喂食 / 手动喂食）并重拉第一页。
  ///
  /// 2026-11-11 用户口径（逐字）：「为啥在全部、计划喂食和手动喂食之间来回切换，还是会
  /// 闪一下那个正在加载喂食记录那个模块，就在切换模块下面」——切换时**不再清空**已有
  /// 列表（原先是 `records: [] / total: 0`，页面因此先变成「正在加载」占位再出数据，
  /// 看着就是闪一下）；旧列表原地保留，新一页回来直接整体替换。
  Future<void> selectKind(FeedingRecordKind? kind) async {
    if (state.kind == kind && state.loaded) return;
    _requested = true;
    state = state.copyWith(
      kind: kind,
      page: 1,
      loaded: false,
      failure: null,
      loadMoreFailure: null,
    );
    await _fetchFirstPage();
  }

  /// 加载下一页（成功后在列表末尾追加）。
  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    final repository = _repository;
    if (repository == null) return;
    final generation = _generation;
    state = state.copyWith(loadingMore: true, loadMoreFailure: null);
    final result = await repository.getRecords(
      license: license.trim(),
      kind: state.kind,
      page: state.page + 1,
      pageSize: _pageSize,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case DeviceSucceeded<FeedingRecordPage>(:final value):
        state = state.copyWith(
          records: <FeedingRecord>[...state.records, ...value.records],
          total: value.total,
          page: value.page,
          loadingMore: false,
        );
      case DeviceFailed<FeedingRecordPage>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) {
          state = state.copyWith(loadingMore: false);
          return;
        }
        state = state.copyWith(loadingMore: false, loadMoreFailure: failure);
    }
  }

  Future<void> _fetchFirstPage() async {
    final repository = _repository;
    if (repository == null) {
      // 没有装配真实数据源（预览 / 显式 demo）：不发请求，也不把页面永远留在
      // 「正在加载」——按「已加载、无记录」收口，页面展示空态。
      state = state.copyWith(loading: false, loaded: true);
      return;
    }
    final generation = ++_generation;
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    state = state.copyWith(loading: true, failure: null, loadMoreFailure: null);
    final result = await repository.getRecords(
      license: license.trim(),
      kind: state.kind,
      page: 1,
      pageSize: _pageSize,
      cancellation: cancellation,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case DeviceSucceeded<FeedingRecordPage>(:final value):
        state = state.copyWith(
          records: value.records,
          total: value.total,
          page: value.page,
          loading: false,
          loaded: true,
        );
      case DeviceFailed<FeedingRecordPage>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) {
          state = state.copyWith(loading: false);
          return;
        }
        // 失败不清空已展示的列表，由 UI 决定展示失败提示还是旧值。
        state = state.copyWith(loading: false, failure: failure);
    }
  }

  /// 立即喂食成功后上报一次手动喂食。
  ///
  /// 真实链路写服务端、演示态写进程内本地 Mock；只写记录不下发设备，
  /// 失败不影响出粮结果（记录页下次进入/重试即可恢复）。
  Future<bool> reportManualFeed({
    required String license,
    required int portion,
    required DateTime occurredAt,
    required String idempotencyKey,
  }) async {
    final targetLicense = license.trim();
    final repository = _repository;
    // 没有真实数据源 / 空 license：不上报（服务端会判 400），也不写本地 Mock。
    if (repository == null || targetLicense.isEmpty) return false;
    final result = await repository.reportManualFeed(
      license: targetLicense,
      portion: portion,
      occurredAt: occurredAt,
      idempotencyKey: idempotencyKey,
    );
    if (_disposed) return false;
    switch (result) {
      case DeviceSucceeded<FeedingRecord>():
        // 记录页已加载时刷新，让这次喂食立刻出现在列表顶部。
        if (state.loaded) await refresh();
        return true;
      case DeviceFailed<FeedingRecord>():
        // 静默：记录上报失败只影响记录可见性，不提示、不阻断成功页。
        return false;
    }
  }

  /// 真实喂食记录数据源；未装配时返回 null（不再回退本地 Mock）。
  FeedingRecordRepository? get _repository =>
      ref.read(feedingRecordRepositoryProvider);
}

/// 按 license 区分的喂食记录分页状态。
final feedingRecordsStateProvider = NotifierProvider.autoDispose
    .family<FeedingRecordsControllerNotifier, FeedingRecordsState, String>(
      FeedingRecordsControllerNotifier.new,
    );
