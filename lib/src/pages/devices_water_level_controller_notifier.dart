// 饮水机水位控制器。
//
// 数据来源：`GET /furball_home/devices/items/{license}/water_level`
// （device-shadow → Kafka → event_rpc → TDengine `device_telemetry`
// 的 `WaterLevel` 上报，只在设备上报时更新，不是实时值）。
//
// 覆盖加载中 / 有数据 / 无数据（hasData=false）/ 加载失败四种状态：
// 失败时保留最近一次成功值（不清空），由 UI 决定展示失败提示还是旧值。

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../network/api_transport_types.dart';

final class WaterLevelState {
  const WaterLevelState({this.waterLevel, this.loading = false, this.failure});

  /// 最近一次成功返回的水位（失败时保留，不被清空）。
  final WaterLevel? waterLevel;

  /// 是否正在请求。
  final bool loading;

  /// 最近一次失败；成功返回后清空。
  final DeviceFailure? failure;

  static const initial = WaterLevelState();

  bool get hasValue => waterLevel != null;

  /// 已拿到确定性结果（成功或失败）后才展示状态列。
  bool get hasLoaded => waterLevel != null || failure != null;

  WaterLevelState copyWith({
    Object? waterLevel = _unset,
    bool? loading,
    Object? failure = _unset,
  }) {
    return WaterLevelState(
      waterLevel: identical(waterLevel, _unset)
          ? this.waterLevel
          : waterLevel as WaterLevel?,
      loading: loading ?? this.loading,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as DeviceFailure?,
    );
  }

  static const Object _unset = Object();
}

final class WaterLevelControllerNotifier extends Notifier<WaterLevelState> {
  WaterLevelControllerNotifier(this.license);

  /// 设备物理标识（不是 deviceId）；预览态可能为空字符串。
  final String license;

  RequestCancellation? _cancellation;
  int _generation = 0;
  bool _disposed = false;
  bool _requested = false;

  @override
  WaterLevelState build() {
    // build() 只登记释放逻辑，不发业务请求。
    ref.onDispose(() {
      _disposed = true;
      _cancellation?.cancel();
    });
    return WaterLevelState.initial;
  }

  /// 进入页面加载一次；重复调用忽略（下拉刷新用 [refresh]）。
  Future<void> load() async {
    if (_requested) return;
    _requested = true;
    await _fetch();
  }

  /// 强制重新拉取（下拉刷新 / 失败重试）。
  Future<void> refresh() async {
    _requested = true;
    await _fetch();
  }

  Future<void> _fetch() async {
    final repository = ref.read(waterLevelRepositoryProvider);
    // 没有装配真实仓库时直接不发请求（不再回退本地 Mock）。
    if (repository == null) return;
    final trimmedLicense = license.trim();
    // 没有真实 license 时不请求（服务端会判 400），页面展示占位。
    if (trimmedLicense.isEmpty) return;
    final generation = ++_generation;
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    state = state.copyWith(loading: true);
    final result = await repository.getWaterLevel(
      license: trimmedLicense,
      cancellation: cancellation,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case DeviceSucceeded<WaterLevel>(:final value):
        state = WaterLevelState(waterLevel: value);
      case DeviceFailed<WaterLevel>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) return;
        state = state.copyWith(loading: false, failure: failure);
    }
  }
}

/// 按 license 区分的饮水机水位状态。
final waterLevelStateProvider = NotifierProvider.autoDispose
    .family<WaterLevelControllerNotifier, WaterLevelState, String>(
      WaterLevelControllerNotifier.new,
    );
