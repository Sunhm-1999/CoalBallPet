import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/analytics_providers.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/app_foreground_provider.dart';
import '../app/providers/app_providers.dart';
import '../config/app_config.dart';
import '../config/app_log.dart';
import '../first_use/first_use_repository.dart' show SecureUuidV7Generator;
import '../orders/orders_models.dart';
import 'iap_models.dart';
import 'payment_analytics.dart';
import 'payment_messages.dart';
import 'payment_models.dart';

// ============================================================================
// 1. 状态模型
// ============================================================================

/// 服务法币购买的显式流程状态。
///
/// 取值对应「下单 → 拉起渠道 → 待确认轮询 → 终态」四段，页面据此决定按钮
/// 文案与是否禁用入口；不要用多个布尔量拼状态，避免出现「既在拉起又在轮询」
/// 这类不可达组合。
enum ServicePurchaseStage {
  /// 无进行中的购买。
  idle,

  /// 已提交下单请求，等服务端返回支付参数。
  submitting,

  /// 已调用支付渠道，等待渠道回调或用户回到 App。
  launching,

  /// 渠道已受理但结果未知，正在轮询订单终态。
  polling,

  /// 服务端已确认支付成功（或订单已支付）。
  succeeded,

  /// 支付失败。
  failed,

  /// 用户取消支付。
  cancelled,

  /// 等待渠道回调超时，可再次点击。
  timedOut;

  bool get isTerminal =>
      this == ServicePurchaseStage.succeeded ||
      this == ServicePurchaseStage.failed ||
      this == ServicePurchaseStage.cancelled ||
      this == ServicePurchaseStage.timedOut;
}

/// 编排器要求页面展示的一条提示。
///
/// [token] 单调递增，页面据此对同一条提示只弹一次（Riverpod 状态可能因其它
/// 字段变化重复通知，不能仅按 message 去重）。
final class ServicePurchaseNotice {
  const ServicePurchaseNotice({required this.token, required this.message});

  final int token;
  final String message;
}

/// 流程发起方。
///
/// 编排器是**页面级共享**的（`ProfilePage` 上会员购买、毛球充值、订单续付三条
/// 链路各有一个入口），因此防重入必须按流程区分：否则会员购买把
/// [ServicePurchaseState.submitting] 置真之后，会让「我的订单」的去支付入口被
/// 误判为「正在处理上一笔支付」而长期不可点。跨**不同**页面的支付互不阻塞，
/// 同一页面内同一流程的重入由本标记拦截。
enum ServicePurchaseFlow {
  /// 无进行中的流程。
  none,

  /// 「我的订单」续付（含回到前台的 10 秒等待窗口）。
  orderResume,

  /// 会员购买。
  membership,

  /// 毛球充值。
  topUp,

  /// 设备云服务套餐（云回看 / 全能 AI）法币购买。
  deviceService,
}

/// 编排器对外状态。
final class ServicePurchaseState {
  const ServicePurchaseState({
    this.stage = ServicePurchaseStage.idle,
    this.flow = ServicePurchaseFlow.none,
    this.submitting = false,
    this.orderNo,
    this.notice,
    this.pollAttempts = 0,
  });

  final ServicePurchaseStage stage;

  /// 当前（或最近一次）流程的发起方；终态时复位为 [ServicePurchaseFlow.none]。
  final ServicePurchaseFlow flow;

  /// 防重入标记：为 true 时对应流程的页面必须禁用「去支付」「确认支付」等入口。
  /// 与 [stage] 分开是因为「拉起中/轮询中」在页面上常折叠成同一个按钮态。
  final bool submitting;

  /// 当前流程关联的服务端订单号（下单后回填，用于日志与轮询匹配）。
  final String? orderNo;

  /// 最近一次需要展示的提示。
  final ServicePurchaseNotice? notice;

  final int pollAttempts;

  /// [flow] 对应的入口当前是否应被防重入拦截。
  bool isBusyFor(ServicePurchaseFlow value) => submitting && flow == value;
}

/// 渠道回调等待窗口（秒）：从 App 回到前台才开始计时。
const int servicePurchaseGraceSeconds = 10;

/// 待确认轮询周期与上限，与既有会员/订单轮询保持一致。
const Duration servicePurchasePollInterval = Duration(seconds: 3);
const int servicePurchasePollAttemptLimit = 20;

/// 支付编排器与页面之间的宿主回调。
///
/// 编排器不持有 `BuildContext`、不直接弹层也不做导航：收尾动作由页面通过本
/// 回调注入，这样同一套编排逻辑既能被 `ProfilePage` 复用，也能被云回看 /
/// 全能 AI 两个独立落地页复用，并且可以脱离 Widget 树测试。
///
/// 用户可见提示**不走**回调而走 [ServicePurchaseState.notice]：页面用
/// `ref.listen` 监听 notice 的 token 变化弹一次提示即可，避免「state 里存一份
/// 提示、回调里又弹一份」的双源问题。
final class ServicePurchaseHost {
  const ServicePurchaseHost({
    this.refreshOrders,
    this.onExitDetail,
    this.onSucceeded,
  });

  /// 支付终态后刷新列表台账；为空表示该页面无需刷新列表。
  final Future<void> Function()? refreshOrders;

  /// 支付终态后退出订单详情页；为空表示该页面没有详情层。
  final void Function()? onExitDetail;

  /// 支付**成功**（权益已建立）后的业务收尾；只在终态为
  /// [ServicePurchaseStage.succeeded] 时调用。
  ///
  /// 为什么与 [refreshOrders] 分开：后者是「任何终态都要刷新台账」（失败 / 超时
  /// 也要刷新），把它当成功钩子会在「确认超时」时误走一次开通 / 提交作业。
  final Future<void> Function()? onSucceeded;
}

