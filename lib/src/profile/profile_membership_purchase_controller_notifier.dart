import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_foreground_provider.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/profile_providers.dart';
import '../first_use/first_use_repository.dart' show SecureUuidV7Generator;
import '../network/api_transport_types.dart';
import '../orders/orders_models.dart';
import '../orders/orders_repository.dart';
import 'profile_membership_controller_notifier.dart';
import 'profile_membership_types.dart';

ProfileMembershipPurchase _withIdempotencyKey(
  ProfileMembershipPurchase purchase,
  String idempotencyKey,
) => ProfileMembershipPurchase(
  planId: purchase.planId,
  cycle: purchase.cycle,
  intent: purchase.intent,
  method: purchase.method,
  orderedAt: purchase.orderedAt,
  effectiveAt: purchase.effectiveAt,
  expiryAt: purchase.expiryAt,
  queuePosition: purchase.queuePosition,
  amountMinor: purchase.amountMinor,
  predecessorName: purchase.predecessorName,
  serverPlanId: purchase.serverPlanId,
  orderId: purchase.orderId,
  idempotencyKey: idempotencyKey,
  appleProductId: purchase.appleProductId,
  amountDisplayLabel: purchase.amountDisplayLabel,
);

String _newIdempotencyKey() => SecureUuidV7Generator().generate();

final class ProfileMembershipPurchaseFlowData {
  const ProfileMembershipPurchaseFlowData({
    this.overlay,
    this.pendingPurchase,
    this.completedPurchase,
    this.pendingPaymentPurchase,
    this.submitting = false,
    this.pendingChecking = false,
    this.pendingTimedOut = false,
  });

  final ProfileMembershipOverlay? overlay;
  final ProfileMembershipPurchase? pendingPurchase;
  final ProfileMembershipPurchase? completedPurchase;
  final ProfileMembershipPurchase? pendingPaymentPurchase;
  final bool submitting;
  final bool pendingChecking;

  /// 待确认轮询跑满上限（20 次 × 3 秒 ≈ 1 分钟）仍未认领到排期：页面切到
  /// 「未等到支付结果」，给出刷新与返回两个明确出口，不再无限转圈。
  final bool pendingTimedOut;
}

