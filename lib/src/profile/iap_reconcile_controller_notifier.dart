import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/profile_providers.dart';
import '../orders/orders_models.dart';
import '../orders/orders_repository.dart';
import '../payments/iap_gateway.dart';
import '../payments/iap_models.dart';
import 'profile_data_controller_notifier.dart';
import 'profile_membership_controller_notifier.dart';
import 'profile_orders_controller_notifier.dart';

/// App Store 内购补单/恢复协调器状态。
///
/// 状态仅用于日志与幂等观察，无页面直接展示需求。
final class IapReconcileState {
  const IapReconcileState({
    this.observing = false,
    this.verifiedCount = 0,
    this.droppedCount = 0,
    this.retryCount = 0,
  });

  /// 是否已订阅 StoreKit 新交易事件。
  final bool observing;

  /// 已结算（verify 成功并 finish）的交易数。
  final int verifiedCount;

  /// 已按业务丢弃（400/404 后 finish）的交易数。
  final int droppedCount;

  /// 暂保留待重试（5xx/网络等）的交易数。
  final int retryCount;

  IapReconcileState copyWith({
    bool? observing,
    int? verifiedCount,
    int? droppedCount,
    int? retryCount,
  }) {
    return IapReconcileState(
      observing: observing ?? this.observing,
      verifiedCount: verifiedCount ?? this.verifiedCount,
      droppedCount: droppedCount ?? this.droppedCount,
      retryCount: retryCount ?? this.retryCount,
    );
  }
}

/// iOS App Store 内购补单协调器（登录会话级）。
///
/// 职责（仅 iOS 生效，其他平台/网关缺失时全部静默 no-op）：
/// - 登录后 [start]：先订阅 StoreKit 新交易事件流（收到不 finish），
///   再补单历史未结算交易；
/// - 每个交易上送 `POST /orders/apple/verify`：成功 → finish；
///   400/404/412（凭证无效/商品不可用/档位不匹配）→ finish 丢弃；5xx/网络/超时
///   → 保留交易待下次重试（绝不 finish，避免凭证丢失后无法结算）；
/// - 到账（毛球/会员激活或排期）后刷新钱包与会员中心；
/// - [stop]/dispose：退订事件流并通知原生停止监听，防泄漏；
/// - 同一交易并发去重（_processing），[start] 幂等防重入。
final class IapReconcileControllerNotifier extends Notifier<IapReconcileState> {
  IapGateway? _gateway;
  StreamSubscription<IapPendingTransaction>? _eventSubscription;
  final Set<String> _processing = <String>{};
  bool _started = false;

  static bool get _isIos =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  IapReconcileState build() {
    ref.onDispose(() {
      _started = false;
      unawaited(_eventSubscription?.cancel());
      _eventSubscription = null;
      _gateway = null;
    });
    return const IapReconcileState();
  }

  bool get isIos => _isIos;

  /// 登录会话开始：订阅新交易并补单历史 pending（幂等，可安全重复调用）。
  ///
  /// 订阅先于原生 startObserving 生效（网关内部先建 Dart 监听再通知原生），
  /// 监听空窗期漏收的交易由 [reconcilePending] 兜底补上。
  Future<void> start() async {
    if (_started) return;
    if (!_isIos) return;
    final gateway = ref.read(iapGatewayProvider);
    final repository = ref.read(ordersRepositoryProvider);
    if (gateway == null || repository == null) return;
    if (!await gateway.isSupported()) return;
    _gateway = gateway;
    _started = true;
    _eventSubscription = gateway.startObserving().listen(
      (entry) => unawaited(_handleEntry(entry)),
      onError: (Object error) {
        // 事件流异常不中断协调：pending 兜底仍可补单。
      },
    );
    state = state.copyWith(observing: true);
    await reconcilePending();
  }

  /// 登录会话结束：退订事件并停止原生监听（dispose 也会调用）。
  Future<void> stop() async {
    if (!_started) return;
    _started = false;
    await _eventSubscription?.cancel();
    _eventSubscription = null;
    final gateway = _gateway;
    _gateway = null;
    if (gateway != null && _isIos) {
      await gateway.stopObserving();
    }
    state = state.copyWith(observing: false);
  }

  /// 补单：把当前未结算的 StoreKit 交易逐个上送校验。
  Future<void> reconcilePending() async {
    final gateway = _gateway ?? ref.read(iapGatewayProvider);
    if (gateway == null || !_isIos) return;
    final List<IapPendingTransaction> pending;
    try {
      pending = await gateway.pendingTransactions();
    } on Object {
      return; // 原生异常不阻断会话。
    }
    for (final entry in pending) {
      await _handleEntry(entry);
    }
  }

