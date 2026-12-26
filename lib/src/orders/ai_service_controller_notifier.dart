// 法币「全能 AI」开通控制器。
//
// 服务支付化改造（§C4）后本页与云回看落地页同构：目录来自法币设备套餐目录
// （`GET /furball_home/orders/devices/{deviceId}/service_packages` 的
// `availablePackages` 中 `packageType=6` 的档位），下单走
// `POST .../service_packages/purchase` 创建待支付订单；支付渠道拉起、等待窗口与
// 待确认轮询交给 `ServicePurchaseControllerNotifier`。
//
// 改造前这里是毛球直购：拉 `GET /orders/ai_service` 概览（余额 + 毛球目录），
// 余额不足返回 [AiServiceActivationInsufficientPoints] 由页面弹「购买毛球」。
// 毛球预检、余额入参与本地扣减分支已整体删除。

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/in_flight_task.dart';
import '../app/providers/app_providers.dart';
import 'device_service_package_models.dart';
import 'device_service_package_repository.dart';
import 'orders_models.dart';
import 'orders_repository.dart';

enum AiServicePhase { loading, content, error }

/// 法币下单结果：页面据此决定拉起支付渠道、提示重新选设备或提示失败。
sealed class AiServicePurchaseOutcome {
  const AiServicePurchaseOutcome();
}

/// 下单成功，携带订单与渠道拉起参数（`paymentPending`）或回放结果（`paymentConfirmed`）。
final class AiServicePurchasePlaced extends AiServicePurchaseOutcome {
  const AiServicePurchasePlaced(this.result);

  final OrdersDevicePackagePurchaseResult result;
}

/// 目标设备不满足全能 AI 的设备能力要求（`ORDER_DEVICE_REQUIREMENT_MISMATCH`）。
final class AiServicePurchaseDeviceMismatch extends AiServicePurchaseOutcome {
  const AiServicePurchaseDeviceMismatch();
}

/// 套餐不存在或已停用：目录已重新拉取，页面提示后按新目录重新选择。
final class AiServicePurchasePlanMissing extends AiServicePurchaseOutcome {
  const AiServicePurchasePlanMissing();
}

/// 服务端按目录实时价复核不通过（`ORDER_PRICE_CHANGED`）：目录已重新拉取。
final class AiServicePurchasePriceChanged extends AiServicePurchaseOutcome {
  const AiServicePurchasePriceChanged();
}

final class AiServicePurchaseFailed extends AiServicePurchaseOutcome {
  const AiServicePurchaseFailed({required this.message});

  /// 空串表示无需提示（如请求取消）。
  final String message;
}

/// 全能 AI 开通页状态：**法币目录为准**。
///
/// 展示名称、描述、价格、划线原价、时长与 App Store 商品 ID 全部来自服务端目录；
/// 毛球余额与本页无关。
final class AiServiceState {
  AiServiceState({
    this.phase = AiServicePhase.loading,
    this.deviceId = '',
    List<DeviceServicePackageOffer> packages =
        const <DeviceServicePackageOffer>[],
    this.currentPackage,
    this.expiresAt,
    this.applePayEnabled = false,
    this.error,
    this.submitting = false,
    this.pendingMethod,
  }) : packages = List<DeviceServicePackageOffer>.unmodifiable(packages);

  final AiServicePhase phase;

  /// 当前取数的用户设备关系 ID。
  final String deviceId;

  /// 该设备可售的**全能 AI** 法币档位（`packageType=6`），保持目录顺序。
  final List<DeviceServicePackageOffer> packages;

  /// 当前生效套餐；无生效套餐时为 `null`。
  final DeviceServicePackageOffer? currentPackage;

  /// 当前套餐到期时刻；无生效套餐时为 `null`。
  final DateTime? expiresAt;

  /// `ApplePayPhones` 白名单逐账号判定结果，语义与会员中心、毛球增购一致。
  final bool applePayEnabled;

  final String? error;

  /// 下单进行中（防重复提交）。
  final bool submitting;

  /// 正在下单的**渠道**（`null` = 没有在飞的下单）：给「只把被点的那一枚渠道按钮置灰」
  /// 用（用户口径 2026-11-02，与云回看开通页同一口径）。与 [submitting] 同生同灭。
  final OrdersPaymentMethod? pendingMethod;

  bool get isLoading => phase == AiServicePhase.loading;

  bool get hasError => phase == AiServicePhase.error;

  /// 该设备当前是否已有生效的全能 AI 权益（含组合包）。
  bool get hasActiveAllRoundAi {
    final current = currentPackage;
    if (current == null) return false;
    if (expiresAt == null || !expiresAt!.isAfter(DateTime.now().toUtc())) {
      return false;
    }
    return current.packageType == DeviceServicePackageType.allRoundAi ||
        current.packageType == DeviceServicePackageType.allRoundAiAndCloud;
  }