/// 一次渠道拉起的结果分类。
///
/// 三类「未拿到渠道结果」的成因语义不同，**必须由调用方分别处理**——这是抽取
/// 前三个调用点各自的既有行为，不能在此统一：
/// * 网关缺失：会员购买转待确认轮询、毛球充值转待确认、订单续付提示不支持并收尾；
/// * 会话失效：调用方直接退出，不做任何 UI 收尾；
/// * 等待窗口已放弃：只静默刷新列表，不提示、不轮询。
enum ServicePurchaseLaunchStatus {
  /// 支付网关未装配（非 iOS 未配置 / 桌面调试）。
  gatewayMissing,

  /// 该会话已被用户放弃或被新支付取代，调用方必须直接退出。
  stale,

  /// 等待窗口已过期才收到回调：只静默刷新列表。
  abandoned,

  /// 拿到渠道结果（含超时/取消/失败）。
  completed,
}

/// 渠道拉起结果。
final class ServicePurchaseLaunchOutcome {
  const ServicePurchaseLaunchOutcome._(this.status, this.result);

  const ServicePurchaseLaunchOutcome.gatewayMissing()
    : this._(ServicePurchaseLaunchStatus.gatewayMissing, null);

  const ServicePurchaseLaunchOutcome.stale()
    : this._(ServicePurchaseLaunchStatus.stale, null);

  const ServicePurchaseLaunchOutcome.abandoned()
    : this._(ServicePurchaseLaunchStatus.abandoned, null);

  const ServicePurchaseLaunchOutcome.completed(PaymentResult result)
    : this._(ServicePurchaseLaunchStatus.completed, result);

  final ServicePurchaseLaunchStatus status;

  /// 仅在 [ServicePurchaseLaunchStatus.completed] 下非空。
  final PaymentResult? result;
}

/// 待确认轮询的一次探测结果，由各业务域自行判定。
enum ServicePurchasePollOutcome {
  /// 订单仍处于待支付，继续轮询。
  pending,

  /// 订单已支付。
  paid,

  /// 订单已过期。
  expired,

  /// 订单已离开待支付集合、但当前结果集里已查不到（例如等待期间切了筛选）。
  notFound,

  /// 订单仍在结果集里但状态已不是待支付，且不是已支付/已过期。
  stateChanged,
}

/// 轮询探测函数：返回订单当前状态。实现方应自行吞掉读取异常。
typedef ServicePurchaseProbe = Future<ServicePurchasePollOutcome> Function();

/// App Store 内购第一段（发起购买）的结果分类。
///
/// 三个分类对应调用方**不同**的既有语义，合并任何一个都会改变线上行为：
/// * 会员购买「前置条件不满足」→ 提示「该套餐暂不支持 App Store 支付」/
///   「当前设备暂不支持该支付方式」并关闭弹层；
/// * 毛球充值「前置条件不满足」→ 静默返回 false，不提示；
/// * 「购买未成功」→ 两者都按 IAP 状态给具体文案，但收尾方式不同
///   （会员保持弹层并复位 submitting；充值直接返回 false）。
enum ServicePurchaseAppleStatus {
  /// 商品 ID 缺失或内购网关未装配。
  unavailable,

  /// StoreKit 未返回成功交易（取消 / 失败 / 待确认 / 不支持）。
  notPurchased,

  /// 拿到可上送服务端结算的 JWS。
  purchased,
}

/// App Store 内购第一段的结果。
final class ServicePurchaseAppleOutcome {
  const ServicePurchaseAppleOutcome._({
    required this.status,
    this.result,
    this.message = '',
  });

  /// 商品 ID 缺失或网关未装配。[message] 是该原因的用户可见文案（唯一实现），
  /// 是否展示由调用方决定：会员购买会提示，毛球充值静默忽略。
  const ServicePurchaseAppleOutcome.unavailable(String message)
    : this._(status: ServicePurchaseAppleStatus.unavailable, message: message);

  const ServicePurchaseAppleOutcome.notPurchased()
    : this._(status: ServicePurchaseAppleStatus.notPurchased);

  const ServicePurchaseAppleOutcome.purchased(IapPurchaseResult result)
    : this._(status: ServicePurchaseAppleStatus.purchased, result: result);

  final ServicePurchaseAppleStatus status;

  /// 仅在 [ServicePurchaseAppleStatus.purchased] 下非空。
  final IapPurchaseResult? result;

  /// 仅在 [ServicePurchaseAppleStatus.unavailable] 下非空。
  final String message;
}

// ============================================================================
// 2. 与页面无关的纯函数：渠道判定、请求组装与文案映射
// ============================================================================

/// 服务端回包 → 本地支付渠道。
PaymentChannel servicePaymentChannelFor(OrdersPaymentMethod method) {
  return switch (method) {
    OrdersPaymentMethod.alipay => PaymentChannel.alipay,
    OrdersPaymentMethod.wechat => PaymentChannel.wechat,
    // App Store 内购不走本地第三方渠道。
    OrdersPaymentMethod.apple ||
    OrdersPaymentMethod.unknown => PaymentChannel.unknown,
  };
}

/// 按服务端回包组装渠道请求。
///
/// 三个既有调用点（订单续付 / 会员购买 / 毛球充值）此前各自复制了同一段组装
/// 代码，此处收敛为唯一实现。
PaymentRequest buildServicePaymentRequest({
  required OrdersPaymentLaunch launch,
  required String orderId,
}) {
  return PaymentRequest(
    channel: servicePaymentChannelFor(launch.method),
    orderId: orderId,
    orderInfo: launch.alipayOrderInfo,
    appId: launch.wechatAppId,
    partnerId: launch.wechatPartnerId,
    prepayId: launch.wechatPrepayId,
    nonceStr: launch.wechatNonceStr,
    timestamp: launch.wechatTimestamp,
    sign: launch.wechatSign,
    packageValue: launch.wechatPackageValue ?? 'Sign=WXPay',
    universalLink: launch.wechatUniversalLink,
  );
}

