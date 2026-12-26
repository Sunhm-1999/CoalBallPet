// 摄像机云台（PTZ）方向控制器。
//
// 按服务端契约（`docs/ptz_control_app_api.md`，2026-08-21）实现“按住 / 松开”：
// - 按住方向键调用一次 StartPTZ，同一方向按住期间不重复下发；
// - 松开 / 关闭云台 / 离开页面 / 应用退后台补发一次 StopPTZ（幂等）；
// - StartPTZ 超时自动重试一次：服务端每次生成新 SeqID，重试安全；
// - 切换方向或设备时先停掉上一台设备，避免电机一直运转。

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../network/api_transport_types.dart';
import 'camera_ptz_repository.dart';
import 'device_repository.dart';

final class CameraPtzControllerState {
  const CameraPtzControllerState({
    this.deviceId = '',
    this.activeDirection,
    this.busy = false,
    this.lastFailure,
  });

  /// 当前正在控制的目标设备（StartPTZ 成功后保持；空表示未控制任何设备）。
  final String deviceId;

  /// 当前正在移动的方向；null 表示未按住任何方向键。
  final CameraPtzDirection? activeDirection;

  /// 是否有 StartPTZ / StopPTZ 请求在途。
  final bool busy;

  /// 最近一次指令失败原因；成功或未触发指令时为 null。
  final DeviceFailure? lastFailure;

  CameraPtzControllerState copyWith({
    String? deviceId,
    Object? activeDirection = _unset,
    bool? busy,
    Object? lastFailure = _unset,
  }) {
    return CameraPtzControllerState(
      deviceId: deviceId ?? this.deviceId,
      activeDirection: identical(activeDirection, _unset)
          ? this.activeDirection
          : activeDirection as CameraPtzDirection?,
      busy: busy ?? this.busy,
      lastFailure: identical(lastFailure, _unset)
          ? this.lastFailure
          : lastFailure as DeviceFailure?,
    );
  }

  static const Object _unset = Object();
}

final class CameraPtzControllerNotifier
    extends Notifier<CameraPtzControllerState> {
  /// StartPTZ 最多尝试次数（含首次）：超时后重试一次。
  static const _maxStartAttempts = 2;

  RequestCancellation? _startCancellation;
  RequestCancellation? _stopCancellation;
  CameraPtzRepository? _repository;
  String _activeDeviceId = '';
  bool _disposed = false;

  @override
  CameraPtzControllerState build() {
    // build() 只做依赖捕获与 onDispose 登记，不发业务请求。
    _repository = ref.read(cameraPtzRepositoryProvider);
    ref.onDispose(() {
      _disposed = true;
      _startCancellation?.cancel();
      _stopCancellation?.cancel();
      // onDispose 期间不能访问 state/ref，这里使用普通字段记录最后控制的设备。
      final deviceId = _activeDeviceId;
      final repository = _repository;
      if (repository != null && deviceId.trim().isNotEmpty) {
        // 离开页面补发一次 StopPTZ；设备端还有约 30 秒看门狗兜底。
        unawaited(_sendStop(deviceId, repository));
      }
    });
    return const CameraPtzControllerState();
  }

  /// 按住方向键：下发一次 StartPTZ。
  ///
  /// 同一设备按住期间重复调用会被忽略；失败时状态里的
  /// [CameraPtzControllerState.lastFailure] 会被更新，返回 null。
  Future<CameraPtzCommandResult?> press({
    required String deviceId,
    required CameraPtzDirection direction,
    int speed = 1,
  }) async {
    final trimmed = deviceId.trim();
    final repository = ref.read(cameraPtzRepositoryProvider);
    if (repository == null || trimmed.isEmpty) {
      state = state.copyWith(
        lastFailure: const DeviceFailure(kind: DeviceFailureKind.unknown),
      );
      return null;
    }
    if (state.activeDirection != null && state.deviceId == trimmed) {
      // 按住期间不要重复发。
      state = state.copyWith(lastFailure: null);
      return null;
    }
    // 切换设备：先停掉上一台设备再开始新的。
    if (state.deviceId.isNotEmpty && state.deviceId != trimmed) {
      await release(deviceId: state.deviceId);
      if (_disposed) return null;
    }

    _startCancellation?.cancel();
    final cancellation = RequestCancellation();
    _startCancellation = cancellation;
    _activeDeviceId = trimmed;
    state = state.copyWith(
      deviceId: trimmed,
      activeDirection: direction,
      busy: true,
      lastFailure: null,
    );

    for (var attempt = 1; attempt <= _maxStartAttempts; attempt++) {
      final result = await repository.start(
        deviceId: trimmed,
        direction: direction,
        speed: speed,
        cancellation: cancellation,
      );
      if (_disposed || state.activeDirection != direction) return null;
      switch (result) {
        case DeviceSucceeded<CameraPtzCommandResult>(:final value):
          state = state.copyWith(busy: false);
          return value;
        case DeviceFailed<CameraPtzCommandResult>(:final failure):
          if (failure.kind == DeviceFailureKind.timeout &&
              attempt < _maxStartAttempts) {
            continue;
          }
          state = state.copyWith(
            activeDirection: null,
            busy: false,
            lastFailure: failure,
          );
          return null;
      }
    }
    return null;
  }

  /// 松开方向键 / 关闭云台 / 离开页面：补发一次 StopPTZ（幂等）。
  Future<CameraPtzCommandResult?> release({String? deviceId}) async {
    final target = (deviceId ?? state.deviceId).trim();
    final hadActive = state.activeDirection != null;
    if (!hadActive && target.isEmpty) return null;
    final repository = ref.read(cameraPtzRepositoryProvider);
    state = state.copyWith(activeDirection: null, busy: false);
    if (repository == null || target.isEmpty) return null;
    return _sendStop(target, repository);
  }

  Future<CameraPtzCommandResult?> _sendStop(
    String deviceId,
    CameraPtzRepository repository,
  ) async {
    _stopCancellation?.cancel();
    final cancellation = RequestCancellation();
    _stopCancellation = cancellation;
    final result = await repository.stop(
      deviceId: deviceId,
      cancellation: cancellation,
    );
    if (_disposed) return null;
    switch (result) {
      case DeviceSucceeded<CameraPtzCommandResult>(:final value):
        return value;
      case DeviceFailed<CameraPtzCommandResult>(:final failure):
        state = state.copyWith(lastFailure: failure);
        return null;
    }
  }
}
