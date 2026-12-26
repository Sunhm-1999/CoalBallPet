import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../orders/orders_models.dart';
import '../orders/orders_repository.dart';
import 'payment_messages.dart';
import 'payment_models.dart';
import 'service_purchase_controller_notifier.dart';

/// 「法币落地页」的支付编排：把一笔**已创建**的待支付订单推进到权益生效。
///
/// 云回看 / 全能 AI 两个落地页的下单流程完全同构——
/// 确认弹窗选渠道 → 创建法币订单 → 微信/支付宝拉起或 Apple 三段式 →
/// 轮询权益台账 → 收尾。二者只在三件事上不同，因此由调用方注入：
/// * [probeEntitlement]：怎么判断权益已生效（各页台账不同）；
/// * [onPaid]：生效后做什么（刷新台账、弹成功、返回）；
/// * [onNotice]：怎么提示（各页 toast 组件不同）。
///
/// 下单本身（`POST .../service_packages/purchase`）由各页自己的控制器负责，
/// 因为「用哪个 deviceId / packageId」是各页的领域知识。
class DeviceServicePaymentRunner {
  DeviceServicePaymentRunner({
    required this.ref,
    required this.flow,
    required this.probeEntitlement,
    required this.onPaid,
    required this.onNotice,
    this.pollOnLaunch = false,
  });

  final WidgetRef ref;

  /// 流程归属，用于编排器的按流程防重入隔离。
  final ServicePurchaseFlow flow;

  /// 探测权益是否已生效；轮询期间会被反复调用。
  ///
  /// ⚠ 只有「**这一笔支付独占**该权益」的流程才能提前轮询（[pollOnLaunch]）：
  /// 云回看 / 全能 AI 的续期是在一条**本来就生效**的权益上加时长，探测函数在付款
  /// 之前就会返回 true；拿它当成功信号会把「用户没付 / 取消了」误判成支付成功。
  final Future<bool> Function() probeEntitlement;

  /// 权益确认生效后的收尾。
  final Future<void> Function() onPaid;

  final void Function(String message) onNotice;

  /// 渠道一拉起就开始按 [probeEntitlement] 轮询，不等渠道 SDK 回调。
  ///
  /// 只对「未解锁 ⇒ 付款后才生效」的流程开启（专属形象按份解锁：付费层只在
  /// `unlock.purchased == false` 时出现）。续期类流程必须保持 false，否则上面
  /// 那条误判会直接跳过付款。
  final bool pollOnLaunch;

  ServicePurchaseControllerNotifier get _purchase =>
      ref.read(servicePurchaseControllerProvider.notifier);

  /// 当前语言的支付文案目录（与编排器、页面同源，均由 `appConfigProvider` 决定）。
  PaymentMessageCatalog get _messages => ref.read(paymentMessagesProvider);

  /// 本次支付是否已经按**服务端状态**收口为「已支付」。
  ///
  /// 渠道一拉起就开的那轮轮询可能**先于**渠道 SDK 回调确认支付（用户从支付页
  /// 直接切回 App 那条路）；之后再到达的渠道结果必须丢弃，否则会把已经成功的
  /// 流程重新开一轮轮询、或者用迟到的「取消」覆盖成功。
  bool _paid = false;

  /// 推进一笔已创建的法币订单。
  ///
  /// [appleProductId] 仅 Apple 渠道使用：为空表示该档位未上架 App Store，
  /// 编排器会给出「该套餐暂不支持 App Store 支付」提示且不发起购买。
  Future<void> run({
    required OrdersDevicePackagePurchaseResult order,
    required OrdersPaymentMethod method,
    required String? appleProductId,
  }) {
    return runOrder(
      orderId: order.orderId,
      alreadyPaid: order.isAlreadyPaid,
      payment: order.payment,
      method: method,
      appleProductId: appleProductId,
    );
  }

