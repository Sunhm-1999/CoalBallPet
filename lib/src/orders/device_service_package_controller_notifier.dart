// 设备套餐台账状态控制器。
//
// 按设备 license 拉取套餐台账（`GET /furball_home/orders/devices/service_packages`），
// 供设备列表、摄像头卡片、卡回看/云回看入口与全能 AI 入口消费；
// `build()` 只负责初始状态与 dispose 清理，不发起请求；页面打开/刷新时调用
// [load]/[refresh]。无数据源（预览兜底）时保持空台账，调用方回退本地状态。

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import 'device_service_package_models.dart';
import 'orders_repository.dart';

enum DeviceServicePackagePhase { loading, content, error }

final class DeviceServicePackageState {
  const DeviceServicePackageState({
    this.phase = DeviceServicePackagePhase.loading,
    this.ledger,
    this.error,
  });

  final DeviceServicePackagePhase phase;

  /// 最近一次成功拉取的设备套餐台账；未加载时为 null。
  final DeviceServicePackageLedger? ledger;

  /// 最近一次失败的可展示文案（不覆盖 [ledger]）。
  final String? error;

  bool get isLoading => phase == DeviceServicePackagePhase.loading;

  bool get hasAllRoundAi => ledger?.hasAllRoundAi ?? false;

  bool get hasAiAndCloud => ledger?.hasAiAndCloud ?? false;

  bool get hasCloudPlayback => ledger?.hasCloudPlayback ?? false;

  /// 当前生效套餐中最晚到期时刻；无生效套餐时为 null。
  DateTime? get expiresAt => ledger?.expiresAt;

  DeviceServicePackageState copyWith({
    DeviceServicePackagePhase? phase,
    Object? ledger = _unset,
    Object? error = _unset,
  }) {
    return DeviceServicePackageState(
      phase: phase ?? this.phase,
      ledger: identical(ledger, _unset)
          ? this.ledger
          : ledger as DeviceServicePackageLedger?,
      error: identical(error, _unset) ? this.error : error as String?,
    );
  }

  static const Object _unset = Object();
}

/// 按 license 区分的设备套餐台账控制器。
final class DeviceServicePackageControllerNotifier
    extends Notifier<DeviceServicePackageState> {
  DeviceServicePackageControllerNotifier(this.license);

  /// 物理设备 license（设备列表等接口返回的 license 原样透传）。
  final String license;

  int _generation = 0;
  bool _disposed = false;
  bool _requested = false;

  @override
  DeviceServicePackageState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
    });
    final repository = ref.read(deviceServicePackageRepositoryProvider);
    return DeviceServicePackageState(
      phase: repository == null
          ? DeviceServicePackagePhase.content
          : DeviceServicePackagePhase.loading,
    );
  }

  /// 首次拉取台账（幂等；页面打开时调用一次）。
  Future<void> load() async {
    if (_requested) return;
    _requested = true;
    await _fetch();
  }

  /// 强制刷新台账（下拉刷新 / 开通成功回调后调用）。
  Future<void> refresh() => _fetch();

  /// 在飞的台账请求：同一 license 同刻只发一次，后来者共享同一结果。
  ///
  /// 下拉刷新与开通回调会**按设备循环**调用 `refresh()`（设备页每台摄像头各一次
  /// `refresh()` + `refreshDeviceState()`），此前 N 台设备会产生 2N 个并发请求；
  /// 合并后同一刻只发一次。形制与 `authenticated_api_client.dart` 的
  /// `_refreshInFlight` 一致（AGENTS §57：先复用仓内既有实现范式）。
  Future<void>? _inFlight;

  Future<void> _fetch() {
    final existing = _inFlight;
    if (existing != null) return existing;
    late final Future<void> operation;
    operation = _fetchOnce().whenComplete(() {
      if (identical(_inFlight, operation)) _inFlight = null;
    });
    _inFlight = operation;
    return operation;
  }

  Future<void> _fetchOnce() async {
    final repository = ref.read(deviceServicePackageRepositoryProvider);
    if (repository == null) return;
    final generation = ++_generation;
    state = state.copyWith(
      phase: DeviceServicePackagePhase.loading,
      error: null,
    );
    final result = await repository.getServicePackages(license: license);
    if (_disposed || generation != _generation) return;
    switch (result) {
      case OrdersSucceeded<DeviceServicePackageLedger>(:final value):
        state = DeviceServicePackageState(
          phase: DeviceServicePackagePhase.content,
          ledger: value,
        );
      case OrdersFailed<DeviceServicePackageLedger>(:final failure):
        if (failure.kind == OrdersFailureKind.cancelled) return;
        state = state.copyWith(
          phase: DeviceServicePackagePhase.error,
          error: ref.read(ordersMessagesProvider).presentFailure(failure),
        );
    }
  }
}

/// 按 license 区分的设备套餐台账状态。
final deviceServicePackageStateProvider = NotifierProvider.autoDispose
    .family<
      DeviceServicePackageControllerNotifier,
      DeviceServicePackageState,
      String
    >(DeviceServicePackageControllerNotifier.new);
