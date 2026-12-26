// 智能喂食「开通」控制器（法币购买）。
//
// 数据来源：`GET /furball_home/orders/devices/{deviceId}/service_packages` 的
// `availablePackages` 里 `packageType=9`（[DeviceServicePackageType.smartFeeding]）
// 的档位；下单走 `POST .../service_packages/purchase`。
//
// 分工与云回看 / 全能 AI 落地页一致：本控制器只负责「取目录 + 选档 + 下单」，
// 支付渠道拉起、等待窗口与结果轮询交给 `DeviceServicePaymentRunner`；权益生效前
// 不建立任何本地状态（开通成功后刷新智能喂食状态即为准）。

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../orders/device_service_package_models.dart';
import '../orders/orders_models.dart';
import '../orders/orders_repository.dart';

enum SmartFeedingPurchasePhase { loading, content, error }

/// 下单结果：页面据此拉起渠道或提示（与云回看页同构）。
sealed class SmartFeedingPurchaseOutcome {
  const SmartFeedingPurchaseOutcome();
}

/// 已创建待支付订单（`paymentPending`）或服务端回放已支付结果。
final class SmartFeedingPurchasePlaced extends SmartFeedingPurchaseOutcome {
  const SmartFeedingPurchasePlaced(this.result);

  final OrdersDevicePackagePurchaseResult result;
}

/// 目标设备不满足该套餐的设备要求（`ORDER_DEVICE_REQUIREMENT_MISMATCH`）。
final class SmartFeedingPurchaseDeviceMismatch
    extends SmartFeedingPurchaseOutcome {
  const SmartFeedingPurchaseDeviceMismatch();
}

/// 套餐不存在或已停用：目录已重新拉取，页面提示后按新目录重新选择。
final class SmartFeedingPurchasePlanMissing
    extends SmartFeedingPurchaseOutcome {
  const SmartFeedingPurchasePlanMissing();
}

/// 服务端按目录实时价复核不通过：目录已重新拉取，页面提示后按新价重新确认。
final class SmartFeedingPurchasePriceChanged
    extends SmartFeedingPurchaseOutcome {
  const SmartFeedingPurchasePriceChanged();
}

/// 其它失败；[message] 是可直接展示的文案（空串表示无需提示）。
final class SmartFeedingPurchaseFailed extends SmartFeedingPurchaseOutcome {
  const SmartFeedingPurchaseFailed({required this.message});

  final String message;
}

final class SmartFeedingPurchaseState {
  SmartFeedingPurchaseState({
    this.phase = SmartFeedingPurchasePhase.loading,
    List<DeviceServicePackageOffer> offers =
        const <DeviceServicePackageOffer>[],
    this.selectedPackageId,
    this.applePayEnabled = false,
    this.error,
    this.submitting = false,
    this.pendingMethod,
  }) : offers = List<DeviceServicePackageOffer>.unmodifiable(offers);

  final SmartFeedingPurchasePhase phase;

  /// 该设备可售的智能喂食档位（`packageType=9`），保持目录顺序。
  final List<DeviceServicePackageOffer> offers;

  /// 用户选中的档位 ID；为空 / 不在目录里时回退到第一档。
  final String? selectedPackageId;

  /// `ApplePayPhones` 白名单逐账号判定结果（渠道可见性与云回看页同源）。
  final bool applePayEnabled;

  final String? error;

  /// 下单进行中（防重复提交）。
  final bool submitting;

  /// 正在下单的渠道（只把被点的那一枚置灰）。
  final OrdersPaymentMethod? pendingMethod;

  bool get isLoading => phase == SmartFeedingPurchasePhase.loading;

  bool get hasError => phase == SmartFeedingPurchasePhase.error;

  /// 当前选中档位：选中的 ID 不在目录里（目录刷新后）时回退第一档。
  DeviceServicePackageOffer? get selectedOffer {
    if (offers.isEmpty) return null;
    final id = selectedPackageId;
    if (id != null) {
      for (final offer in offers) {
        if (offer.packageId == id) return offer;
      }
    }
    return offers.first;
  }

  SmartFeedingPurchaseState copyWith({
    SmartFeedingPurchasePhase? phase,
    List<DeviceServicePackageOffer>? offers,
    Object? selectedPackageId = _unset,
    bool? applePayEnabled,
    Object? error = _unset,
    bool? submitting,
    Object? pendingMethod = _unset,
  }) {
    return SmartFeedingPurchaseState(
      phase: phase ?? this.phase,
      offers: offers ?? this.offers,
      selectedPackageId: identical(selectedPackageId, _unset)
          ? this.selectedPackageId
          : selectedPackageId as String?,
      applePayEnabled: applePayEnabled ?? this.applePayEnabled,
      error: identical(error, _unset) ? this.error : error as String?,
      submitting: submitting ?? this.submitting,
      pendingMethod: identical(pendingMethod, _unset)
          ? this.pendingMethod
          : pendingMethod as OrdersPaymentMethod?,
    );
  }

  static const Object _unset = Object();
}

