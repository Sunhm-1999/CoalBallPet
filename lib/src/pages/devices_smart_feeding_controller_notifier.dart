// 智能喂食状态控制器。
//
// 数据来源：`GET /furball_home/devices/items/{license}/smart_feeding`（只读）
// 与 `POST .../smart_feeding/enabled`（用户开关）。按 license 分 family：
// 同一台设备的详情卡与购买浮层共用一份状态。
//
// 覆盖加载中 / 有数据 / 加载失败三种状态；失败时保留最近一次成功值，由 UI 决定
// 展示失败提示还是旧值。开关采用**乐观更新**：先把开关画到目标值，失败时回滚并
// 由调用方弹 toast（用户口径：失败要回滚开关，不能停在新位置）。

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_repository.dart';
import '../device/smart_feeding_models.dart';
import '../network/api_transport_types.dart';

/// 开关切换的结果：页面据此决定 toast 文案（成功 / 未开通 / 不支持 / 失败）。
sealed class SmartFeedingToggleOutcome {
  const SmartFeedingToggleOutcome();
}

/// 切换成功：开关已经落在 [enabled] 上（可能还没同步到设备）。
final class SmartFeedingToggleSucceeded extends SmartFeedingToggleOutcome {
  const SmartFeedingToggleSucceeded({
    required this.enabled,
    required this.configSynced,
  });

  final bool enabled;

  /// 配置是否已同步到设备；false 时提示「设备联网后自动生效」。
  final bool configSynced;
}

/// 未开通 / 已到期（`SMART_FEEDING_NOT_ENTITLED`）。
final class SmartFeedingToggleNotEntitled extends SmartFeedingToggleOutcome {
  const SmartFeedingToggleNotEntitled();
}

/// 设备不支持（`SMART_FEEDING_DEVICE_UNSUPPORTED`）。
final class SmartFeedingToggleUnsupported extends SmartFeedingToggleOutcome {
  const SmartFeedingToggleUnsupported();
}

/// 其它失败；[message] 是可直接展示的文案（空串表示无需提示，如请求被取消）。
final class SmartFeedingToggleFailed extends SmartFeedingToggleOutcome {
  const SmartFeedingToggleFailed({required this.message});

  final String message;
}

final class SmartFeedingState {
  const SmartFeedingState({
    this.status,
    this.loading = false,
    this.toggling = false,
    this.pendingUserEnabled,
    this.failure,
  });

  /// 最近一次成功返回的状态（失败时保留，不被清空）。
  final SmartFeedingStatus? status;

  /// 是否正在请求状态。
  final bool loading;

  /// 是否正在提交开关。
  final bool toggling;

  /// 乐观更新中的目标开关值；提交完成后清空（成功落到 [status]，失败回滚）。
  final bool? pendingUserEnabled;

  /// 最近一次失败；成功返回后清空。
  final DeviceFailure? failure;

  static const initial = SmartFeedingState();

  /// 已拿到确定性结果（成功或失败）后才展示状态行。
  bool get hasLoaded => status != null || failure != null;

  /// 开关当前展示值：提交中显示目标值（乐观），其余跟随服务端状态。
  bool get displayUserEnabled =>
      pendingUserEnabled ?? status?.userEnabled ?? false;

  SmartFeedingState copyWith({
    Object? status = _unset,
    bool? loading,
    bool? toggling,
    Object? pendingUserEnabled = _unset,
    Object? failure = _unset,
  }) {
    return SmartFeedingState(
      status: identical(status, _unset)
          ? this.status
          : status as SmartFeedingStatus?,
      loading: loading ?? this.loading,
      toggling: toggling ?? this.toggling,
      pendingUserEnabled: identical(pendingUserEnabled, _unset)
          ? this.pendingUserEnabled
          : pendingUserEnabled as bool?,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as DeviceFailure?,
    );
  }

  static const Object _unset = Object();
}

final class SmartFeedingControllerNotifier extends Notifier<SmartFeedingState> {
  SmartFeedingControllerNotifier(this.license);

  /// 设备物理标识（不是 deviceId）；预览态可能为空字符串。
  final String license;

  RequestCancellation? _cancellation;

  /// 状态请求的代数：只有最新一轮的响应能落状态（防旧响应覆盖新响应）。
  int _generation = 0;

  /// 开关请求的代数：与状态请求分开计数，两者互不丢弃对方的结果。
  int _toggleGeneration = 0;

  bool _disposed = false;
  bool _requested = false;

  @override
  SmartFeedingState build() {
    // build() 只登记释放逻辑，不发业务请求。
    ref.onDispose(() {
      _disposed = true;
      _cancellation?.cancel();
    });
    return SmartFeedingState.initial;
  }

