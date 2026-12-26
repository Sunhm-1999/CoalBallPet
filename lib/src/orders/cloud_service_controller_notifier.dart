import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/in_flight_task.dart';
import '../app/providers/app_providers.dart';
import 'device_service_package_models.dart';
import 'device_service_package_repository.dart';
import 'orders_models.dart';
import 'orders_repository.dart';

enum CloudServicePhase { loading, content, error }

/// 云回看法币下单结果：页面据此决定拉起支付渠道、提示重新选设备或提示失败。
///
/// 服务支付化改造（§C3）把本页从「毛球直购」改为法币：**不再有余额不足分支**
/// （`CloudServiceActivationInsufficientPoints` 已删除），改为服务端按目录实时价
/// 复核后可能返回的价格不一致分支。
sealed class CloudServicePurchaseOutcome {
  const CloudServicePurchaseOutcome();
}

/// 下单成功，携带订单与渠道拉起参数（`paymentPending`）或回放结果（`paymentConfirmed`）。
final class CloudServicePurchasePlaced extends CloudServicePurchaseOutcome {
  const CloudServicePurchasePlaced(this.result);

  final OrdersDevicePackagePurchaseResult result;
}

/// 目标设备不是带摄像头设备（`ORDER_DEVICE_REQUIREMENT_MISMATCH`）：
/// 客户端引导重新选择摄像机。
final class CloudServicePurchaseDeviceMismatch
    extends CloudServicePurchaseOutcome {
  const CloudServicePurchaseDeviceMismatch();
}

/// 套餐不存在或已停用（`ORDER_CLOUD_PLAN_NOT_FOUND`）：目录已重新拉取，
/// 页面提示后按新目录重新选择。
final class CloudServicePurchasePlanMissing
    extends CloudServicePurchaseOutcome {
  const CloudServicePurchasePlanMissing();
}

/// 服务端按目录实时价复核不通过（`expectedPriceMinor` 与目录不一致）：
/// 目录已重新拉取，页面提示后按新价重新确认，避免按旧价成交。
final class CloudServicePurchasePriceChanged
    extends CloudServicePurchaseOutcome {
  const CloudServicePurchasePriceChanged();
}

final class CloudServicePurchaseFailed extends CloudServicePurchaseOutcome {
  const CloudServicePurchaseFailed({required this.message});

  /// 空串表示无需提示（如请求取消）。
  final String message;
}

/// 云回看开通页状态：**法币目录为准**。
///
/// 展示名称、价格、划线原价、周期、回看天数与 App Store 商品 ID 全部来自服务端
/// 目录（`availablePackages`），客户端不本地硬编码、不本地换算；毛球余额与本页无关。
final class CloudServiceState {
  CloudServiceState({
    this.phase = CloudServicePhase.loading,
    this.deviceId = '',
    List<DeviceServicePackageOffer> offers =
        const <DeviceServicePackageOffer>[],
    this.currentPackage,
    this.expiresAt,
    this.applePayEnabled = false,
    this.error,
    this.submitting = false,
    this.pendingMethod,
  }) : offers = List<DeviceServicePackageOffer>.unmodifiable(offers);

  final CloudServicePhase phase;

  /// 当前取数的用户设备关系 ID（`availablePackages` 由服务端按该设备校验归属）。
  final String deviceId;

  /// 该设备可售的**云回看**法币档位（`packageType=5`），保持目录顺序。
  final List<DeviceServicePackageOffer> offers;

  /// 当前生效套餐；无生效套餐时为 `null`。
  final DeviceServicePackageOffer? currentPackage;

  /// 当前套餐到期时刻；无生效套餐时为 `null`。
  final DateTime? expiresAt;

  /// `ApplePayPhones` 白名单逐账号判定结果，与会员中心、毛球增购同口径：
  /// `false`（含所有 Android）只展示微信/支付宝；`true` 额外展示 App Store 内购入口。
  /// **iOS 上微信/支付宝入口始终保留**。
  final bool applePayEnabled;

  final String? error;

  /// 下单进行中（防重复提交）。
  final bool submitting;