/// family key 是**用户设备关系 ID**（不是 license）：目录与下单都由服务端按它
/// 校验设备归属与能力。
final class SmartFeedingPurchaseControllerNotifier
    extends Notifier<SmartFeedingPurchaseState> {
  SmartFeedingPurchaseControllerNotifier(this.deviceId);

  final String deviceId;

  int _generation = 0;
  bool _disposed = false;

  @override
  SmartFeedingPurchaseState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
    });
    return SmartFeedingPurchaseState(
      // 没有 deviceId 时不发请求，直接进内容态展示「暂无可购买套餐」。
      phase: deviceId.trim().isEmpty
          ? SmartFeedingPurchasePhase.content
          : SmartFeedingPurchasePhase.loading,
    );
  }

  /// 拉取该设备的套餐目录并筛出智能喂食档位。
  Future<void> load() async {
    final repository = ref.read(deviceServicePackageRepositoryProvider);
    if (repository == null || deviceId.trim().isEmpty) {
      // 未装配真实数据源（预览 / 演示）：不伪造档位与价格。
      state = state.copyWith(
        phase: SmartFeedingPurchasePhase.content,
        offers: const <DeviceServicePackageOffer>[],
      );
      return;
    }
    final generation = ++_generation;
    state = state.copyWith(
      phase: SmartFeedingPurchasePhase.loading,
      error: null,
    );
    final result = await repository.getServicePackageCatalog(
      deviceId: deviceId,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case OrdersSucceeded<DeviceServicePackageCatalog>(:final value):
        state = SmartFeedingPurchaseState(
          phase: SmartFeedingPurchasePhase.content,
          offers: value.offersOfType(DeviceServicePackageType.smartFeeding),
          applePayEnabled: value.applePayEnabled,
        );
      case OrdersFailed<DeviceServicePackageCatalog>(:final failure):
        if (failure.kind == OrdersFailureKind.cancelled) return;
        state = state.copyWith(
          phase: SmartFeedingPurchasePhase.error,
          error: ref.read(ordersMessagesProvider).presentFailure(failure),
        );
    }
  }

  /// 选择档位（同一档重复点击忽略，避免无意义重建）。
  void select(String packageId) {
    if (state.selectedPackageId == packageId) return;
    state = state.copyWith(selectedPackageId: packageId);
  }

  /// 创建待支付订单（法币）。
  ///
  /// [expectedPriceMinor] 传浮层展示的目录价，服务端按目录实时价复核，不一致时
  /// 返回 [SmartFeedingPurchasePriceChanged] 且不产生订单。
  Future<SmartFeedingPurchaseOutcome> purchase(
    OrdersPaymentMethod method,
  ) async {
    if (state.submitting) {
      return const SmartFeedingPurchaseFailed(message: '');
    }
    final targetDeviceId = deviceId.trim();
    if (targetDeviceId.isEmpty) {
      return const SmartFeedingPurchaseDeviceMismatch();
    }
    final offer = state.selectedOffer;
    if (offer == null) return const SmartFeedingPurchasePlanMissing();
    final repository = ref.read(ordersRepositoryProvider);
    if (repository == null) {
      // 预览 / 演示没有真实支付链路：不假装下单成功。
      return const SmartFeedingPurchaseFailed(message: '');
    }
    final generation = ++_generation;
    state = state.copyWith(
      submitting: true,
      pendingMethod: method,
      error: null,
    );
    final result = await repository.purchaseDeviceServicePackage(
      deviceId: targetDeviceId,
      packageId: offer.packageId,
      paymentMethod: method,
      expectedPriceMinor: offer.priceMinor,
    );
    if (_disposed || generation != _generation) {
      return const SmartFeedingPurchaseFailed(message: '');
    }
    state = state.copyWith(submitting: false, pendingMethod: null);
    switch (result) {
      case OrdersSucceeded<OrdersDevicePackagePurchaseResult>(:final value):
        return SmartFeedingPurchasePlaced(value);
      case OrdersFailed<OrdersDevicePackagePurchaseResult>(:final failure):
        if (failure.kind == OrdersFailureKind.cancelled) {
          return const SmartFeedingPurchaseFailed(message: '');
        }
        if (failure.kind == OrdersFailureKind.deviceRequirementMismatch) {
          return const SmartFeedingPurchaseDeviceMismatch();
        }
        if (failure.kind == OrdersFailureKind.notFound &&
            failure.serverCode == 'ORDER_CLOUD_PLAN_NOT_FOUND') {
          unawaited(load());
          return const SmartFeedingPurchasePlanMissing();
        }
        if (failure.serverCode == 'ORDER_PRICE_CHANGED') {
          unawaited(load());
          return const SmartFeedingPurchasePriceChanged();
        }
        return SmartFeedingPurchaseFailed(
          message: ref.read(ordersMessagesProvider).presentFailure(failure),
        );
    }
  }
}

final smartFeedingPurchaseStateProvider = NotifierProvider.autoDispose
    .family<
      SmartFeedingPurchaseControllerNotifier,
      SmartFeedingPurchaseState,
      String
    >(SmartFeedingPurchaseControllerNotifier.new);
