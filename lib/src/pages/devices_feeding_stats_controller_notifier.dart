// 喂养统计控制器（近 7 天 / 近 30 天）。
//
// 数据来源：喂食记录统计接口（`GET .../feeding_records/stats`，DTO 解析见
// `device/feeding_stats_api.dart`）。生产链路由 `main.dart` 装配
// `RemoteFeedingStatsRepository`；未装配数据源（测试 / 显式 preview）时不发请求。
//
// 覆盖加载中 / 有数据（含真实的 0 条）/ 失败三态；没有数据源或空 license 时
// `loaded=true` 且 `report=null`，卡片与页面据此不展示假数字。

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_repository.dart';
import '../device/feeding_stats.dart';
import '../network/api_transport_types.dart';

/// 统计查询键：设备物理标识 + 窗口档位。
typedef FeedingStatsQuery = ({String license, FeedingStatsRange range});

final class FeedingStatsState {
  const FeedingStatsState({
    this.report,
    this.loading = false,
    this.failure,
    this.loaded = false,
  });

  /// 最近一次成功返回的统计报告；失败时保留旧值，不清空。
  final FeedingStatsReport? report;

  /// 是否正在请求。
  final bool loading;

  /// 最近一次失败；成功返回后清空。
  final DeviceFailure? failure;

  /// 是否完成过一次请求（含「没有数据源」这种空跑）。
  final bool loaded;

  static const initial = FeedingStatsState();

  FeedingStatsState copyWith({
    Object? report = _unset,
    bool? loading,
    Object? failure = _unset,
    bool? loaded,
  }) {
    return FeedingStatsState(
      report: identical(report, _unset)
          ? this.report
          : report as FeedingStatsReport?,
      loading: loading ?? this.loading,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as DeviceFailure?,
      loaded: loaded ?? this.loaded,
    );
  }

  static const Object _unset = Object();
}

final class FeedingStatsControllerNotifier extends Notifier<FeedingStatsState> {
  FeedingStatsControllerNotifier(this.query);

  final FeedingStatsQuery query;

  RequestCancellation? _cancellation;
  int _generation = 0;
  bool _disposed = false;
  bool _requested = false;

  @override
  FeedingStatsState build() {
    // build() 只登记释放逻辑，不发业务请求（§15）。
    ref.onDispose(() {
      _disposed = true;
      _cancellation?.cancel();
    });
    return FeedingStatsState.initial;
  }

  /// 进入页面加载一次；重复调用忽略（重试 / 切窗口走 [refresh]）。
  Future<void> load() async {
    if (_requested) return;
    _requested = true;
    await _fetch();
  }

  /// 强制重新拉取（失败重试 / 手动喂食写入之后）。
  Future<void> refresh() async {
    _requested = true;
    await _fetch();
  }

  Future<void> _fetch() async {
    final repository = ref.read(feedingStatsRepositoryProvider);
    final license = query.license.trim();
    // 没有装配统计源 / 空 license：不发请求，页面不展示统计。
    if (repository == null || license.isEmpty) {
      state = const FeedingStatsState(loaded: true);
      return;
    }
    // generation + cancellation 防止旧响应覆盖新响应（§14）。
    final generation = ++_generation;
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    state = state.copyWith(loading: true, failure: null);
    final result = await repository.getReport(
      license: license,
      range: query.range,
      cancellation: cancellation,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case DeviceSucceeded<FeedingStatsReport>(:final value):
        state = FeedingStatsState(report: value, loaded: true);
      case DeviceFailed<FeedingStatsReport>(failure: final failed):
        if (failed.kind == DeviceFailureKind.cancelled) {
          state = state.copyWith(loading: false);
          return;
        }
        state = state.copyWith(loading: false, failure: failed, loaded: true);
    }
  }
}

/// 按（license, 窗口）区分的喂养统计状态。
final feedingStatsStateProvider = NotifierProvider.autoDispose
    .family<
      FeedingStatsControllerNotifier,
      FeedingStatsState,
      FeedingStatsQuery
    >(FeedingStatsControllerNotifier.new);
