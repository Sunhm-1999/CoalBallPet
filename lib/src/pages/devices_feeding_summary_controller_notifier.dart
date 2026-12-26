// 喂食器「今日喂食」汇总控制器。
//
// 数据来源：`GET /furball_home/devices/items/{license}/feeding_records/summary`
// （`device_rpc.GetFeedingRecordsSummary`，只读）。自然日边界由服务端统一业务
// 时区计算，客户端只展示 `todayCount`，不再按本地零点二次过滤。
//
// 覆盖加载中 / 有数据（含真实的 0 次）/ 加载失败三种状态：失败时保留最近一次
// 成功值，由 UI 决定展示旧值还是占位符；未装配数据源或没有 license 时不发请求。

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_repository.dart';
import '../device/feeding_record_models.dart';
import '../network/api_transport_types.dart';

final class FeedingSummaryState {
  const FeedingSummaryState({this.summary, this.loading = false, this.failure});

  /// 最近一次成功返回的当日汇总（失败时保留，不被清空）。
  final FeedingRecordSummary? summary;

  /// 是否正在请求。
  final bool loading;

  /// 最近一次失败；成功返回后清空。
  final DeviceFailure? failure;

  static const initial = FeedingSummaryState();

  /// 已拿到确定性结果（成功或失败）后才适合展示失败态。
  bool get hasLoaded => summary != null || failure != null;

  FeedingSummaryState copyWith({
    Object? summary = _unset,
    bool? loading,
    Object? failure = _unset,
  }) {
    return FeedingSummaryState(
      summary: identical(summary, _unset)
          ? this.summary
          : summary as FeedingRecordSummary?,
      loading: loading ?? this.loading,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as DeviceFailure?,
    );
  }

  static const Object _unset = Object();
}

final class FeedingSummaryControllerNotifier
    extends Notifier<FeedingSummaryState> {
  FeedingSummaryControllerNotifier(this.license);

  /// 设备物理标识（不是 deviceId）；预览态可能为空字符串。
  final String license;

  RequestCancellation? _cancellation;
  int _generation = 0;
  bool _disposed = false;
  bool _requested = false;

  @override
  FeedingSummaryState build() {
    // build() 只登记释放逻辑，不发业务请求（§15）。
    ref.onDispose(() {
      _disposed = true;
      _cancellation?.cancel();
    });
    return FeedingSummaryState.initial;
  }

  /// 进入详情页加载一次；重复调用忽略（刷新走 [refresh]）。
  Future<void> load() async {
    if (_requested) return;
    _requested = true;
    await _fetch();
  }

  /// 强制重新拉取（立即喂食写入记录后 / 功能页关闭时）。
  Future<void> refresh() async {
    _requested = true;
    await _fetch();
  }

  Future<void> _fetch() async {
    final repository = ref.read(feedingSummaryRepositoryProvider);
    // 没有装配真实数据源 / 空 license：不发请求（服务端会判 400），页面展示占位。
    if (repository == null) return;
    final trimmedLicense = license.trim();
    if (trimmedLicense.isEmpty) return;
    // generation + cancellation 防止旧响应覆盖新响应（§14）。
    final generation = ++_generation;
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    state = state.copyWith(loading: true);
    final result = await repository.getSummary(
      license: trimmedLicense,
      cancellation: cancellation,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case DeviceSucceeded<FeedingRecordSummary>(:final value):
        state = FeedingSummaryState(summary: value);
      case DeviceFailed<FeedingRecordSummary>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) return;
        state = state.copyWith(loading: false, failure: failure);
    }
  }
}

/// 按 license 区分的「今日喂食」汇总状态。
final feedingSummaryStateProvider = NotifierProvider.autoDispose
    .family<FeedingSummaryControllerNotifier, FeedingSummaryState, String>(
      FeedingSummaryControllerNotifier.new,
    );