  AiServiceState copyWith({
    AiServicePhase? phase,
    String? deviceId,
    List<DeviceServicePackageOffer>? packages,
    Object? currentPackage = _unset,
    Object? expiresAt = _unset,
    bool? applePayEnabled,
    Object? error = _unset,
    bool? submitting,
    Object? pendingMethod = _unset,
  }) {
    return AiServiceState(
      phase: phase ?? this.phase,
      deviceId: deviceId ?? this.deviceId,
      packages: packages ?? this.packages,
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

/// provider family key。
///
/// 改造前还带 `initialBalance`（毛球余额），现已摘除——目录与下单都按设备校验
/// 归属与能力，余额与本页无关。
typedef AiServiceControllerArgs = ({String license, String deviceId});

/// 全能 AI 开通页控制器：拉取法币目录并创建待支付订单。
///
/// 分工与云回看落地页一致：本控制器只管「取目录」与「下单」，支付编排归
/// `ServicePurchaseControllerNotifier`（页面把下单返回的
/// `OrdersDevicePackagePurchaseResult.payment` 交给它）。
final class AiServiceControllerNotifier extends Notifier<AiServiceState> {
  AiServiceControllerNotifier(this.args);

  final AiServiceControllerArgs args;

  int _generation = 0;
  bool _disposed = false;

  DeviceServicePackageRepository? get _repository =>
      ref.read(deviceServicePackageRepositoryProvider);

  @override
  AiServiceState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
    });
    return AiServiceState(
      phase: args.deviceId.trim().isEmpty
          ? AiServicePhase.content
          : AiServicePhase.loading,
      deviceId: args.deviceId,
    );
  }

  /// 在飞合并（§7.4 / TEST-06）：相邻挂载或重试同刻触发时只发一条目录请求。
  /// 原先只有 `_generation` 守卫 —— 第二次调用会把 generation 推进、把第一条的
  /// 结果丢掉，等于白跑一条 wire 请求。`load()` 无参数（deviceId 随 args 固定），
  /// 所以用单槽即可；槽位在完成后自动释放 ⇒ 失败后的重试仍会真的重发。
  final InFlightTask<void> _loadTask = InFlightTask<void>();

  /// 拉取该设备的法币目录并筛出全能 AI 档位。
  Future<void> load() {
    if (args.deviceId.trim().isEmpty) return Future<void>.value();
    if (_repository == null) return Future<void>.value();
    return _loadTask.run(_load);
  }

  Future<void> _load() async {
    final repository = _repository;
    if (repository == null) return;
    final generation = ++_generation;
    state = state.copyWith(phase: AiServicePhase.loading, error: null);
    final result = await repository.getServicePackageCatalog(
      deviceId: args.deviceId,
    );
    if (_disposed || generation != _generation) return;
    switch (result) {
      case OrdersSucceeded<DeviceServicePackageCatalog>(:final value):
        state = AiServiceState(
          phase: AiServicePhase.content,
          deviceId: value.deviceId.isEmpty ? args.deviceId : value.deviceId,
          packages: value.offersOfType(DeviceServicePackageType.allRoundAi),
          currentPackage: value.currentPackage,
          expiresAt: value.expiresAt,
          applePayEnabled: value.applePayEnabled,
        );
      case OrdersFailed<DeviceServicePackageCatalog>(:final failure):
        if (failure.kind == OrdersFailureKind.cancelled) return;
        state = state.copyWith(
          phase: AiServicePhase.error,
          error: ref.read(ordersMessagesProvider).presentFailure(failure),
        );
    }
  }

  /// 创建待支付订单（法币）。
  Future<AiServicePurchaseOutcome> purchase({
    required String packageId,
    required int expectedPriceMinor,
    required OrdersPaymentMethod paymentMethod,
  }) async {
    if (state.submitting) {
      return const AiServicePurchaseFailed(message: '');
    }
    if (args.deviceId.trim().isEmpty) {
      return AiServicePurchaseFailed(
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
      deviceId: args.deviceId,
      packageId: packageId,
      paymentMethod: paymentMethod,
      expectedPriceMinor: expectedPriceMinor,
    );
    if (_disposed || generation != _generation) {
      return const AiServicePurchaseFailed(message: '');
    }
    state = state.copyWith(submitting: false, pendingMethod: null);
    switch (result) {
      case OrdersSucceeded<OrdersDevicePackagePurchaseResult>(:final value):
        return AiServicePurchasePlaced(value);
      case OrdersFailed<OrdersDevicePackagePurchaseResult>(:final failure):
        if (failure.kind == OrdersFailureKind.cancelled) {
          return const AiServicePurchaseFailed(message: '');
        }
        if (failure.kind == OrdersFailureKind.deviceRequirementMismatch) {
          return const AiServicePurchaseDeviceMismatch();
        }
        if (failure.kind == OrdersFailureKind.notFound) {
          unawaited(load());
          return const AiServicePurchasePlanMissing();
        }
        if (failure.serverCode == 'ORDER_PRICE_CHANGED') {
          unawaited(load());
          return const AiServicePurchasePriceChanged();
        }
        return AiServicePurchaseFailed(
          message: ref.read(ordersMessagesProvider).presentFailure(failure),
        );
    }
  }

  /// 支付完成后刷新目录（生效套餐与到期时间以服务端为准）。
  Future<void> refresh() => load();
}

/// 按（license, deviceId）区分的全能 AI 开通页状态。
final aiServiceStateProvider = NotifierProvider.autoDispose
    .family<
      AiServiceControllerNotifier,
      AiServiceState,
      AiServiceControllerArgs
    >(AiServiceControllerNotifier.new);
