import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/in_flight_task.dart';
import '../app/providers/app_providers.dart';
import '../network/api_transport_types.dart';
import 'device_models.dart';
import 'device_repository.dart';

enum DeviceListPhase {
  initialLoading,
  content,
  empty,
  refreshing,
  blockingError,
}

const _unset = Object();

final class DeviceListState {
  const DeviceListState({
    required this.phase,
    required this.devices,
    required this.lastFailure,
    required this.failureSequence,
  });

  final DeviceListPhase phase;
  final List<DeviceSummary> devices;
  final DeviceFailure? lastFailure;
  final int failureSequence;

  static const initial = DeviceListState(
    phase: DeviceListPhase.initialLoading,
    devices: <DeviceSummary>[],
    lastFailure: null,
    failureSequence: 0,
  );

  /// 值相等：Riverpod 的 `Notifier` 默认按 `previous != next` 决定是否通知监听者。
  ///
  /// 判等让「原样还原一次根本没发生过的请求」不产生通知 —— 设备页在
  /// `initialLoading` 且清单为空时会立刻补拉一次（`_ensureDeviceListInitializedIfNeeded`
  /// 挂了 `fireImmediately` 的监听），若还原也通知，两者会互相触发成请求循环。
  @override
  bool operator ==(Object other) {
    return other is DeviceListState &&
        other.phase == phase &&
        other.failureSequence == failureSequence &&
        identical(other.lastFailure, lastFailure) &&
        listEquals(other.devices, devices);
  }

  @override
  int get hashCode =>
      Object.hash(phase, failureSequence, lastFailure, devices.length);
}

final class DeviceListControllerNotifier extends Notifier<DeviceListState> {
  RequestCancellation? _cancellation;
  int _generation = 0;
  int _failureSequence = 0;
  bool _disposed = false;

  DeviceListPhase get phase => state.phase;
  List<DeviceSummary> get devices => state.devices;
  DeviceFailure? get lastFailure => state.lastFailure;
  int get failureSequence => state.failureSequence;