// 渠道可见性判定（iOS 白名单口径）已收敛到 `service_payment_channels.dart` 的
// `resolveServicePaymentChannels`：四个数字商品入口共用一条实现，本文件不再持有
// 平台级判定，避免出现第二份口径。

/// 支付渠道结果与内购结果的用户可见文案（唯一实现的静态外壳）。
///
/// 文案本体已收敛到 `PaymentMessageCatalog`（按语言切分）；这里保留原有静态
/// 签名只为不改动既有调用点，默认语言与改造前一致（中文），因此旧调用点逐字
/// 不变。需要英文的调用点传 `language: ref.read(paymentMessagesProvider).language`
/// （本文件内部与 `DeviceServicePaymentRunner` 已直接改用目录实例）。
abstract final class ServicePurchaseMessages {
  static String paymentResult(
    PaymentResult result, {
    AppLanguage language = AppLanguage.chinese,
  }) {
    return PaymentMessageCatalog(language).paymentResult(result);
  }

  static String iapResult(
    IapPurchaseStatus status, {
    AppLanguage language = AppLanguage.chinese,
  }) {
    return PaymentMessageCatalog(language).iapResult(status);
  }

  /// App Store 购买失败时的具体提示：按原生桥归类错误码给出可理解的文案；
  /// 无法归类的失败把原始 code 直接展示在提示里（联调定位用），原始 message
  /// 打到调试日志。真机必须用最新代码的 debug 构建复现才能看到日志。
  static String iapFailure(
    IapPurchaseResult purchase, {
    AppLanguage language = AppLanguage.chinese,
  }) {
    return PaymentMessageCatalog(language).iapFailure(purchase);
  }
}

// ============================================================================
// 3. 编排器
// ============================================================================