  /// 与 [run] 同一条编排，但只要求「订单号 + 是否已支付 + 渠道参数」三个最小字段。
  ///
  /// 小屋的现金订单（`room/soft/purchase`、`room/device_ops/purchase`）只回
  /// `orderId` / `resultCode` / `payment`，没有设备套餐的 `package` 快照；
  /// 把最小字段抽出来复用同一份「拉起渠道 → 轮询权益 → 收尾」，避免小屋再复制
  /// 一套支付轮询。
  Future<void> runOrder({
    required String orderId,
    required bool alreadyPaid,
    required OrdersPaymentLaunch? payment,
    required OrdersPaymentMethod method,
    String? appleProductId,
  }) async {
    // 同一个执行器实例被复用时（目前调用点都是一次一笔），上一笔的收口标记不能
    // 带过来，否则这一笔会直接跳过渠道与轮询。
    _paid = false;
    _purchase.beginAttempt(flow: flow);
    _purchase.markOrderCreated(orderId);
    // 同幂等键重试且订单已支付：服务端回放首次开通结果，无需再拉起渠道。
    if (alreadyPaid) {
      await _completePaid();
      return;
    }
    if (method == OrdersPaymentMethod.apple) {
      await _runApple(orderId, appleProductId);
      return;
    }
    await _runChannel(orderId, payment);
  }

  /// iOS App Store 三段式：StoreKit 购买 → 服务端验签（带 DP 订单号）→ finish。
  ///
  /// 凭证缺失或结算失败时**不** finish，保留交易交给补单协调器复核。
  Future<void> _runApple(String orderId, String? appleProductId) async {
    final store = await _purchase.purchaseApple(
      productId: appleProductId,
      flow: flow,
    );
    if (store.status != ServicePurchaseAppleStatus.purchased) return;
    final storeResult = store.result!;
    final jws = storeResult.signedTransaction;
    if (jws == null || jws.isEmpty) {
      _purchase.finishWithNotice(_messages.appleReceiptMissing);
      return;
    }
    // 验签必须走真实订单仓储：拿不到就不确认，宁可报错也不在本机假装成功。
    // （这里原来回退 `PreviewOrdersRepository`，那条路会把预览用的假结果当成
    // 服务端验签结论——专属形象等付费链路一律不认。）
    final repository = ref.read(ordersRepositoryProvider);
    if (repository == null) {
      _purchase.finishWithNotice(_messages.appleResultConfirmFailed);
      return;
    }
    final verify = await repository.verifyAppleTransaction(
      signedTransaction: jws,
      // 设备云服务套餐必须带订单号：服务端据此把交易结算到这一笔订单上。
      orderId: orderId,
    );
    switch (verify) {
      case OrdersSucceeded<OrdersAppleVerifyResult>(:final value):
        if (value.resultCode !=
            OrdersAppleVerifyResultCode.devicePackageActivated) {
          // 服务端未按设备套餐结算：保留交易并提示，交给协调器复核。
          _purchase.finishWithNotice(_messages.appleResultConfirmFailed);
          return;
        }
        await _purchase.finishApple(storeResult.transactionId);
        await _completePaid();
      case OrdersFailed<OrdersAppleVerifyResult>():
        _purchase.finishWithNotice(_messages.appleResultConfirmFailed);
    }
  }

