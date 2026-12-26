// 设备计划（喂食 / 清洁）列表与增删改状态控制器。
//
// 契约见服务端 `codex/api/device_control_app_integration.md` 第 4 节：
// - 列表按 `kind` 拉取，所有者与有效分享成员都可读；
// - 保存/删除只有设备所有者可做（分享成员由页面禁用入口，不靠 403 兜底）；
// - 保存/删除成功后用服务端响应刷新本地状态，不只改本地；
// - 服务端只写库、暂不下发设备，因此文案只能表达「已保存」。
//
// `build()` 只负责初始状态与 dispose 清理，不发起请求；页面打开时调用
// [load]。无数据源（预览兜底）时保持 [DeviceSchedulesPhase.unavailable]，
// 页面回退到本地演示状态。

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_control_repository.dart';
import '../device/device_idempotency_key_pool.dart';
import '../device/device_repository.dart';
import 'devices_schedule_mapping.dart';

/// 计划查询键：设备业务 ID + 计划类型。
final class DeviceScheduleQuery {
  const DeviceScheduleQuery({required this.deviceId, required this.kind});

  final String deviceId;
  final DeviceScheduleKind kind;

  @override
  bool operator ==(Object other) {
    return other is DeviceScheduleQuery &&
        other.deviceId == deviceId &&
        other.kind == kind;
  }

  @override
  int get hashCode => Object.hash(deviceId, kind);
}

enum DeviceSchedulesPhase {
  /// 无数据源（预览 / 未装配），页面沿用本地演示状态。
  unavailable,
  loading,
  content,
  error,
}

final class DeviceSchedulesState {
  const DeviceSchedulesState({
    this.phase = DeviceSchedulesPhase.unavailable,
    this.schedules = const <DeviceSchedule>[],
    this.failure,
    this.pendingScheduleId,
  });

  final DeviceSchedulesPhase phase;
  final List<DeviceSchedule> schedules;

  /// 最近一次加载失败（不覆盖已加载列表）。
  final DeviceFailure? failure;

  /// 正在保存/删除/切换的计划 ID；保存新增时为 `''`。
  final String? pendingScheduleId;

  bool get isLive => phase != DeviceSchedulesPhase.unavailable;
  bool get isLoading => phase == DeviceSchedulesPhase.loading;
  bool get isBusy => pendingScheduleId != null;

  DeviceSchedulesState copyWith({
    DeviceSchedulesPhase? phase,
    List<DeviceSchedule>? schedules,
    Object? failure = _unset,
    Object? pendingScheduleId = _unset,
  }) {
    return DeviceSchedulesState(
      phase: phase ?? this.phase,
      schedules: schedules ?? this.schedules,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as DeviceFailure?,
      pendingScheduleId: identical(pendingScheduleId, _unset)
          ? this.pendingScheduleId
          : pendingScheduleId as String?,
    );
  }

  static const Object _unset = Object();
}