/// 服务法币购买编排器：会话管理 + 渠道拉起 + 等待窗口 + 待确认轮询 + 内购三段式。
///
/// 编排器**拥有**流程状态（会话号、等待中标记、宽限窗口、轮询计时与防重入），
/// 但**不决定业务分支**：拉起的四种结果分类见 [ServicePurchaseLaunchStatus]，
/// 由调用方按各自既有语义处理，避免抽取过程中悄悄改变线上行为。
///
/// 关键语义（与抽取前 `ProfilePage` 的实现逐条对齐，改动即回归）：
/// 1. **会话号**：每次发起支付 +1；异步回调回来后会话号已变化说明该笔已被
///    用户放弃或被新支付取代，直接丢弃，不做任何 UI 收尾——否则旧流程会把自
///    己 await 之后的清理动作作用到新流程刚设置的状态上，导致新流程回到前台
///    后不再启动等待窗口、防重入永不释放。
/// 2. **等待窗口**：用户停留在微信/支付宝支付页的时间不计入；从 App 回到前台
///    （resumed）才开始 10 秒计时（[onAppResumed]）。窗口内收到回调即取消；到期
///    仍未收到视为已放弃，立即释放防重入并提示可再次点击。
///    该窗口**只服务「我的订单」续付**（用户可能长时间停在支付页并放弃）；
///    会员购买与毛球充值沿用原有行为——不设窗口，由各自的待确认轮询兜底。
/// 3. **前台门**：退后台期间跳过轮询（不发 HTTP），回前台后下一 tick 恢复，
///    周期与次数上限语义不变。
final class ServicePurchaseControllerNotifier
    extends Notifier<ServicePurchaseState> {
  int _session = 0;
  bool _waitingForChannel = false;
  Timer? _graceTimer;
  bool _graceExpired = false;

  /// 本次尝试是否已经上报过 `abandoned`（同一笔只发一条放弃原因）。
  ///
  /// 一次尝试可能先后踩到多条放弃路径（用户退出 / 宽限到期），先到先得；
  /// `beginAttempt` / `payWithChannel` / `purchaseApple` 会为下一笔清掉这个标记。
  /// 面板关闭（`panel_close`）不算一次尝试，不占用这个名额（见 [abandonPanelClosed]）。
  bool _abandonReported = false;

  Timer? _pollTimer;
  int _pollAttempts = 0;
  String? _pollOrderNo;
  bool _probing = false;

  int _noticeToken = 0;

  /// 本次尝试的业务流 ID（支付事件双写用；null 表示只有 order_pay）。
  String? _analyticsBusinessFlowId;

  /// 本次尝试使用的支付方式（渠道名），收尾事件用它补齐 paymentMethod。
  String _analyticsPaymentMethod = '';

  /// 渠道拉起耗时（单调时钟）。
  final Stopwatch _channelWatch = Stopwatch();

  /// 轮询耗时与次数（未定态事件用）。
  final Stopwatch _pollWatch = Stopwatch();
  int _pollTickCount = 0;

  /// 本次切后台是否已经上报过 `poll_paused_background`。
  ///
  /// 同一段后台只报一条：`paused` / `hidden` / `detached` 可能连续回调，而
  /// `appForegroundProvider` 本身是幂等的（值不变不通知），这里再兜一层防重复；
  /// 回到前台清掉，下一次「前台 → 后台」才算新的一次。
  bool _pollPausedReported = false;

  /// 支付埋点发射器：把支付链路的阶段事件收敛到一处（见 payment_analytics.dart）。
  PaymentAnalytics get _paymentAnalytics => PaymentAnalytics(
    ref.read(analyticsClientProvider),
    businessFlowId: _analyticsBusinessFlowId,
  );

  /// 当前语言的支付文案目录：语言只在 `appConfigProvider` 一处读取，与页面
  /// `ref.watch(paymentMessagesProvider)` 同源，避免文案双份漂移。
  PaymentMessageCatalog get _messages => ref.read(paymentMessagesProvider);

  @override
  ServicePurchaseState build() {
    ref.onDispose(_cancelTimers);
    // 退后台暂停轮询：轮询 timer 的前台门（见 [startPolling]）在
    // `appForegroundProvider` 为假时直接返回，轮询事实上被挂起。这里只监听前台门
    // 的翻转、并在真有在飞轮询时才补 `poll_paused_background`——不能挂到全局
    // `app_background` 上：那条是「App 退后台」，不代表支付轮询。
    ref.listen<bool>(appForegroundProvider, (_, next) {
      if (next) {
        // 回到前台：下一段后台重新拥有一次上报名额；轮询本身由下一 tick 自动恢复，
        // 恢复动作不补报（同一次后台只报一条）。
        _pollPausedReported = false;
        return;
      }
      _reportPollPausedBackground();
    });
    return const ServicePurchaseState();
  }

  // ── 只读探针（页面与测试使用） ──────────────────────────────────────────

  /// 当前是否正在等待渠道回调（等待窗口计时的前置条件）。
  bool get isWaitingForChannel => _waitingForChannel;

  /// 本次等待是否已被判定为放弃（迟到的回调只做静默刷新）。
  bool get isGraceExpired => _graceExpired;

  /// 是否已有在跑的待确认轮询（[startPolling] 起，[settle] / [stopPolling] 止）。
  ///
  /// 给「渠道回调永远不来」那条兜底路用：渠道拉起时先开一轮状态轮询，回调回来
  /// 时据此判断要不要再开一轮（重复开会把 3 秒 × 20 次的计数重置）。
  bool get isPolling => _pollTimer != null;

  /// 当前会话号；调用方在发起支付前取号，回调回来后比对。
  int get session => _session;

  /// 该会话号是否仍然有效（未被放弃/取代）。
  bool isCurrentSession(int value) => value == _session;

  // ── 流程驱动 ────────────────────────────────────────────────────────────

  /// 开启一次新的支付尝试：会话号 +1、清除上一笔的放弃标记与等待计时、置防重入。
  ///
  /// [flow] 标记本次尝试的发起方，供页面按流程做防重入判断（见
  /// [ServicePurchaseState.isBusyFor]）。
  void beginAttempt({ServicePurchaseFlow flow = ServicePurchaseFlow.none}) {
    // 新的一次尝试取代上一笔：上一笔可能还在跑的待确认轮询必须停掉，否则它会
    // 继续探旧订单，并把 state / notice 写进新流程（渠道拉起阶段就会开轮询之后，
    // 这条竞态更容易被走到）。
    stopPolling();
    _session += 1;
    _analyticsBusinessFlowId = _analyticsFlowIdOf(flow);
    // 漏斗第 1 段：用户进入一次支付流程（各业务支付面板已经出现）。
    // 续付（orderResume）也要计入：它有真实的「去支付」动作与渠道拉起，
    // 早年把它排除，导致待支付订单续付成功的那一笔在漏斗里从第 4 段才开始，
    // 被逐级夹紧后整条漏斗变 0（毛球增购就踩过）。用 orderResume 标记区分即可。
    _paymentAnalytics.funnelView(
      entry: flow.name,
      orderResume: flow == ServicePurchaseFlow.orderResume,
      // 面板曝光已在各业务支付浮层打开时上报，这里只补漏斗第 1 段，不重复 page_view。
      reportPageView: false,
    );
    _analyticsPaymentMethod = '';
    _pollTickCount = 0;
    _waitingForChannel = false;
    _graceExpired = false;
    _abandonReported = false;
    _graceTimer?.cancel();
    _graceTimer = null;
    state = ServicePurchaseState(
      stage: ServicePurchaseStage.submitting,
      flow: flow,
      submitting: true,
      orderNo: state.orderNo,
    );
  }

  /// 下单已返回支付参数，记录订单号并清除上一笔提示。
  void markOrderCreated(String orderNo) {
    state = ServicePurchaseState(
      stage: ServicePurchaseStage.submitting,
      flow: state.flow,
      submitting: true,
      orderNo: orderNo,
    );
  }

  /// 释放防重入并停在给定状态（下单失败、弹出层关闭等）。
  void finishWithNotice(
    String message, {
    ServicePurchaseStage stage = ServicePurchaseStage.failed,
    bool notify = true,
  }) {
    // 渠道已给出明确终态（取消 / 失败 / 参数错误）时，渠道拉起阶段顺手开的那轮
    // 状态轮询必须一起停：否则它会继续探权益，甚至在用户已经取消之后把界面翻成
    // 「支付超时」而不是渠道给的「已取消」。
    stopPolling();
    _waitingForChannel = false;
    _graceTimer?.cancel();
    _graceTimer = null;
    // 埋点：明确终态（下单失败 / 渠道取消 / 弹层关闭）必须发一次 pay_result，
    // 这是「一次尝试的最终结论」，看板按它统计失败归因。
    if (_analyticsPaymentMethod.isNotEmpty) {
      _paymentAnalytics.payResult(
        ok: false,
        outcome: stage == ServicePurchaseStage.timedOut ? 'timeout' : 'fail',
        paymentMethod: _analyticsPaymentMethod,
        totalCostMs: _channelWatch.elapsedMilliseconds,
        code: stage.name,
      );
    }
    state = ServicePurchaseState(
      stage: stage,
      // 终态复位流程归属，避免已结束的流程继续拦截对应入口。
      flow: ServicePurchaseFlow.none,
      submitting: false,
      orderNo: state.orderNo,
      notice: notify ? _notice(message) : state.notice,
    );
  }

  /// 拉起第三方支付渠道。
  ///
  /// [armGraceWindow] 为 true 时启用「回到前台才开始计时」的等待窗口（仅订单
  /// 续付使用）；为 false 时不触碰等待窗口，行为与抽取前的会员/充值路径一致。
  ///
  /// [onChannelLaunched] 在渠道请求**发出之后、渠道结果返回之前**回调一次。调用方
  /// 可以用它先把「按服务端状态轮询」开起来：微信 App Pay 只有在用户点「返回商家」
  /// 时才回跳 App，用户从支付页直接切回 App（点图标 / 多任务切回）时
  /// [PaymentGateway.pay] 的 Future 会一直悬着，直到 [PaymentGatewayConfig.timeout]
  /// （3 分钟）才超时。只等渠道回调再开轮询，界面就会一直停在「正在确认支付…」。
  /// 为空表示完全按渠道回调推进（会员 / 充值 / 订单续付沿用原行为）。
  ///
  /// 注意本方法**不释放防重入**：渠道结果未定时流程仍在进行，由调用方按其语义
  /// 决定进入轮询还是收尾。
  Future<ServicePurchaseLaunchOutcome> payWithChannel({
    required OrdersPaymentLaunch launch,
    required String orderId,
    ServicePurchaseFlow flow = ServicePurchaseFlow.none,
    bool armGraceWindow = false,
    void Function()? onChannelLaunched,
  }) async {
    // 漏斗第 2/3 段必须在渠道可用性判断**之前**发：订单已经在服务端创建成功，
    // 「本机没有微信/支付宝 SDK」只影响拉起，不影响「已下单」这个事实。
    // 之前放在 gateway 判空之后，gatewayMissing 的链路会永远缺这两段，
    // 分通道表就出现「到账 1、下单 0」的错位（毛球充值踩过）。
    final channelName = launch.method.name;
    final bool orderResume = flow == ServicePurchaseFlow.orderResume;
    _paymentAnalytics.funnelChannelSelected(
      channelName,
      orderResume: orderResume,
    );
    _paymentAnalytics.funnelOrderCreated(
      paymentMethod: channelName,
      orderNo: orderId,
      orderResume: orderResume,
    );
    final gateway = ref.read(paymentGatewayProvider);
    if (gateway == null) {
      return const ServicePurchaseLaunchOutcome.gatewayMissing();
    }
    final session = _session;
    final request = buildServicePaymentRequest(
      launch: launch,
      orderId: orderId,
    );
    // 一次新的渠道拉起就是一次新的尝试：清掉上一次遗留的放弃去重标记
    //（会员 / 毛球充值的路径不经过 beginAttempt，只能在这里重置）。
    _abandonReported = false;
    if (armGraceWindow) _waitingForChannel = true;
    state = ServicePurchaseState(
      stage: ServicePurchaseStage.launching,
      flow: flow,
      submitting: true,
      orderNo: orderId,
    );
    // 先把渠道请求发出去，再回调调用方开状态轮询：原生侧在这一刻才真的去拉起
    // 微信/支付宝，订单也已经存在，服务端状态查询是安全的（用户还没付款时只会
    // 读到待支付）。顺序不能反：`gateway == null` 在上面的提前返回里已经挡掉，
    // 这里回调时订单必然已经创建，不会出现「没订单就轮询」。
    final analytics = _paymentAnalytics;
    _analyticsPaymentMethod = request.channel.name;
    _channelWatch
      ..reset()
      ..start();
    analytics.channelLaunchSubmit(
      paymentMethod: _analyticsPaymentMethod,
      orderNo: orderId,
      orderResume: flow == ServicePurchaseFlow.orderResume,
    );
    final payment = gateway.pay(request);
    // 渠道请求已交给原生：无论同步返回 success 还是 unknown（支付宝跳转常见），
    // 「已拉起」这个事实都成立，漏斗第 4 段在这里发，不再依赖 launchOk。
    analytics.funnelLaunched(_analyticsPaymentMethod);
    onChannelLaunched?.call();
    final payResult = await payment;
    _channelWatch.stop();
    // 先做会话校验，再清理共享状态：被放弃或已被新支付取代的旧流程必须直接
    // 退出，否则会把自己 await 之后的清理动作作用到新流程刚设置的状态上。
    if (!isCurrentSession(session)) {
      return const ServicePurchaseLaunchOutcome.stale();
    }
    if (armGraceWindow) {
      _waitingForChannel = false;
      _graceTimer?.cancel();
      _graceTimer = null;
    }
    // 诊断日志：本地拉起/回调结果与原生错误码（unknown 时 extra.code 是原生
    // PlatformException code，如 PAYMENT_IN_PROGRESS/NO_ACTIVITY），联调排障用。
    appLog(
      '[service-pay] orderNo=$orderId channel=${request.channel.name} '
      'status=${payResult.status.name} message=${payResult.message} '
      'extra=${payResult.extra}',
    );
    // 埋点：渠道拉起结果与客户端侧回调观测。原生码原样上报，语义映射留在看板侧。
    // 注意这里**不是资金事实**（钱到没到只认服务端 `order_pay.paid_result`）。
    final nativeCode = '${payResult.extra['code'] ?? ''}';
    final launchOk = payResult.status == PaymentStatus.success;
    analytics.channelLaunchResult(
      paymentMethod: _analyticsPaymentMethod,
      ok: launchOk,
      code: launchOk ? null : payResult.status.name,
      nativeCode: nativeCode,
      costMs: _channelWatch.elapsedMilliseconds,
    );
    analytics.channelCallback(
      paymentMethod: _analyticsPaymentMethod,
      status: payResult.status.name,
      nativeCode: nativeCode,
    );
    if (launchOk) {
      analytics.funnelChannelPaid(
        paymentMethod: _analyticsPaymentMethod,
        nativeCode: nativeCode,
      );
    }
    if (armGraceWindow && _graceExpired) {
      // 用户已放弃本次等待（回到前台 10 秒未等到回调）且尚未发起新支付时回调
      // 才到达：不再提示或启动轮询（防重入已由放弃流程释放），只静默刷新列表
      // 让新状态呈现。
      return const ServicePurchaseLaunchOutcome.abandoned();
    }
    return ServicePurchaseLaunchOutcome.completed(payResult);
  }

  /// 回到前台：为「我的订单」续付启动渠道回调等待窗口。
  ///
  /// 窗口到期仍未有回调视为用户已放弃：立即释放防重入（[settle] 末尾的复位是
  /// 幂等兜底），用户不需要等异步刷新完成就能再次点击拉起支付。
  ///
  /// [onAbandoned] 用于提示与收尾；不传则只释放防重入与状态。
  void onAppResumed({void Function()? onAbandoned}) {
    if (!_waitingForChannel || _graceExpired) return;
    _graceTimer?.cancel();
    _graceTimer = Timer(
      const Duration(seconds: servicePurchaseGraceSeconds),
      () {
        _graceTimer = null;
        if (!_waitingForChannel) return;
        _waitingForChannel = false;
        _graceExpired = true;
        // 埋点：用户回到前台 10 秒仍未等到渠道回调 ⇒ 本次等待「过期」（stale）。
        // 与超时区分开：这是渠道结果没回来 / 用户已经离开，不是服务端没确认；
        // `background` 只留给「切后台暂停轮询」那一条语义。
        _reportAbandoned(
          reason: 'stale',
          lastStatus: 'no_callback',
          elapsedMs: _channelWatch.isRunning
              ? _channelWatch.elapsedMilliseconds
              : servicePurchaseGraceSeconds * 1000,
        );
        state = ServicePurchaseState(
          stage: ServicePurchaseStage.timedOut,
          flow: ServicePurchaseFlow.none,
          submitting: false,
          orderNo: state.orderNo,
        );
        onAbandoned?.call();
      },
    );
  }

  /// 启动待确认轮询（[servicePurchasePollInterval] 一次，最多
  /// [servicePurchasePollAttemptLimit] 次）。
  void startPolling({
    required String orderNo,
    required ServicePurchaseProbe probe,
    required ServicePurchaseHost host,
    bool announce = true,
  }) {
    stopPolling();
    _pollOrderNo = orderNo;
    _pollAttempts = 0;
    _pollTickCount = 0;
    _pollWatch
      ..reset()
      ..start();
    state = ServicePurchaseState(
      stage: ServicePurchaseStage.polling,
      flow: state.flow,
      submitting: true,
      orderNo: orderNo,
      notice: announce ? _notice(_messages.pollingStarted) : state.notice,
    );
    _pollTimer = Timer.periodic(servicePurchasePollInterval, (_) {
      // 前台门：退后台期间跳过轮询（不发 HTTP），回前台后下一 tick 自动恢复。
      if (!ref.read(appForegroundProvider)) return;
      unawaited(_checkPolling(probe: probe, host: host));
    });
  }

  /// 立即探测一次（页面「刷新结果」按钮使用）。
  Future<void> checkPollingNow({
    required ServicePurchaseProbe probe,
    required ServicePurchaseHost host,
  }) => _checkPolling(probe: probe, host: host);

  Future<void> _checkPolling({
    required ServicePurchaseProbe probe,
    required ServicePurchaseHost host,
  }) async {
    if (_probing) return;
    final orderNo = _pollOrderNo;
    if (orderNo == null) {
      stopPolling();
      return;
    }
    _probing = true;
    // 埋点：每轮轮询上报一次 tick（3 s × 20 次，是「未定态」唯一的过程证据）。
    _pollTickCount += 1;
    _paymentAnalytics.pollTick(
      attempt: _pollTickCount,
      elapsedMs: _pollWatch.elapsedMilliseconds,
      status: 'pending',
    );
    final ServicePurchasePollOutcome outcome;
    try {
      outcome = await probe();
    } finally {
      _probing = false;
    }
    // 探测期间可能已发起新支付或已收尾，旧结果必须丢弃。
    if (_pollOrderNo != orderNo) return;
    switch (outcome) {
      case ServicePurchasePollOutcome.paid:
        await settle(
          _messages.pollPaid,
          host,
          stage: ServicePurchaseStage.succeeded,
        );
      case ServicePurchasePollOutcome.expired:
        await settle(_messages.orderExpired, host);
      case ServicePurchasePollOutcome.notFound:
        await settle(_messages.orderStateChangedRefresh, host);
      case ServicePurchasePollOutcome.stateChanged:
        await settle(_messages.orderStateUpdated, host);
      case ServicePurchasePollOutcome.pending:
        _pollAttempts += 1;
        state = ServicePurchaseState(
          stage: ServicePurchaseStage.polling,
          flow: state.flow,
          submitting: true,
          orderNo: orderNo,
          pollAttempts: _pollAttempts,
        );
        if (_pollAttempts >= servicePurchasePollAttemptLimit) {
          await settle(_messages.pollTimedOut, host);
        }
    }
  }

  /// 支付终态后的统一收尾：退出订单详情页（若正在查看）并刷新列表台账，
  /// 同时释放防重入标记。
  Future<void> settle(
    String message,
    ServicePurchaseHost host, {
    ServicePurchaseStage? stage,
  }) async {
    stopPolling();
    host.onExitDetail?.call();
    await host.refreshOrders?.call();
    // 埋点：结算段（客户端观测）+ 一次尝试的最终结论。
    // 毛球支付没有轮询阶段，这里的 attempts 为 0 属正常。
    final analytics = _paymentAnalytics;
    final paymentMethod = _analyticsPaymentMethod;
    final pollElapsedMs = _pollWatch.elapsedMilliseconds;
    final succeeded = stage == ServicePurchaseStage.succeeded;
    final timedOut = stage == ServicePurchaseStage.timedOut;
    if (pollElapsedMs > 0) {
      analytics.pollFinish(
        ok: succeeded,
        outcome: succeeded ? 'paid' : (timedOut ? 'timeout' : 'state_changed'),
        attempts: _pollTickCount,
        elapsedMs: pollElapsedMs,
      );
      if (timedOut) {
        analytics.pollTimeout(
          attempts: _pollTickCount,
          lastStatus: 'pending',
          elapsedMs: pollElapsedMs,
        );
      }
    }
    if (paymentMethod.isNotEmpty) {
      analytics.settleSubmit(
        paymentMethod: paymentMethod,
        orderNo: state.orderNo,
        orderResume: state.flow == ServicePurchaseFlow.orderResume,
      );
      analytics.settleResult(
        ok: succeeded,
        costMs: pollElapsedMs,
        settled: succeeded,
      );
      analytics.funnelSettled(paymentMethod: paymentMethod, settled: succeeded);
      // 漏斗最后一段：只有结算成功、权益已建立才算「到账」。
      if (succeeded) {
        analytics.funnelEntitled(
          paymentMethod: paymentMethod,
          orderNo: state.orderNo,
        );
      }
      analytics.payResult(
        ok: succeeded,
        outcome: succeeded ? 'success' : (timedOut ? 'timeout' : 'fail'),
        paymentMethod: paymentMethod,
        totalCostMs: pollElapsedMs,
        settled: succeeded,
      );
    }
    // 静默收尾（空消息，例如页面在别处已经提示过）保留当前阶段，
    // 避免把「刚刚超时」这类状态无条件改写成「失败」。
    final settledStage =
        stage ?? (message.isEmpty ? state.stage : ServicePurchaseStage.failed);
    // 只有成功终态才走业务收尾：超时 / 过期 / 状态变化都不是「权益已建立」，
    // 不能拿 [ServicePurchaseHost.refreshOrders] 当成功钩子用（那会在超时后
    // 误触发一次开通 / 提交作业）。
    if (settledStage == ServicePurchaseStage.succeeded) {
      await host.onSucceeded?.call();
    }
    state = ServicePurchaseState(
      stage: settledStage,
      // 终态复位流程归属，避免已结束的流程继续拦截对应入口。
      flow: ServicePurchaseFlow.none,
      submitting: false,
      orderNo: state.orderNo,
      // 空消息不要制造一条空提示让页面弹出空气泡。
      notice: message.isEmpty ? state.notice : _notice(message),
    );
  }

  /// 只释放防重入与流程归属，不改变阶段、不产生提示。
  ///
  /// 供「后续状态由业务侧自己的控制器承载」的链路使用（如会员购买：渠道拉起完成后
  /// 由 `ProfileMembershipPurchaseControllerNotifier` 进入待确认轮询并收尾，编排器
  /// 这边只负责不把 [ServicePurchaseState.submitting] 一直挂在真值上）。
  void releaseFlow() {
    stopPolling();
    _waitingForChannel = false;
    _graceTimer?.cancel();
    _graceTimer = null;
    state = ServicePurchaseState(
      stage: state.stage,
      orderNo: state.orderNo,
      notice: state.notice,
    );
  }

  /// 支付方式面板被用户关闭（未选渠道即退出）：`abandoned{reason: panel_close}`。
  ///
  /// 这一阶段还没下单、没拉起渠道，所以耗时记 0、`lastStatus` 记 `no_channel`。
  /// 它**不占用**本次尝试的放弃名额（[_abandonReported]）：面板关闭发生在
  /// [beginAttempt] 之前，「开一次面板 / 关一次」就是一次独立的放弃——连续开关
  /// 两次要能看见两条，否则放弃率会被算低。
  void abandonPanelClosed() => _paymentAnalytics.abandoned(
    reason: 'panel_close',
    lastStatus: 'no_channel',
    elapsedMs: 0,
  );

  /// 用户在支付进行中主动返回 / 关闭支付流程：`abandoned{reason: user_exit}`。
  ///
  /// 只在确实有一次尝试在飞（[ServicePurchaseState.submitting]）时上报：
  /// 支付已经收尾后再点返回 / 关闭，不会被误记成一次放弃。
  void abandonUserExit() {
    if (!state.submitting) return;
    _reportAbandoned(
      reason: 'user_exit',
      lastStatus: state.stage.name,
      elapsedMs: _channelWatch.isRunning
          ? _channelWatch.elapsedMilliseconds
          : 0,
    );
  }

  /// 放弃原因的唯一出口：同一笔尝试只发一条（先到先得）。
  void _reportAbandoned({
    required String reason,
    required String lastStatus,
    required int elapsedMs,
  }) {
    if (_abandonReported) return;
    _abandonReported = true;
    _paymentAnalytics.abandoned(
      reason: reason,
      lastStatus: lastStatus,
      elapsedMs: elapsedMs,
    );
  }

  /// App 切到后台、待确认轮询被前台门暂停：`poll_paused_background`。
  ///
  /// 只在「确实有一次尝试在飞（[ServicePurchaseState.submitting] 或已绑定的
  /// [_pollOrderNo]）且轮询 timer 正在跑」时上报：渠道拉起中、已经收尾、或根本没
  /// 起轮询的流程切后台都不算轮询暂停。同一段后台由 [_pollPausedReported] 去重。
  void _reportPollPausedBackground() {
    if (_pollPausedReported) return;
    if (!state.submitting && _pollOrderNo == null) return;
    if (!isPolling) return;
    _pollPausedReported = true;
    _paymentAnalytics.pollPausedBackground(
      attempt: _pollTickCount,
      elapsedMs: _pollWatch.elapsedMilliseconds,
    );
  }

  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _pollOrderNo = null;
    _pollAttempts = 0;
    _probing = false;
  }

  /// 流程整体复位（弹层关闭 / 页面销毁）。
  void reset() {
    _cancelTimers();
    _session += 1; // 使在途回调立即失效
    state = const ServicePurchaseState();
  }

  /// 把购买流程映射为埋点流程 ID（支付事件双写用）。
  ///
  /// 双写规则见 docs/埋点方案/03 §3：任何付费都要同时归属 `order_pay` 与业务流；
  /// 这里只给出业务流 ID，`order_pay` 由 [PaymentAnalytics] 内部补上。
  static String? _analyticsFlowIdOf(ServicePurchaseFlow flow) => switch (flow) {
    ServicePurchaseFlow.none => null,
    ServicePurchaseFlow.orderResume => AnalyticsFlowId.orderManage,
    ServicePurchaseFlow.membership => AnalyticsFlowId.orderMember,
    ServicePurchaseFlow.topUp => AnalyticsFlowId.orderTopup,
    ServicePurchaseFlow.deviceService => AnalyticsFlowId.orderService,
  };

  // ── App Store 内购三段式 ────────────────────────────────────────────────

  /// 第一段：发起 StoreKit 购买。
  ///
  /// 成功后**不** `finish`，交易留给第三段 [finishApple]——必须在服务端验签
  /// 结算成功之后才调用。
  ///
  /// 三种结果必须由调用方分别处理，不能合并：会员购买在「前置条件不满足」时要
  /// 提示并关闭弹层，而毛球充值在同一情况下是**静默**返回 false（见
  /// [ServicePurchaseAppleStatus]）。
  Future<ServicePurchaseAppleOutcome> purchaseApple({
    required String? productId,
    ServicePurchaseFlow flow = ServicePurchaseFlow.none,
    void Function(bool submitting)? onSubmittingChanged,
  }) async {
    if (productId == null || productId.isEmpty) {
      return ServicePurchaseAppleOutcome.unavailable(
        _messages.planAppStoreUnsupported,
      );
    }
    final gateway = ref.read(iapGatewayProvider);
    if (gateway == null) {
      return ServicePurchaseAppleOutcome.unavailable(
        _messages.devicePaymentUnsupported,
      );
    }
    onSubmittingChanged?.call(true);
    // 新一次内购尝试：清掉上一次的放弃去重标记（与 payWithChannel 同一口径）。
    _abandonReported = false;
    state = ServicePurchaseState(
      stage: ServicePurchaseStage.submitting,
      flow: flow,
      submitting: true,
      orderNo: state.orderNo,
    );
    final storeResult = await gateway.purchase(
      productId: productId,
      appAccountToken: SecureUuidV7Generator().generate(),
    );
    if (storeResult.status != IapPurchaseStatus.success) {
      onSubmittingChanged?.call(false);
      // 失败/未知结果展示可定位的具体原因（商品未上架/能力缺失/验签失败等），
      // 取消/待确认/不支持沿用既有通用文案。
      final message = switch (storeResult.status) {
        IapPurchaseStatus.failed ||
        IapPurchaseStatus.unknown => _messages.iapFailure(storeResult),
        _ => _messages.iapResult(storeResult.status),
      };
      finishWithNotice(
        message,
        stage: switch (storeResult.status) {
          IapPurchaseStatus.cancelled => ServicePurchaseStage.cancelled,
          _ => ServicePurchaseStage.failed,
        },
      );
      return const ServicePurchaseAppleOutcome.notPurchased();
    }
    return ServicePurchaseAppleOutcome.purchased(storeResult);
  }

  /// 第三段：终结一笔 StoreKit 交易。
  ///
  /// 凭证缺失或服务端结算失败时**不要**调用，保留交易交给补单协调器复核。
  Future<void> finishApple(String? transactionId) async {
    if (transactionId == null || transactionId.isEmpty) return;
    final gateway = ref.read(iapGatewayProvider);
    if (gateway == null) return;
    await gateway.finish(transactionId);
  }

  /// 内购流程收尾为成功态（服务端已结算）。
  void completeWithNotice(String message, {bool notify = true}) {
    stopPolling();
    state = ServicePurchaseState(
      stage: ServicePurchaseStage.succeeded,
      // 终态复位流程归属，避免已结束的流程继续拦截对应入口。
      flow: ServicePurchaseFlow.none,
      submitting: false,
      orderNo: state.orderNo,
      notice: notify ? _notice(message) : state.notice,
    );
  }

  // ── 内部 ────────────────────────────────────────────────────────────────

  ServicePurchaseNotice _notice(String message) =>
      ServicePurchaseNotice(token: ++_noticeToken, message: message);

  void _cancelTimers() {
    _graceTimer?.cancel();
    _graceTimer = null;
    stopPolling();
    _waitingForChannel = false;
    _graceExpired = false;
    // 流程整体复位（弹层关闭 / 页面销毁）后，下一笔重新拥有一次放弃名额。
    _abandonReported = false;
  }
}

final servicePurchaseControllerProvider =
    NotifierProvider<ServicePurchaseControllerNotifier, ServicePurchaseState>(
      ServicePurchaseControllerNotifier.new,
    );