  /// 进入页面加载一次；重复调用忽略（下拉刷新 / 重试用 [refresh]）。
  Future<void> load() async {
    if (_requested) return;
    _requested = true;
    await _fetch();
  }

  /// 强制重新拉取（失败重试 / 开通成功后刷新）。
  Future<void> refresh() async {
    _requested = true;
    await _fetch();
  }

  Future<void> _fetch() async {
    final repository = ref.read(smartFeedingRepositoryProvider);
    // 没有装配真实仓库时不发请求（不伪造状态）。
    if (repository == null) return;
    final trimmedLicense = license.trim();
    // 没有真实 license 时不请求（服务端会判 400），页面不展示卡片。
    if (trimmedLicense.isEmpty) return;
    final generation = ++_generation;
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    state = state.copyWith(loading: true);
    final result = await repository.getStatus(
      license: trimmedLicense,
      cancellation: cancellation,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case DeviceSucceeded<SmartFeedingStatus>(:final value):
        state = SmartFeedingState(status: value);
      case DeviceFailed<SmartFeedingStatus>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) return;
        state = state.copyWith(loading: false, failure: failure);
    }
  }

  /// 切换用户开关。
  ///
  /// 入参是**目标值**（`PetSwitch(onChanged)` 给的是取反后的值）。本地先乐观落值，
  /// 再按服务端回显合并；失败回滚到原值并返回可展示文案。
  Future<SmartFeedingToggleOutcome> setEnabled(bool enabled) async {
    final current = state.status;
    final repository = ref.read(smartFeedingRepositoryProvider);
    final trimmedLicense = license.trim();
    if (repository == null || current == null || trimmedLicense.isEmpty) {
      return const SmartFeedingToggleFailed(message: '');
    }
    if (!current.deviceSupported) {
      return const SmartFeedingToggleUnsupported();
    }
    if (!current.entitled) {
      return const SmartFeedingToggleNotEntitled();
    }
    // 提交中忽略重复点击（开关已被置灰，这里只兜底）。
    if (state.toggling) return const SmartFeedingToggleFailed(message: '');
    final generation = ++_toggleGeneration;
    state = state.copyWith(
      toggling: true,
      pendingUserEnabled: enabled,
      failure: null,
    );
    final result = await repository.setEnabled(
      license: trimmedLicense,
      enabled: enabled,
    );
    if (_disposed || generation != _toggleGeneration) {
      return const SmartFeedingToggleFailed(message: '');
    }
    switch (result) {
      case DeviceSucceeded<SmartFeedingToggleResult>(:final value):
        // 作废「开关之前发出、开关之后才回来」的状态读请求：那个响应是旧值，
        // 落进来会把刚切好的开关又画回去。
        _generation += 1;
        final previous = state.status ?? current;
        state = SmartFeedingState(
          status: previous.copyWithToggleResult(
            entitled: value.entitled,
            enabled: value.enabled,
            userEnabled: value.userEnabled,
            configVersion: value.configVersion,
            configSynced: value.configSynced,
          ),
        );
        return SmartFeedingToggleSucceeded(
          enabled: value.userEnabled,
          configSynced: value.configSynced,
        );
      case DeviceFailed<SmartFeedingToggleResult>(:final failure):
        // 回滚：清掉乐观值，开关回到服务端上一次的值。
        state = state.copyWith(toggling: false, pendingUserEnabled: null);
        if (failure.kind == DeviceFailureKind.cancelled) {
          return const SmartFeedingToggleFailed(message: '');
        }
        if (failure.serverCode == 'SMART_FEEDING_NOT_ENTITLED') {
          // 权益在本次操作过程中失效：顺手刷新，状态行改成「已到期 / 未开通」。
          await refresh();
          return const SmartFeedingToggleNotEntitled();
        }
        if (failure.serverCode == 'SMART_FEEDING_DEVICE_UNSUPPORTED') {
          await refresh();
          return const SmartFeedingToggleUnsupported();
        }
        // 开关失败只走 toast（调用方负责），不写进 [SmartFeedingState.failure]：
        // 那个字段表示「状态读不到」，混用会让卡片常驻一条「同步失败」。
        return SmartFeedingToggleFailed(
          message: ref.read(deviceMessagesProvider).presentFailure(failure),
        );
    }
  }
}

/// 按 license 区分的智能喂食状态。
final smartFeedingStateProvider = NotifierProvider.autoDispose
    .family<SmartFeedingControllerNotifier, SmartFeedingState, String>(
      SmartFeedingControllerNotifier.new,
    );
