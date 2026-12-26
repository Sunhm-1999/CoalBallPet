import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../first_use/first_use_repository.dart' show SecureUuidV7Generator;
import '../profile/profile_data_controller_notifier.dart';
import 'store_task_models.dart';
import 'store_task_repository.dart';

/// 门店任务数据源。
///
/// 默认 [PreviewStoreTaskRepository]：后端契约（`codex/api/service_gateway_api.md`
/// 8.26 节）尚未实现，先用预览数据源打通 UI 闭环与测试；`main.dart` 装配
/// `productionStoreTaskRepositoryProvider`，契约落地后只需把该生产 Provider
/// 从 Preview 换成 `RemoteStoreTaskRepository` 即可，页面与控制器不动。
final storeTaskRepositoryProvider = Provider<StoreTaskRepository>(
  (ref) => PreviewStoreTaskRepository(),
);

enum StoreTaskLoadStatus { loading, ready, error }

/// 门店任务区/任务详情页共享状态（不可变）。
///
/// [lastFailure] 是最近一次动作的稳定失败分类（页面据此选文案）；
/// [error] 只保留原始错误串用于诊断，不直接展示给用户（AGENTS §38）。
final class StoreTaskState {
  const StoreTaskState({
    this.status = StoreTaskLoadStatus.loading,
    this.tasks = const <StoreTask>[],
    this.balance,
    this.error,
    this.lastFailure,
    this.verifyingTaskId,
  });

  static const StoreTaskState initial = StoreTaskState();

  final StoreTaskLoadStatus status;

  /// 服务端下发的门店任务（服务端稳定顺序）。
  final List<StoreTask> tasks;

  /// 任务区同步的毛球余额；未取得快照时为 null（页面回退钱包真源）。
  final int? balance;

  final String? error;
  final StoreTaskFailureKind? lastFailure;

  /// 正在核销的任务 id（防重复提交）。
  final String? verifyingTaskId;

  bool get isBusy => verifyingTaskId != null;

  /// 快照是否已成功取得（区分「加载中」与「加载完成但无任务」）。
  bool get hasLoaded => status == StoreTaskLoadStatus.ready;

  StoreTask? taskById(String taskId) {
    for (final task in tasks) {
      if (task.taskId == taskId) return task;
    }
    return null;
  }

  StoreTaskState copyWith({
    StoreTaskLoadStatus? status,
    List<StoreTask>? tasks,
    int? balance,
    String? error,
    bool clearError = false,
    StoreTaskFailureKind? lastFailure,
    bool clearLastFailure = false,
    String? verifyingTaskId,
    bool clearVerifying = false,
  }) {
    return StoreTaskState(
      status: status ?? this.status,
      tasks: tasks ?? this.tasks,
      balance: balance ?? this.balance,
      error: clearError ? null : (error ?? this.error),
      lastFailure: clearLastFailure ? null : (lastFailure ?? this.lastFailure),
      verifyingTaskId: clearVerifying
          ? null
          : (verifyingTaskId ?? this.verifyingTaskId),
    );
  }
}

/// 一次「扫码核销」的结果：成功带服务端响应（含实际发放毛球），失败带稳定分类。
final class StoreTaskCheckInOutcome {
  const StoreTaskCheckInOutcome.succeeded(StoreTaskCheckInResult this.result)
    : failure = null;

  const StoreTaskCheckInOutcome.failed(StoreTaskFailureKind this.failure)
    : result = null;

  final StoreTaskCheckInResult? result;
  final StoreTaskFailureKind? failure;

  bool get succeeded => result != null;
}

/// 门店任务控制器：任务中心线下任务列表、任务详情页与扫码页共用同一份状态。
///
/// 所有异步写入都有 generation 防过期与 dispose 保护；核销成功后统一经
/// [ProfileDataControllerNotifier.updateWalletFromBalance] 同步共享钱包，
/// 不各自维护余额副本（AGENTS §14/§16）。
final class StoreTaskControllerNotifier extends Notifier<StoreTaskState> {
  int _generation = 0;
  bool _disposed = false;
  bool _loading = false;