  /// 正在下单的**渠道**（`null` = 没有在飞的下单）。
  ///
  /// 给「只把被点的那一枚渠道按钮置灰」用（用户口径 2026-11-02）：改造前页面只能拿到
  /// [submitting]，点微信会让微信与支付宝一起变灰，看起来像两个按钮同时被点了。
  /// 与 [submitting] 同生同灭（下单开始置值、返回前清空）。
  final OrdersPaymentMethod? pendingMethod;

  bool get isLoading => phase == CloudServicePhase.loading;

  bool get hasError => phase == CloudServicePhase.error;

  /// 该设备当前是否已有生效云回看权益。
  bool get hasActiveCloudPlayback =>
      currentPackage != null &&
      expiresAt != null &&
      expiresAt!.isAfter(DateTime.now().toUtc());

  CloudServiceState copyWith({
    CloudServicePhase? phase,
    String? deviceId,
    List<DeviceServicePackageOffer>? offers,
    Object? currentPackage = _unset,
    Object? expiresAt = _unset,
    bool? applePayEnabled,
    Object? error = _unset,
    bool? submitting,
    Object? pendingMethod = _unset,
  }) {
    return CloudServiceState(
      phase: phase ?? this.phase,
      deviceId: deviceId ?? this.deviceId,
      offers: offers ?? this.offers,
      currentPackage: identical(currentPackage, _unset)
          ? this.currentPackage
          : currentPackage as DeviceServicePackageOffer?,
      expiresAt: identical(expiresAt, _unset)
          ? this.expiresAt
          : expiresAt as DateTime?,
      applePayEnabled: applePayEnabled ?? this.applePayEnabled,
      error: identical(error, _unset) ? this.error : error as String?,
      submitting: submitting ?? this.submitting,
      pendingMethod: identical(pendingMethod, _unset)
          ? this.pendingMethod
          : pendingMethod as OrdersPaymentMethod?,
    );
  }
}

const Object _unset = Object();

/// 云回看开通页控制器：拉取**法币**目录（可售档位 + 当前生效套餐 + Apple 白名单）
/// 并创建待支付订单。
///
/// 分工：本控制器只负责「取目录」与「下单」；**支付渠道拉起、等待窗口与结果
/// 轮询归 `ServicePurchaseControllerNotifier`**（页面把下单返回的
/// `OrdersDevicePackagePurchaseResult.payment` 交给编排器）。支付渠道确认成功前
/// 不建立任何权益，权益一律以 `device_service_packages` 台账为准。
///
/// provider 的 family key 是**用户设备关系 ID**（改造前是毛球余额）：目录按设备
/// 校验归属与能力，余额与本页无关。
final class CloudServiceControllerNotifier extends Notifier<CloudServiceState> {
  CloudServiceControllerNotifier(this.deviceId);

  /// family key：目标设备的用户设备关系 ID；为空时展示兜底目录且不允许下单。
  final String deviceId;

  int _generation = 0;
  bool _disposed = false;