  @override
  DeviceListState build() {
    // Riverpod 在 provider invalidate 后重建时复用同一 Notifier 实例并重新
    // 执行 build()（见 Notifier 文档：实例在 build 之间保留），因此必须重置
    // 上一次生命周期遗留的一次性状态；否则重建后的实例会带着 _disposed=true
    // 运行，initialize/refresh 的 _isCurrent 永远不通过，设备列表停留在
    // 初始加载态，接口即使返回数据也会被丢弃，页面空白且无法在进程内恢复。
    //
    // `_generation` **不重置**：世代号必须跨 build() 单调递增。归零会让上一生命
    // 周期的在飞请求与新生命周期撞号——旧请求持有自己的 generation，重建后新生命
    // 周期的首个请求又把计数数回同一个值，被作废的旧请求就会在 [_isCurrent] 上被
    // 误判为「仍然有效」，把 `cancelled` 落成失败态（设备页于是弹「设备同步已中断，
    // 请重试」）。会话切换走的正是这条路径：`/auth` 路由构建会
    // `invalidate(deviceListStateProvider)`，重建时既有在飞请求被取消、又会由页面
    // 自愈补拉发出新请求。`ref.onDispose` 与 [_beginRequest] 都只做自增，无需归零。
    _disposed = false;
    _failureSequence = 0;
    _cancellation?.cancel();
    _cancellation = null;
    // 重建后不得遗留上一生命周期的在飞引用，否则会把新调用的请求错误地
    // 合并进一个已经作废的 Future。
    _initializeTask.clear();
    _refreshTask.clear();
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
      _cancellation?.cancel();
      _cancellation = null;
    });
    return DeviceListState.initial;
  }

  /// 在飞的清单请求，按「首次加载 / 刷新」分别合并。
  ///
  /// `initialize()` 有 ≥6 处调用点（设备页、签到页、权益设备选择页、云服务页、
  /// 爱心档案页…），相邻页面相继挂载时会同刻调用；而 `_beginRequest` 每次都会
  /// **取消上一个在飞请求再重发**，被取消的那个其实已经发出，等于产生重复 wire
  /// 请求。合并后同一刻只发一次，取消语义仅保留给 dispose。
  /// 两种语义分开合并：`initialize` 进 `initialLoading`、`refresh` 进
  /// `refreshing`，混在一起会让调用方拿到与自身语义不符的阶段。
  /// 在飞合并实现见 `app/in_flight_task.dart`（各调用点共用同一份语义）。
  final InFlightTask<bool> _initializeTask = InFlightTask<bool>();
  final InFlightTask<bool> _refreshTask = InFlightTask<bool>();

  Future<bool> initialize() => _initializeTask.run(() => _load(initial: true));

  Future<bool> refresh() => _refreshTask.run(() => _load(initial: false));

  /// 本地改名回写：把共享设备列表中对应设备的名称更新为 [name]。
  ///
  /// 设置页保存设备名称后调用，让设备一级页面（列表）立即反映新名称。
  /// 调用方已完成非空与长度校验；这里只增量替换匹配 deviceId 的设备，
  /// 不触发网络请求。设备未加载或无此设备时是安全 no-op。
  void renameDevice(String deviceId, String name) {
    if (deviceId.isEmpty || name.isEmpty) return;
    var changed = false;
    final devices = state.devices
        .map((device) {
          if (device.deviceId != deviceId || device.name == name) return device;
          changed = true;
          return device.copyWith(name: name);
        })
        .toList(growable: false);
    if (!changed) return;
    state = _copy(devices: List<DeviceSummary>.unmodifiable(devices));
  }

  /// 本地回写「设备绑定的宠物」：把共享设备列表中对应设备的 `petId` 更新为 [petId]。
  ///
  /// 项圈设置页绑定 / 换绑宠物成功后调用，让设备卡片头像、详情层与功能页立即用新宠物，
  /// 不触发网络请求（调用方随后仍会按需刷新列表）。设备未加载或无此设备时是安全 no-op。
  void bindDevicePet(String deviceId, String petId) {
    final normalizedPetId = petId.trim();
    if (deviceId.isEmpty || normalizedPetId.isEmpty) return;
    var changed = false;
    final devices = state.devices
        .map((device) {
          if (device.deviceId != deviceId || device.petId == normalizedPetId) {
            return device;
          }
          changed = true;
          return device.copyWith(petId: normalizedPetId);
        })
        .toList(growable: false);
    if (!changed) return;
    state = _copy(devices: List<DeviceSummary>.unmodifiable(devices));
  }

  /// 固件升级成功后回写：把共享设备列表中对应设备的固件版本更新为
  /// [firmwareVersion]，让设置页与设备列表立即反映新版本，不触发网络请求。
  /// 设备未加载或无此设备时是安全 no-op。
  void updateFirmwareVersion(String deviceId, String firmwareVersion) {
    if (deviceId.isEmpty || firmwareVersion.isEmpty) return;
    var changed = false;
    final devices = state.devices
        .map((device) {
          if (device.deviceId != deviceId ||
              device.firmwareVersion == firmwareVersion) {
            return device;
          }
          changed = true;
          return device.copyWith(firmwareVersion: firmwareVersion);
        })
        .toList(growable: false);
    if (!changed) return;
    state = _copy(devices: List<DeviceSummary>.unmodifiable(devices));
  }

  Future<bool> _load({required bool initial}) async {
    final repository = ref.read(deviceRepositoryProvider);
    if (repository == null) return false;
    final previousState = state;
    final previous = state.devices;
    final generation = _beginRequest(
      initial ? DeviceListPhase.initialLoading : DeviceListPhase.refreshing,
    );
    final result = await repository.getDevices(cancellation: _cancellation);
    if (!_isCurrent(generation)) return false;

    switch (result) {
      case DeviceSucceeded<DeviceListSnapshot>(:final value):
        final devices = List<DeviceSummary>.unmodifiable(value.devices);
        state = _copy(
          devices: devices,
          lastFailure: null,
          phase: devices.isEmpty
              ? DeviceListPhase.empty
              : DeviceListPhase.content,
        );
        return true;
      case DeviceFailed<DeviceListSnapshot>(:final failure):
        // 走到这里说明本次请求的 generation 仍然有效，即**不是**我们自己把它
        // 顶掉/作废的（`_beginRequest` 会取消上一个在飞请求，被取消的那次在
        // 上面 `_isCurrent` 就返回了）。
        //
        // 但**没有服务端错误码**的 `cancelled` 仍然不是「服务端说这次查询被取消」，
        // 而是客户端自己没收发：退出登录 / 注销 / 会话切换收尾期间，本地已无会话，
        // 鉴权层按约定把这类请求上报成取消（见 `authenticated_api_client._requireSession`，
        // 它拿不到 `REQUEST_CANCELED` 这种码）。这种情况这次请求等于没发生，必须把
        // 状态**原样还原**：`/auth` 路由构建会 `invalidate(deviceListStateProvider)`，
        // 设备页随即自愈补拉一次，如果把它落成 `blockingError`，
        // 「设备同步已中断，请重试」就会留在共享状态里——用户退出后重新登录、再进
        // 设备页看到的就是上一次退出留下的错误态（用户 2026-09-23 真机复现）。
        //
        // 服务端 `REQUEST_CANCELED`（HTTP 408，见 `codex/code/code.md` 码表）仍按
        // 可重试失败态落账：留在 `initialLoading` 会让设备页永久停在「正在同步设备…」，
        // 而加载态既没有重试按钮也没有下拉刷新。
        if (failure.kind == DeviceFailureKind.cancelled &&
            failure.serverCode == null) {
          state = previousState;
          return false;
        }
        _failureSequence += 1;
        state = _copy(
          devices: previous,
          lastFailure: failure,
          failureSequence: _failureSequence,
          phase: previous.isEmpty
              ? DeviceListPhase.blockingError
              : DeviceListPhase.content,
        );
        return false;
    }
  }

  DeviceListState _copy({
    DeviceListPhase? phase,
    List<DeviceSummary>? devices,
    Object? lastFailure = _unset,
    int? failureSequence,
  }) {
    return DeviceListState(
      phase: phase ?? state.phase,
      devices: devices ?? state.devices,
      lastFailure: identical(lastFailure, _unset)
          ? state.lastFailure
          : lastFailure as DeviceFailure?,
      failureSequence: failureSequence ?? state.failureSequence,
    );
  }

  int _beginRequest(DeviceListPhase phase) {
    _cancellation?.cancel();
    _cancellation = RequestCancellation();
    _generation += 1;
    state = _copy(phase: phase, lastFailure: null);
    return _generation;
  }

  bool _isCurrent(int generation) {
    return !_disposed && generation == _generation;
  }
}

final deviceListStateProvider =
    NotifierProvider<DeviceListControllerNotifier, DeviceListState>(
      DeviceListControllerNotifier.new,
    );