  Future<void> _runChannel(String orderId, OrdersPaymentLaunch? launch) async {
    if (launch == null || !launch.isLaunchable) {
      _purchase.finishWithNotice(_messages.paymentParamsFailed);
      return;
    }
    final channel = await _purchase.payWithChannel(
      launch: launch,
      orderId: orderId,
      flow: flow,
      // 渠道一拉起就先开一轮**状态轮询**，不等 SDK 回调：
      // * 用户点「返回商家」时 SDK 会回跳，渠道回调是快通道；
      // * 用户从微信支付页直接切回 App（点图标 / 多任务）时，微信不会回跳，
      //   渠道回调永远不来，`pay()` 只能等到 3 分钟超时——只靠回调就会一直停在
      //   「正在确认支付…」，这正是专属形象这次反馈的问题。
      // 轮询本身有前台门（停留在微信支付页期间不发请求），服务端状态是权威。
      // 只有 [pollOnLaunch] 的流程才提前开（续期类的探测不具备"这一笔才生效"语义）。
      onChannelLaunched: pollOnLaunch
          ? () => _awaitEntitlement(orderId, announce: false)
          : null,
    );
    // 轮询可能已经在渠道回调之前确认了支付：迟到/相反的结果一律丢弃。
    if (_paid) return;
    switch (channel.status) {
      case ServicePurchaseLaunchStatus.gatewayMissing:
        onNotice(_messages.devicePaymentUnsupported);
      case ServicePurchaseLaunchStatus.stale:
        // 该笔已被用户放弃或被新支付取代：直接退出，不做任何 UI 收尾。
        return;
      case ServicePurchaseLaunchStatus.abandoned:
        // 渠道 SDK 说"放弃"**不等于**服务端没收到钱：用户可能已经付了，只是微信没回跳
        // / SDK 没拿到结果，服务端的支付回调晚几秒才到。`pollOnLaunch` 的流程（专属形象
        // 按份解锁）必须继续按服务端状态确认，不能在这里直接判失败。
        if (pollOnLaunch) {
          if (!_purchase.isPolling) {
            _awaitEntitlement(orderId, announce: false);
          }
          return;
        }
        final abandoned = channel.result;
        if (abandoned == null) return;
        _purchase.finishWithNotice(_messages.paymentResult(abandoned));
      case ServicePurchaseLaunchStatus.completed:
        final pay = channel.result;
        if (pay == null) return;
        if (pay.shouldWaitForOrder ||
            pay.status == PaymentStatus.success ||
            pay.status == PaymentStatus.unknown) {
          // 契约：支付渠道确认成功前不建立任何权益，按服务端订单/权益状态确认。
          // 拉起阶段那轮还在跑就不要再开一轮（会重置 3 秒 × 20 次的计数）；
          // 它可能已经超时收尾、也可能因网关缺失没起来，那时补一次。
          if (!_purchase.isPolling) _awaitEntitlement(orderId);
          return;
        }
        // 渠道明确取消/失败：finishWithNotice 会一并停掉拉起阶段那轮轮询。
        _purchase.finishWithNotice(_messages.paymentResult(pay));
    }
  }

  /// 轮询权益台账，直到 [probeEntitlement] 报生效。
  ///
  /// 复用编排器的 3 秒 × 20 次轮询（含退后台前台门）；探测成功后的收尾挂在
  /// [ServicePurchaseHost.onSucceeded] 上：先落到终态，再执行 [onPaid]。
  ///
  /// [announce] 为假时不写「支付处理中」提示：拉起渠道那一刻还没付款，先弹一句
  /// 「处理中」会让人以为已经扣款了；真正等到渠道回调之后再补的那一轮才提示。
  void _awaitEntitlement(String orderNo, {bool announce = true}) {
    if (_paid) return;
    _purchase.startPolling(
      orderNo: orderNo,
      probe: () async => await probeEntitlement()
          ? ServicePurchasePollOutcome.paid
          : ServicePurchasePollOutcome.pending,
      announce: announce,
      // 成功收尾走 onSucceeded（只有 succeeded 终态才触发）；refreshOrders 是
      // "任何终态都刷新台账"，拿它当成功钩子会在确认超时后误提交一次作业。
      host: ServicePurchaseHost(onSucceeded: _completePaid),
    );
  }

  /// 按服务端状态确认支付成功：落到终态后执行 [onPaid]，同一次支付只做一次。
  Future<void> _completePaid() async {
    if (_paid) return;
    _paid = true;
    _purchase.completeWithNotice('', notify: false);
    await onPaid();
  }
}