  @override
  CloudServiceState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
    });
    // 预览/测试无数据源时用预览仓库（与 profile 等页同一约定），
    // 不再保留「无仓库 → 本地扣毛球并回报成功」的假实现分支。
    // 有设备时先进加载态，由页面触发 [load]；无设备时不发请求，
    // 页面直接展示兜底目录并在下单前提示「暂无可用的摄像机设备」。
    return CloudServiceState(
      phase: deviceId.trim().isEmpty
          ? CloudServicePhase.content
          : CloudServicePhase.loading,
      deviceId: deviceId,
    );
  }

  DeviceServicePackageRepository? _ledgerRepository() {
    return ref.read(deviceServicePackageRepositoryProvider);
  }

  /// 在飞合并（§7.4 / TEST-06）：相邻挂载或重试同刻触发时只发一条目录请求。
  /// 原先只有 `_generation` 守卫 —— 第二次调用会把 generation 推进、把第一条的
  /// 结果丢掉，等于白跑一条 wire 请求。`load()` 无参数（deviceId 随 provider 固定），
  /// 所以用单槽即可；槽位在完成后自动释放 ⇒ 失败后的重试仍会真的重发。
  final InFlightTask<void> _loadTask = InFlightTask<void>();

  /// 拉取该设备的法币云服务目录；deviceId 为空时不发请求（页面展示兜底目录）。
  Future<void> load() {
    if (deviceId.trim().isEmpty) return Future<void>.value();
    if (_ledgerRepository() == null) return Future<void>.value();
    return _loadTask.run(_load);
  }

  Future<void> _load() async {
    final repository = _ledgerRepository();
    if (repository == null) return;
    final generation = ++_generation;
    state = state.copyWith(phase: CloudServicePhase.loading, error: null);
    final result = await repository.getServicePackageCatalog(
      deviceId: deviceId,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case OrdersSucceeded<DeviceServicePackageCatalog>(:final value):
        state = CloudServiceState(
          phase: CloudServicePhase.content,
          deviceId: value.deviceId.isEmpty ? deviceId : value.deviceId,
          offers: value.cloudPlaybackOffers,
          currentPackage: value.currentPackage,
          expiresAt: value.expiresAt,
          applePayEnabled: value.applePayEnabled,
        );
      case OrdersFailed<DeviceServicePackageCatalog>(:final failure):
        if (failure.kind == OrdersFailureKind.cancelled) return;
        state = state.copyWith(
          phase: CloudServicePhase.error,
          error: ref.read(ordersMessagesProvider).presentFailure(failure),
        );
    }
  }

  /// 创建待支付订单（法币）。
  ///
  /// [expectedPriceMinor] 传确认页展示的目录价，服务端按目录实时价复核，不一致时
  /// 返回 [CloudServicePurchasePriceChanged] 且不产生订单。
  Future<CloudServicePurchaseOutcome> purchase({
    required String packageId,
    required int expectedPriceMinor,
    required OrdersPaymentMethod paymentMethod,
  }) async {
    if (state.submitting) {
      return const CloudServicePurchaseFailed(message: '');
    }
    if (deviceId.trim().isEmpty) {
      return CloudServicePurchaseFailed(
        message: ref.read(ordersMessagesProvider).cameraRequiredNotice,
      );
    }
    final repository =
        ref.read(ordersRepositoryProvider) ??
        PreviewOrdersRepository(language: ref.read(appLanguageProvider));
    final generation = ++_generation;
    state = state.copyWith(
      submitting: true,
      pendingMethod: paymentMethod,
      error: null,
    );
    final result = await repository.purchaseDeviceServicePackage(
      deviceId: deviceId,
      packageId: packageId,
      paymentMethod: paymentMethod,
      expectedPriceMinor: expectedPriceMinor,
    );
    if (_disposed || generation != _generation) {
      return const CloudServicePurchaseFailed(message: '');
    }
    state = state.copyWith(submitting: false, pendingMethod: null);
    switch (result) {
      case OrdersSucceeded<OrdersDevicePackagePurchaseResult>(:final value):
        return CloudServicePurchasePlaced(value);
      case OrdersFailed<OrdersDevicePackagePurchaseResult>(:final failure):
        if (failure.kind == OrdersFailureKind.cancelled) {
          return const CloudServicePurchaseFailed(message: '');
        }
        if (failure.kind == OrdersFailureKind.deviceRequirementMismatch) {
          return const CloudServicePurchaseDeviceMismatch();
        }
        if (failure.kind == OrdersFailureKind.notFound &&
            failure.serverCode == 'ORDER_CLOUD_PLAN_NOT_FOUND') {
          unawaited(load());
          return const CloudServicePurchasePlanMissing();
        }
        if (failure.serverCode == 'ORDER_PRICE_CHANGED') {
          // 目录实时价与确认页展示价不一致：不产生订单，按新目录重新确认。
          // 显式按 code 判定，避免把幂等冲突等其它 conflict 误当成改价。
          unawaited(load());
          return const CloudServicePurchasePriceChanged();
        }
        return CloudServicePurchaseFailed(
          message: ref.read(ordersMessagesProvider).presentFailure(failure),
        );
    }
  }

  /// 支付完成后刷新目录（生效套餐与到期时间以服务端为准）。
  Future<void> refresh() => load();
}

final cloudServiceStateProvider = NotifierProvider.autoDispose
    .family<CloudServiceControllerNotifier, CloudServiceState, String>(
      CloudServiceControllerNotifier.new,
    );