final class DeviceSchedulesControllerNotifier
    extends Notifier<DeviceSchedulesState> {
  DeviceSchedulesControllerNotifier(this.query, {String Function()? keyFactory})
    : _keys = DeviceIdempotencyKeyPool(keyFactory: keyFactory);

  final DeviceScheduleQuery query;
  final DeviceIdempotencyKeyPool _keys;

  int _generation = 0;
  bool _disposed = false;
  bool _requested = false;

  /// 在飞的保存请求，按草稿签名去重（同一次操作连点 / 并发调用合并成一个请求）。
  ///
  /// 幂等键池的口径是「同一次操作及其重试复用同一个键」——同一个键并发发两个写
  /// 请求会被服务端按幂等冲突拒绝（`409 DEVICE_IDEMPOTENCY_CONFLICT`），页面于是
  /// 把已经成功的那一次也报成「计划保存失败，请稍后重试」。这里按签名合并，
  /// 保证一次操作只发一个请求：并发调用直接复用同一个 Future 与同一个结果。
  final Map<String, Future<DeviceFailure?>> _pendingSaves =
      <String, Future<DeviceFailure?>>{};

  /// 本地已确认写入的覆盖层（保存响应 / 删除结果）。
  ///
  /// 列表请求比写入更早发出、却在写入之后落地时，响应里可能还没有这次写入；
  /// 若直接整体替换状态，用户就会看到「已保存」但列表里没有这条计划。刷新响应
  /// 若与写入并发（[refresh] 开始时的 [_writeRevision] 与落地时不一致），
  /// 就按本覆盖层合并；下一次「没有并发写入」的刷新成功时清空（自愈）。
  final Map<String, DeviceSchedule> _confirmedSaves =
      <String, DeviceSchedule>{};
  final Set<String> _confirmedDeletes = <String>{};

  /// 成功写入计数：刷新开始时取快照，落地时不一致即说明这份响应可能早于写入。
  int _writeRevision = 0;

  DeviceControlRepository? get _repository =>
      ref.read(deviceControlRepositoryProvider);

  @override
  DeviceSchedulesState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
      _keys.clear();
      _pendingSaves.clear();
      _confirmedSaves.clear();
      _confirmedDeletes.clear();
    });
    final deviceId = query.deviceId.trim();
    if (deviceId.isEmpty || _repository == null) {
      return const DeviceSchedulesState();
    }
    return const DeviceSchedulesState(phase: DeviceSchedulesPhase.loading);
  }

  /// 首次进入页面拉取一次（幂等，重复调用不重复请求）。
  Future<void> load() async {
    if (_requested) return;
    _requested = true;
    await refresh();
  }

  /// 重新拉取列表（下拉刷新 / 保存失败重试 / 用户点击重试）。
  Future<void> refresh() async {
    final repository = _repository;
    if (!state.isLive || repository == null) return;
    final generation = ++_generation;
    // 本次请求发出时的写入计数：响应落地时若已变化，说明中间有本地确认写入，
    // 这份响应可能早于那次写入，不能直接整体替换。
    final revision = _writeRevision;
    state = state.copyWith(phase: DeviceSchedulesPhase.loading, failure: null);
    final result = await repository.getSchedules(
      deviceId: query.deviceId,
      kind: query.kind,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case DeviceSucceeded<List<DeviceSchedule>>(:final value):
        final fresh = revision == _writeRevision;
        if (fresh) {
          _confirmedSaves.clear();
          _confirmedDeletes.clear();
        }
        state = state.copyWith(
          phase: DeviceSchedulesPhase.content,
          failure: null,
          schedules: List<DeviceSchedule>.unmodifiable(
            _sorted(fresh ? value : _mergeConfirmed(value)),
          ),
        );
      case DeviceFailed<List<DeviceSchedule>>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) return;
        state = state.copyWith(
          phase: DeviceSchedulesPhase.error,
          failure: failure,
        );
    }
  }

  /// 新增或编辑计划；返回 `null` 表示成功。
  ///
  /// 同一个草稿的并发调用（用户连点保存）合并成一次请求：复用同一个幂等键与
  /// 同一个 Future，结果也一并返回给每个调用方。
  Future<DeviceFailure?> save(DeviceScheduleDraft draft) {
    final repository = _repository;
    if (!state.isLive || repository == null) {
      return Future<DeviceFailure?>.value();
    }
    final signature = _draftSignature(draft);
    final pending = _pendingSaves[signature];
    if (pending != null) return pending;
    late final Future<DeviceFailure?> operation;
    operation = _saveOnce(draft, signature, repository).whenComplete(() {
      // 只清掉这一次操作自己注册的那条（期间同签名的新操作可能已经注册进来）。
      _pendingSaves.removeWhere(
        (key, value) => key == signature && identical(value, operation),
      );
    });
    _pendingSaves[signature] = operation;
    return operation;
  }

  Future<DeviceFailure?> _saveOnce(
    DeviceScheduleDraft draft,
    String signature,
    DeviceControlRepository repository,
  ) async {
    state = state.copyWith(pendingScheduleId: draft.scheduleId);
    final result = await repository.saveSchedule(
      draft: draft,
      idempotencyKey: _keys.keyFor(signature),
    );
    if (_disposed) return null;
    state = state.copyWith(pendingScheduleId: null);
    switch (result) {
      case DeviceSucceeded<DeviceSchedule>(:final value):
        // 成功后释放幂等键：用户再次保存同一计划视为新操作。
        _keys.release(signature);
        _confirmedSaves[value.scheduleId] = value;
        _confirmedDeletes.remove(value.scheduleId);
        _writeRevision += 1;
        state = state.copyWith(
          phase: DeviceSchedulesPhase.content,
          schedules: List<DeviceSchedule>.unmodifiable(
            _sorted(_upsert(state.schedules, value)),
          ),
          failure: null,
        );
        return null;
      case DeviceFailed<DeviceSchedule>(:final failure):
        return failure.kind == DeviceFailureKind.cancelled ? null : failure;
    }
  }

  /// 切换计划启用状态（服务端没有独立开关接口，按同类型计划重新保存）。
  Future<DeviceFailure?> setEnabled(
    DeviceSchedule schedule, {
    required bool enabled,
  }) {
    return save(draftOfSchedule(schedule, enabled: enabled));
  }

  /// 删除计划；返回 `null` 表示成功。
  Future<DeviceFailure?> delete(String scheduleId) async {
    final repository = _repository;
    if (!state.isLive || repository == null) return null;
    state = state.copyWith(pendingScheduleId: scheduleId);
    final result = await repository.deleteSchedule(
      deviceId: query.deviceId,
      scheduleId: scheduleId,
    );
    if (_disposed) return null;
    state = state.copyWith(pendingScheduleId: null);
    switch (result) {
      case DeviceSucceeded<DeviceScheduleDeleteResult>(:final value):
        _confirmedSaves.remove(value.scheduleId);
        _confirmedDeletes.add(value.scheduleId);
        _writeRevision += 1;
        state = state.copyWith(
          schedules: List<DeviceSchedule>.unmodifiable(
            state.schedules
                .where((schedule) => schedule.scheduleId != value.scheduleId)
                .toList(growable: false),
          ),
          failure: null,
        );
        return null;
      case DeviceFailed<DeviceScheduleDeleteResult>(:final failure):
        return failure.kind == DeviceFailureKind.cancelled ? null : failure;
    }
  }

  /// 把本地已确认的写入叠加到服务端列表上（见 [_confirmedSaves]）。
  List<DeviceSchedule> _mergeConfirmed(List<DeviceSchedule> server) {
    if (_confirmedSaves.isEmpty && _confirmedDeletes.isEmpty) return server;
    final next = <DeviceSchedule>[];
    for (final schedule in server) {
      if (_confirmedDeletes.contains(schedule.scheduleId)) continue;
      next.add(_confirmedSaves[schedule.scheduleId] ?? schedule);
    }
    for (final entry in _confirmedSaves.entries) {
      if (_confirmedDeletes.contains(entry.key)) continue;
      if (next.any((schedule) => schedule.scheduleId == entry.key)) continue;
      next.add(entry.value);
    }
    return next;
  }

  List<DeviceSchedule> _upsert(
    List<DeviceSchedule> schedules,
    DeviceSchedule saved,
  ) {
    final next = <DeviceSchedule>[];
    var replaced = false;
    for (final schedule in schedules) {
      if (schedule.scheduleId == saved.scheduleId) {
        next.add(saved);
        replaced = true;
      } else {
        next.add(schedule);
      }
    }
    if (!replaced) next.add(saved);
    return next;
  }

  List<DeviceSchedule> _sorted(List<DeviceSchedule> schedules) {
    final next = List<DeviceSchedule>.of(schedules);
    next.sort((a, b) {
      final byMinute = a.minuteOfDay.compareTo(b.minuteOfDay);
      if (byMinute != 0) return byMinute;
      return a.scheduleId.compareTo(b.scheduleId);
    });
    return next;
  }

  String _draftSignature(DeviceScheduleDraft draft) {
    return <Object?>[
      draft.scheduleId,
      draft.deviceId,
      draft.kind.apiName,
      draft.name.trim(),
      draft.weekdays.join(','),
      draft.minuteOfDay,
      draft.enabled,
      draft.portionCount,
      draft.waterTask?.apiValue,
      draft.delayMinutes,
      draft.cleanMode,
    ].join('|');
  }
}

/// 按（设备, 计划类型）分档的计划状态。
final deviceSchedulesStateProvider = NotifierProvider.autoDispose
    .family<
      DeviceSchedulesControllerNotifier,
      DeviceSchedulesState,
      DeviceScheduleQuery
    >(DeviceSchedulesControllerNotifier.new);
