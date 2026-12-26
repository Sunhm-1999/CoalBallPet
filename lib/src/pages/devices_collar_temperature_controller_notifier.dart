// 项圈体表温度控制器。
//
// 数据来源：`GET /furball_home/devices/items/{license}/temperature`
// （device-shadow → Kafka → event_rpc → TDengine `device_telemetry`
// 的项圈体表温度上报，只在设备上报时更新，不是实时值）。
//
// 覆盖加载中 / 有数据 / 无数据（hasData=false）/ 加载失败四种状态：
// 失败时保留最近一次成功值（不清空），由 UI 决定展示失败提示还是旧值。

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_repository.dart';
import '../device/device_temperature_models.dart';
import '../network/api_transport_types.dart';

final class CollarTemperatureState {
  const CollarTemperatureState({
    this.temperature,
    this.loading = false,
    this.failure,
  });

  /// 最近一次成功返回的体表温度（失败时保留，不被清空）。
  final CollarTemperature? temperature;

  /// 是否正在请求。
  final bool loading;

  /// 最近一次失败；成功返回后清空。
  final DeviceFailure? failure;

  static const initial = CollarTemperatureState();

  bool get hasValue => temperature != null;

  /// 已拿到确定性结果（成功或失败）后才展示状态行。
  bool get hasLoaded => temperature != null || failure != null;

  CollarTemperatureState copyWith({
    Object? temperature = _unset,
    bool? loading,
    Object? failure = _unset,
  }) {
    return CollarTemperatureState(
      temperature: identical(temperature, _unset)
          ? this.temperature
          : temperature as CollarTemperature?,
      loading: loading ?? this.loading,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as DeviceFailure?,
    );
  }

  static const Object _unset = Object();
}

final class CollarTemperatureControllerNotifier
    extends Notifier<CollarTemperatureState> {
  CollarTemperatureControllerNotifier(this.license);

  /// 设备物理标识（不是 deviceId）；预览态可能为空字符串。
  final String license;

  RequestCancellation? _cancellation;
  int _generation = 0;
  bool _disposed = false;
  bool _requested = false;

  @override
  CollarTemperatureState build() {
    // build() 只登记释放逻辑，不发业务请求。
    ref.onDispose(() {
      _disposed = true;
      _cancellation?.cancel();
    });
    return CollarTemperatureState.initial;
  }

  /// 进入页面加载一次；重复调用忽略（下拉刷新 / 失败重试用 [refresh]）。
  Future<void> load() async {
    if (_requested) return;
    _requested = true;
    await _fetch();
  }

  /// 强制重新拉取（失败重试）。
  Future<void> refresh() async {
    _requested = true;
    await _fetch();
  }

  Future<void> _fetch() async {
    final repository = ref.read(collarTemperatureRepositoryProvider);
    // 没有装配真实仓库时直接不发请求（不伪造数据）。
    if (repository == null) return;
    final trimmedLicense = license.trim();
    // 没有真实 license 时不请求（服务端会判 400），页面展示占位。
    if (trimmedLicense.isEmpty) return;
    final generation = ++_generation;
    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    state = state.copyWith(loading: true);
    final result = await repository.getTemperature(
      license: trimmedLicense,
      cancellation: cancellation,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case DeviceSucceeded<CollarTemperature>(:final value):
        state = CollarTemperatureState(temperature: value);
      case DeviceFailed<CollarTemperature>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) return;
        state = state.copyWith(loading: false, failure: failure);
    }
  }
}

/// 按 license 区分的项圈体表温度状态。
final collarTemperatureStateProvider = NotifierProvider.autoDispose
    .family<
      CollarTemperatureControllerNotifier,
      CollarTemperatureState,
      String
    >(CollarTemperatureControllerNotifier.new);
