// 今日喂食计划执行记录：只拉 `kind=PLAN` 的喂食记录，供「今日吃播」时间轴
// 判断每条计划是否执行过、什么时候执行。
//
// 与喂食记录页的 `feedingRecordsStateProvider` 分开：记录页可按「手动 / 计划」
// 筛选，直接复用那份状态会在用户切到「手动」后把计划行误判成未执行。这里固定
// 只取计划记录，并一次取满一页（服务端上限 100）。

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_repository.dart';
import '../device/feeding_record_models.dart';
import '../network/api_transport_types.dart';

const _pageSize = 100;

final class FeederPlanRecordsState {
  const FeederPlanRecordsState({
    this.records = const <FeedingRecord>[],
    this.loading = false,
    this.loaded = false,
    this.failure,
  });

  final List<FeedingRecord> records;

  /// 是否正在请求。
  final bool loading;

  /// 是否完成过一次成功加载（用于区分「加载中」与「今天没有计划记录」）。
  final bool loaded;

  /// 最近一次失败；成功返回后清空。
  final DeviceFailure? failure;

  FeederPlanRecordsState copyWith({
    List<FeedingRecord>? records,
    bool? loading,
    bool? loaded,
    Object? failure = _unset,
  }) {
    return FeederPlanRecordsState(
      records: records == null
          ? this.records
          : List<FeedingRecord>.unmodifiable(records),
      loading: loading ?? this.loading,
      loaded: loaded ?? this.loaded,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as DeviceFailure?,
    );
  }

  static const Object _unset = Object();
}

final class FeederPlanRecordsControllerNotifier
    extends Notifier<FeederPlanRecordsState> {
  FeederPlanRecordsControllerNotifier(this.license);

  /// 设备物理标识（不是 deviceId）；预览/演示态可能为空字符串。
  final String license;

  RequestCancellation? _cancellation;
  int _generation = 0;
  bool _disposed = false;
  bool _requested = false;

  @override
  FeederPlanRecordsState build() {
    // build() 只登记释放逻辑，不发业务请求。
    ref.onDispose(() {
      _disposed = true;
      _cancellation?.cancel();
    });
    return const FeederPlanRecordsState();
  }

  /// 首次进入详情时加载一次；重复调用忽略。
  Future<void> load() async {
    if (_requested) return;
    _requested = true;
    await _fetch();
  }

  /// 强制重新拉取（下拉刷新 / 「喂食计划」页关闭后同步计划行）。
  ///
  /// 刷新期间保留已有记录（`loaded` 不清零），计划行不会先闪回「待同步」。
  Future<void> refresh() async {
    _requested = true;
    await _fetch();
  }

  Future<void> _fetch() async {
    final target = license.trim();
    final repository = ref.read(feedingRecordRepositoryProvider);
    if (repository == null || target.isEmpty) {
      // 没有装配真实数据源 / 空 license：不发请求，计划行保持「待同步」，
      // 不把「查不到记录」误判成「计划没执行」。
      state = state.copyWith(loading: false);
      return;
    }
    final generation = ++_generation;
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    state = state.copyWith(loading: true, failure: null);
    final result = await repository.getRecords(
      license: target,
      kind: FeedingRecordKind.plan,
      page: 1,
      pageSize: _pageSize,
      cancellation: cancellation,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case DeviceSucceeded<FeedingRecordPage>(:final value):
        state = state.copyWith(
          records: value.records,
          loading: false,
          loaded: true,
        );
      case DeviceFailed<FeedingRecordPage>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) {
          state = state.copyWith(loading: false);
          return;
        }
        state = state.copyWith(loading: false, failure: failure);
    }
  }
}

/// 按 license 区分的今日计划执行记录。
final feederPlanRecordsStateProvider = NotifierProvider.autoDispose
    .family<
      FeederPlanRecordsControllerNotifier,
      FeederPlanRecordsState,
      String
    >(FeederPlanRecordsControllerNotifier.new);