final class ProfileMembershipPurchaseControllerNotifier
    extends Notifier<ProfileMembershipPurchaseFlowData> {
  RequestCancellation? _cancellation;
  Timer? _pendingTimer;
  ProfileMembershipPurchase? Function(ProfileMembershipPurchase)? _resolver;
  int _pendingAttempts = 0;

  @override
  ProfileMembershipPurchaseFlowData build() {
    ref.onDispose(() {
      _cancellation?.cancel();
      _pendingTimer?.cancel();
      _resolver = null;
    });
    return const ProfileMembershipPurchaseFlowData();
  }

  /// 直接下单：协议已在套餐页确认，点渠道即调用购买。
  ///
  /// 2026-09-21 起不再经过「确认订单」浮层（用户口径：确认协议后点微信/支付宝
  /// 就直接去调起支付），overlay 保持套餐页；幂等键沿用同一笔待支付购买，
  /// 避免同一单重复建单。
  void beginDirect(ProfileMembershipPurchase purchase) {
    // 同一笔订单重试沿用幂等键（服务端回放首次结果，不重复建单）；换渠道 /
    // 换套餐就是另一笔订单，必须换新键 —— 否则服务端按「同键不同参数」回
    // 409 ORDER_IDEMPOTENCY_CONFLICT（用户从微信返回后再点支付宝即命中）。
    //
    // 但**订单号已经拿到**（`orderId != null`）时不能再沿用：那说明上一次已经把
    // 预支付参数交给渠道了，再点渠道只可能是「用户在微信/支付宝里取消后回来重付」，
    // 而那张预支付单已经作废。沿用旧键会让服务端回放一张死单，返回
    // `UPSTREAM_UNAVAILABLE`(503) / `ORDER_RESOURCE_NOT_FOUND`(404)，用户看到的
    // 就是「服务暂时不可用，请稍后再试」或「订单或账户不存在」（用户 2026-09-24 反馈）。
    final pending = state.pendingPurchase;
    final reuseKey =
        pending != null &&
        pending.orderId == null &&
        pending.sameOrderAs(purchase);
    final idempotencyKey = reuseKey
        ? pending.idempotencyKey ?? _newIdempotencyKey()
        : _newIdempotencyKey();
    state = ProfileMembershipPurchaseFlowData(
      overlay: ProfileMembershipOverlay.package,
      pendingPurchase: _withIdempotencyKey(purchase, idempotencyKey),
      submitting: state.submitting,
      pendingChecking: state.pendingChecking,
    );
  }

  /// 下单返回订单号后回写待支付购买。
  ///
  /// 页面在拉起支付渠道前会把这份「带 `orderId` 的购买」交给
  /// `_launchMembershipPayment`，而它的 `identical(_pendingMembershipPurchase, …)`
  /// 守卫比的正是状态里的 `pendingPurchase`。不回写的话，传入的对象与状态里的
  /// 对象永远是两个实例，守卫恒为 false —— 渠道拉起后的收尾（`releaseFlow` 释放
  /// 防重入、`cancel` 清掉这次尝试的幂等键、`startPendingCheck` 进待确认轮询）
  /// 会全部跳过，用户取消支付后幂等键就留在状态里，再点渠道即复用那张已作废
  /// 预支付单的键（用户 2026-09-24 反馈的 503 / 404）。
  void markOrderCreated(ProfileMembershipPurchase purchase) {
    state = ProfileMembershipPurchaseFlowData(
      overlay: state.overlay,
      pendingPurchase: purchase,
      completedPurchase: state.completedPurchase,
      pendingPaymentPurchase: state.pendingPaymentPurchase,
      submitting: state.submitting,
      pendingChecking: state.pendingChecking,
      pendingTimedOut: state.pendingTimedOut,
    );
  }

  void beginPackage(ProfileMembershipPurchase purchase) {
    state = ProfileMembershipPurchaseFlowData(
      overlay: ProfileMembershipOverlay.package,
      pendingPurchase: _withIdempotencyKey(purchase, _newIdempotencyKey()),
      submitting: state.submitting,
      pendingChecking: state.pendingChecking,
    );
  }

  void cancel() {
    _cancellation?.cancel();
    _cancellation = null;
    _pendingTimer?.cancel();
    _pendingTimer = null;
    _resolver = null;
    _pendingAttempts = 0;
    state = const ProfileMembershipPurchaseFlowData();
  }

  /// 渠道拉起结束、但没进待确认（用户取消 / 渠道失败 / 渠道缺失）：结束这次尝试。
  ///
  /// 与 [cancel] 的区别：这里**保留当前浮层**（套餐页），用户可以直接再点一次渠道，
  /// 不必退出去重新进套餐页。关键是**清掉这次尝试的幂等键** —— 那张预支付单已经
  /// 作废，留着它会让下次点击复用旧键、被服务端回放成 503 / 404（用户 2026-09-24 反馈）。
  void endAttempt() {
    _cancellation?.cancel();
    _cancellation = null;
    _pendingTimer?.cancel();
    _pendingTimer = null;
    _resolver = null;
    _pendingAttempts = 0;
    state = ProfileMembershipPurchaseFlowData(
      overlay: state.overlay,
      submitting: false,
      pendingChecking: false,
    );
  }

  /// 显式设置提交中状态（App Store 内购链路复用 submitting 防重入，
  /// 不走 [submit] 的法币下单路径）。
  void setSubmitting(bool value) {
    state = ProfileMembershipPurchaseFlowData(
      overlay: state.overlay,
      pendingPurchase: state.pendingPurchase,
      completedPurchase: state.completedPurchase,
      pendingPaymentPurchase: state.pendingPaymentPurchase,
      submitting: value,
      pendingChecking: state.pendingChecking,
      pendingTimedOut: state.pendingTimedOut,
    );
  }

  void cancelPendingTimer() {
    _cancellation?.cancel();
    _cancellation = null;
    _pendingTimer?.cancel();
    _pendingTimer = null;
    _resolver = null;
    _pendingAttempts = 0;
  }

  Future<OrdersResult<OrdersMembershipPurchaseResult>?> submit(
    ProfileMembershipPurchase purchase,
  ) async {
    if (state.submitting) return null;
    final serverPlanId = purchase.serverPlanId;
    if (serverPlanId == null || purchase.amountMinor <= 0) return null;
    // App Store 内购不走“先建服务端法币订单再拉起支付”链路（由页面直接
    // StoreKit 购买 + /orders/apple/verify 结算），防御性拦截防止误用。
    if (purchase.method == 'apple') return null;
    final repository = ref.read(ordersRepositoryProvider);
    if (repository == null) return null;

    _cancellation?.cancel();
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    state = ProfileMembershipPurchaseFlowData(
      overlay: state.overlay,
      pendingPurchase: state.pendingPurchase,
      completedPurchase: state.completedPurchase,
      pendingPaymentPurchase: state.pendingPaymentPurchase,
      submitting: true,
      pendingChecking: state.pendingChecking,
      pendingTimedOut: state.pendingTimedOut,
    );

    final result = await repository.purchaseMembership(
      planId: serverPlanId,
      paymentMethod: purchase.method == 'alipay'
          ? OrdersPaymentMethod.alipay
          : OrdersPaymentMethod.wechat,
      expectedPriceMinor: purchase.amountMinor,
      idempotencyKey:
          purchase.idempotencyKey ??
          state.pendingPurchase?.idempotencyKey ??
          _newIdempotencyKey(),
      cancellation: cancellation,
    );
    if (cancellation.isCancelled) return null;
    state = ProfileMembershipPurchaseFlowData(
      overlay: state.overlay,
      pendingPurchase: state.pendingPurchase,
      completedPurchase: state.completedPurchase,
      pendingPaymentPurchase: state.pendingPaymentPurchase,
      submitting: false,
      pendingChecking: state.pendingChecking,
      pendingTimedOut: state.pendingTimedOut,
    );
    return result;
  }

  void startPendingCheck(
    ProfileMembershipPurchase purchase, {
    required ProfileMembershipPurchase? Function(ProfileMembershipPurchase)
    resolver,
  }) {
    _pendingAttempts = 0;
    _pendingTimer?.cancel();
    _resolver = resolver;
    state = ProfileMembershipPurchaseFlowData(
      overlay: ProfileMembershipOverlay.pending,
      pendingPaymentPurchase: purchase,
      submitting: false,
      pendingChecking: false,
    );
    _startPendingTimer();
  }

  /// 「刷新结果」：重开一轮待确认轮询。
  ///
  /// 超时后（[ProfileMembershipPurchaseFlowData.pendingTimedOut]）只打一次接口是不够的：
  /// 支付宝/微信的回调可能迟到几十秒，用户点一次仍匹配不到就又回到超时态，看起来像按钮
  /// 没反应。这里重置尝试次数并把 3 秒轮询重新挂上，由调用方紧接着立即查一次，
  /// 至少再争取一个完整窗口；仍在待确认时页面继续展示超时态，不会白屏或卡死。
  void restartPendingCheck() {
    final purchase = state.pendingPaymentPurchase;
    if (purchase == null || _resolver == null) return;
    _pendingAttempts = 0;
    _pendingTimer?.cancel();
    state = ProfileMembershipPurchaseFlowData(
      overlay: ProfileMembershipOverlay.pending,
      pendingPaymentPurchase: purchase,
      submitting: false,
      pendingChecking: false,
    );
    _startPendingTimer();
  }

  /// 挂上 3 秒一次的前台轮询；退后台期间跳过（不产生 HTTP），回前台后下一 tick 自动恢复。
  void _startPendingTimer() {
    _pendingTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      // §4 P1-1 前台门：退后台期间跳过待确认轮询（不发 HTTP），
      // 回前台后下一 tick 自动恢复，轮询周期与上限语义不变。
      if (!ref.read(appForegroundProvider)) return;
      unawaited(_checkPendingResult());
    });
  }

  Future<void> checkPendingNow() => _checkPendingResult();

  Future<void> _checkPendingResult() async {
    if (state.pendingChecking || state.pendingPaymentPurchase == null) return;
    state = ProfileMembershipPurchaseFlowData(
      overlay: state.overlay,
      pendingPaymentPurchase: state.pendingPaymentPurchase,
      submitting: false,
      pendingChecking: true,
      pendingTimedOut: state.pendingTimedOut,
    );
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

    final purchase = state.pendingPaymentPurchase;
    if (purchase == null) return;
    final resolved = _resolver?.call(purchase);
    if (resolved != null) {
      _pendingTimer?.cancel();
      _pendingTimer = null;
      _resolver = null;
      state = ProfileMembershipPurchaseFlowData(
        overlay: ProfileMembershipOverlay.result,
        completedPurchase: resolved,
        submitting: false,
        pendingChecking: false,
      );
      return;
    }
    _pendingAttempts += 1;
    // 20 次 × 3 秒 ≈ 1 分钟仍没认领到排期：停表并切到超时态。页面据此把「支付结果
    // 确认中」换成「未等到支付结果」，给出刷新/返回出口，避免无声停表后一直转圈。
    final timedOut = _pendingAttempts >= 20;
    if (timedOut) {
      _pendingTimer?.cancel();
      _pendingTimer = null;
    }
    state = ProfileMembershipPurchaseFlowData(
      overlay: state.overlay,
      pendingPaymentPurchase: purchase,
      submitting: false,
      pendingChecking: false,
      pendingTimedOut: timedOut,
    );
  }

  void complete(ProfileMembershipPurchase purchase) {
    state = ProfileMembershipPurchaseFlowData(
      overlay: ProfileMembershipOverlay.result,
      completedPurchase: purchase,
      submitting: false,
      pendingChecking: false,
    );
  }

  (ProfileMembershipPurchase?, bool) finish() {
    final wasPending = state.overlay == ProfileMembershipOverlay.pending;
    final purchase = state.completedPurchase ?? state.pendingPaymentPurchase;
    _pendingTimer?.cancel();
    _pendingTimer = null;
    _resolver = null;
    _pendingAttempts = 0;
    state = const ProfileMembershipPurchaseFlowData();
    return (purchase, wasPending);
  }

  void close() {
    _pendingTimer?.cancel();
    _pendingTimer = null;
    _resolver = null;
    _pendingAttempts = 0;
    _cancellation?.cancel();
    _cancellation = null;
    state = const ProfileMembershipPurchaseFlowData();
  }
}

final profileMembershipPurchaseStateProvider =
    NotifierProvider<
      ProfileMembershipPurchaseControllerNotifier,
      ProfileMembershipPurchaseFlowData
    >(ProfileMembershipPurchaseControllerNotifier.new);