  /// 恢复购买（会员中心「恢复购买」入口）：currentEntitlements + 未结算
  /// 交易上送校验，随后强制刷新会员中心。幂等，可重复触发。
  Future<void> restorePurchases() async {
    final gateway = _gateway ?? ref.read(iapGatewayProvider);
    if (gateway == null || !_isIos) return;
    final List<IapPendingTransaction> entitlements;
    try {
      entitlements = await gateway.restore();
    } on Object {
      return;
    }
    for (final entry in entitlements) {
      await _handleEntry(entry);
    }
    await reconcilePending();
    await _refreshMembership();
  }

  Future<void> _handleEntry(IapPendingTransaction entry) async {
    final signedTransaction = entry.signedTransaction;
    if (signedTransaction.isEmpty) return;
    if (!_processing.add(entry.transactionId)) return; // 并发去重。
    final repository = ref.read(ordersRepositoryProvider);
    try {
      if (repository == null) return;
      final result = await repository.verifyAppleTransaction(
        signedTransaction: signedTransaction,
      );
      switch (result) {
        case OrdersSucceeded<OrdersAppleVerifyResult>(:final value):
          await _refreshByResult(value);
          await _finish(entry.transactionId);
          state = state.copyWith(verifiedCount: state.verifiedCount + 1);
        case OrdersFailed<OrdersAppleVerifyResult>(:final failure):
          await _onVerifyFailure(failure, entry.transactionId);
      }
    } finally {
      _processing.remove(entry.transactionId);
    }
  }

  Future<void> _onVerifyFailure(
    OrdersFailure failure,
    String transactionId,
  ) async {
    // 400/404/412（凭证无效/商品不可用/折扣档位不匹配）：客户端无法再结算，
    // finish 丢弃避免每次启动反复重试。
    if (failure.kind == OrdersFailureKind.appleTransactionInvalid ||
        failure.kind == OrdersFailureKind.notFound ||
        failure.kind == OrdersFailureKind.appleProductLevelMismatch) {
      await _finish(transactionId);
      state = state.copyWith(droppedCount: state.droppedCount + 1);
      return;
    }
    // 会话失效：暂停监听，重新登录后再 start 补单。
    if (failure.kind == OrdersFailureKind.unauthenticated) {
      await stop();
      return;
    }
    if (failure.kind == OrdersFailureKind.cancelled) return;
    // 5xx/网络/超时等瞬时失败：保留交易（不 finish），下次重试。
    state = state.copyWith(retryCount: state.retryCount + 1);
  }

  Future<void> _refreshByResult(OrdersAppleVerifyResult value) async {
    switch (value.resultCode) {
      case OrdersAppleVerifyResultCode.pointsCredited:
        await ref.read(profileDataStateProvider.notifier).loadWallet();
      case OrdersAppleVerifyResultCode.membershipActivated:
      case OrdersAppleVerifyResultCode.membershipScheduled:
        await _refreshMembership();
      case OrdersAppleVerifyResultCode.devicePackageActivated:
        // 设备云服务套餐（DP 订单）由后台补单结算：刷新「我的订单」让该笔订单
        // 立刻呈现为已支付。
        //
        // 设备级权益台账（`deviceServicePackageStateProvider` /
        // `cloudServiceStateProvider`）都是 **autoDispose 的 family**（按 license /
        // 设备关系 ID 取数），用户下次进入设备页或云回看页会重新拉取；这里拿不到
        // license，也不应为此把整族实例常驻，故不逐个推送。
        await ref.read(profileOrdersStateProvider.notifier).loadOrders();
      case OrdersAppleVerifyResultCode.unknown:
        break;
    }
  }

  Future<void> _refreshMembership() async {
    final results = await ref
        .read(profileMembershipStateProvider.notifier)
        .load(refresh: true);
    if (!ref.mounted) return;
    if (results.$1 case OrdersSucceeded<OrdersMembershipCenter>(
      value: final center,
    )) {
      final schedule = switch (results.$2) {
        OrdersSucceeded<OrdersMembershipSchedule>(value: final value) => value,
        _ => null,
      };
      ref
          .read(profileSnapshotStateProvider.notifier)
          .updateMembership(center: center, schedule: schedule);
    }
  }

  Future<void> _finish(String transactionId) async {
    final gateway = _gateway ?? ref.read(iapGatewayProvider);
    if (gateway == null) return;
    await gateway.finish(transactionId);
  }
}

final iapReconcileStateProvider =
    NotifierProvider<IapReconcileControllerNotifier, IapReconcileState>(
      IapReconcileControllerNotifier.new,
    );