  @override
  StoreTaskState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
    });
    return StoreTaskState.initial;
  }

  /// 快照拉取是否进行中（页面据此避免重复调度首次 load）。
  bool get isLoading => _loading;

  /// 拉取门店任务快照；失败时保留旧列表继续展示，只更新失败分类。
  Future<void> load() async {
    if (_disposed || _loading) return;
    _loading = true;
    try {
      await _load();
    } finally {
      _loading = false;
    }
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final StoreTaskSnapshot snapshot;
    try {
      snapshot = await ref.read(storeTaskRepositoryProvider).fetchSnapshot();
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      final failure = mapStoreTaskFailure(error);
      state = state.copyWith(
        // 已有列表时保留旧数据继续可用，仅首次加载失败才进入错误态。
        status: state.tasks.isEmpty
            ? StoreTaskLoadStatus.error
            : StoreTaskLoadStatus.ready,
        error: '$error',
        lastFailure: failure,
      );
      return;
    }
    if (_disposed || generation != _generation) return;
    state = StoreTaskState(
      status: StoreTaskLoadStatus.ready,
      tasks: snapshot.tasks,
      balance: snapshot.balance,
    );
  }

  /// 扫码核销：提交门店核销码，成功后奖励由服务端入账并同步共享钱包。
  Future<StoreTaskCheckInOutcome> checkIn({
    required String taskId,
    required String checkInToken,
  }) async {
    if (_disposed) {
      return const StoreTaskCheckInOutcome.failed(StoreTaskFailureKind.other);
    }
    final taskCode = state.taskById(taskId)?.taskCode ?? '';
    if (state.verifyingTaskId != null) {
      return const StoreTaskCheckInOutcome.failed(
        StoreTaskFailureKind.cancelled,
      );
    }
    final generation = ++_generation;
    state = state.copyWith(
      verifyingTaskId: taskId,
      clearError: true,
      clearLastFailure: true,
    );
    final StoreTaskCheckInResult result;
    try {
      result = await ref
          .read(storeTaskRepositoryProvider)
          .checkIn(
            taskId: taskId,
            checkInToken: checkInToken,
            idempotencyKey: SecureUuidV7Generator().generate(),
          );
    } on Object catch (error) {
      if (_disposed || generation != _generation) {
        return const StoreTaskCheckInOutcome.failed(
          StoreTaskFailureKind.cancelled,
        );
      }
      final failure = mapStoreTaskFailure(error);
      // `task_store.verify_result`：核销接口返回失败（服务端机器码 / 网络失败）。
      ref
          .read(analyticsClientProvider)
          .track(
            AnalyticsEventKey.verifyResult,
            etype: AnalyticsEtype.result,
            pageId: AnalyticsPageId.taskStoreScan,
            params: <String, Object?>{
              'ok': false,
              'code': failure.name,
              'taskCode': taskCode,
            },
          );
      state = state.copyWith(
        clearVerifying: true,
        error: '$error',
        lastFailure: failure,
      );
      return StoreTaskCheckInOutcome.failed(failure);
    }
    if (_disposed || generation != _generation) {
      return const StoreTaskCheckInOutcome.failed(
        StoreTaskFailureKind.cancelled,
      );
    }
    // `task_store.verify_result`：核销接口成功（幂等回放也算成功）。
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.verifyResult,
          etype: AnalyticsEtype.result,
          pageId: AnalyticsPageId.taskStoreScan,
          params: <String, Object?>{
            'ok': true,
            'taskCode': taskCode,
            'alreadyVerified': result.alreadyVerified,
            'pointAmount': result.creditedPoints,
          },
        );
    state = state.copyWith(
      tasks: _upsertTask(state.tasks, result.task),
      balance: result.balance,
      clearVerifying: true,
    );
    _syncWalletBalance(result.balance);
    return StoreTaskCheckInOutcome.succeeded(result);
  }

  /// 用新任务覆盖列表中的同 id 任务；列表尚无该任务时插到最前。
  List<StoreTask> _upsertTask(List<StoreTask> tasks, StoreTask task) {
    final next = List<StoreTask>.of(tasks);
    final index = next.indexWhere((item) => item.taskId == task.taskId);
    if (index >= 0) {
      next[index] = task;
    } else {
      next.insert(0, task);
    }
    return List<StoreTask>.unmodifiable(next);
  }

  /// 核销后的余额统一走共享钱包唯一入口，联动毛球明细与签到页余额。
  void _syncWalletBalance(int balance) {
    ref
        .read(profileDataStateProvider.notifier)
        .updateWalletFromBalance(balance);
  }
}

final storeTaskStateProvider =
    NotifierProvider<StoreTaskControllerNotifier, StoreTaskState>(
      StoreTaskControllerNotifier.new,
    );
