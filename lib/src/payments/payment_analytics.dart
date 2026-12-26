import '../analytics/analytics_client.dart';
import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';

/// 支付链路的埋点发射器（docs/埋点方案/04-事件字典-D-支付链路细化.md）。
///
/// 为什么单独一个类：支付是全 App 最需要细化的链路（4 条通道 / 7 段漏斗 / 未定态），
/// 但只有支付编排器知道「渠道拉起、回调、轮询、结算」这些阶段；业务页只负责曝光与选档位。
/// 把阶段事件收敛到一处，避免每个页面各写一套轮询类事件。
///
/// 双写：每次尝试同时归属 `order_pay` 与业务流（会员/云存储/AI/小屋/形象），
/// 两条事件共享同一个 `triggerId`，看板按 `(clientId, triggerId)` 去重。
final class PaymentAnalytics {
  const PaymentAnalytics(this._client, {this.businessFlowId});

  final AnalyticsClient _client;

  /// 业务流 ID（如 `order_member` / `order_service` / `avatar_spine`）；为空时只写 `order_pay`。
  final String? businessFlowId;

  /// 双写用的流程列表。
  List<String> get _flows => <String>[
    AnalyticsFlowId.orderPay,
    if (businessFlowId != null && businessFlowId!.isNotEmpty) businessFlowId!,
  ];

  /// 渠道拉起提交（微信/支付宝 MethodChannel 或 StoreKit）。
  void channelLaunchSubmit({
    required String paymentMethod,
    String? orderNo,
    bool orderResume = false,
  }) {
    _client.track(
      AnalyticsEventKey.channelLaunchSubmit,
      etype: AnalyticsEtype.submit,
      pageId: AnalyticsPageId.orderPaySheet,
      flowIds: _flows,
      params: <String, Object?>{
        'paymentMethod': paymentMethod,
        if (orderNo != null && orderNo.isNotEmpty) 'orderNo': orderNo,
        'orderResume': orderResume,
      },
    );
  }

  /// 渠道拉起结果。
  ///
  /// [nativeCode] 原样上报（微信 `6001`、支付宝 `-2`、StoreKit `STOREKIT_*`），
  /// 语义映射留在看板侧，渠道升级不需要发版。
  void channelLaunchResult({
    required String paymentMethod,
    required bool ok,
    String? code,
    String? nativeCode,
    required int costMs,
  }) {
    _client.track(
      AnalyticsEventKey.channelLaunchResult,
      etype: AnalyticsEtype.result,
      pageId: AnalyticsPageId.orderPaySheet,
      flowIds: _flows,
      params: <String, Object?>{
        'paymentMethod': paymentMethod,
        'ok': ok,
        'costMs': costMs,
        if (!ok && code != null) 'code': code,
        if (nativeCode != null && nativeCode.isNotEmpty)
          'nativeCode': nativeCode,
      },
    );
  }

  /// 渠道回调（客户端观测，不是资金事实）。
  void channelCallback({
    required String paymentMethod,
    required String status,
    String? nativeCode,
  }) {
    _client.track(
      AnalyticsEventKey.channelCallback,
      etype: AnalyticsEtype.step,
      pageId: AnalyticsPageId.orderPaySheet,
      flowIds: _flows,
      params: <String, Object?>{
        'paymentMethod': paymentMethod,
        'status': status,
        if (nativeCode != null && nativeCode.isNotEmpty)
          'nativeCode': nativeCode,
      },
    );
  }

  /// 漏斗：支付方式面板曝光（续付没有面板，用 `orderResume: true` 标出）。
  ///
  /// 口径说明：各业务线的支付面板是各自实现的浮层（形象、智能喂食、会员、云服务…），
  /// 没有统一入口可挂载，因此这里取「用户进入一次支付流程」作为面板曝光：
  /// 走到这一步时用户已经在看渠道按钮。看板把这一段当作漏斗分母，
  /// 与 `order_pay` 的七段口径一一对应；跨段落的真实流失（选渠道后放弃下单）
  /// 需要各业务面板单独接 `funnel_channel_selected` 才能看见。
  void funnelView({
    String? entry,
    bool orderResume = false,
    bool reportPageView = true,
  }) {
    // 各业务线的支付面板都是自己的浮层，没有统一路由：面板真正出现时补一次
    // order.pay.sheet 的 page_view；beginAttempt 的第二次 funnelView 传 false，
    // 避免同一面板在选渠道时被重复算一次曝光。
    if (reportPageView) {
      _client.pageView(
        AnalyticsPageId.orderPaySheet,
        entry: 'dialog',
        flowId: AnalyticsFlowId.orderPay,
      );
    }
    _client.track(
      AnalyticsEventKey.funnelView,
      etype: AnalyticsEtype.step,
      pageId: AnalyticsPageId.orderPaySheet,
      flowId: AnalyticsFlowId.orderPay,
      params: <String, Object?>{
        if (entry != null && entry.isNotEmpty) 'entry': entry,
        if (orderResume) 'orderResume': true,
      },
    );
  }

  /// 漏斗：用户选定支付渠道。
  void funnelChannelSelected(String paymentMethod, {bool orderResume = false}) {
    _client.track(
      AnalyticsEventKey.funnelChannelSelected,
      etype: AnalyticsEtype.step,
      pageId: AnalyticsPageId.orderPaySheet,
      flowId: AnalyticsFlowId.orderPay,
      params: <String, Object?>{
        'paymentMethod': paymentMethod,
        if (orderResume) 'orderResume': true,
      },
    );
  }

  /// 漏斗：订单创建成功（已拿到渠道拉起参数）。
  void funnelOrderCreated({
    required String paymentMethod,
    String? orderNo,
    bool orderResume = false,
  }) {
    _client.track(
      AnalyticsEventKey.funnelOrderCreated,
      etype: AnalyticsEtype.step,
      pageId: AnalyticsPageId.orderPaySheet,
      flowId: AnalyticsFlowId.orderPay,
      params: <String, Object?>{
        'paymentMethod': paymentMethod,
        if (orderNo != null && orderNo.isNotEmpty) 'orderNo': orderNo,
        if (orderResume) 'orderResume': true,
      },
    );
  }

  /// 漏斗：权益到账（结算成功、业务侧权益已建立）。
  void funnelEntitled({required String paymentMethod, String? orderNo}) {
    // 权益到账即支付面板的成功收尾：结束 order.pay.sheet 的停留计时。
    _client.pageLeave(AnalyticsPageId.orderPaySheet, leave: 'back');
    _client.track(
      AnalyticsEventKey.funnelEntitled,
      etype: AnalyticsEtype.step,
      pageId: AnalyticsPageId.orderPaySheet,
      flowId: AnalyticsFlowId.orderPay,
      params: <String, Object?>{
        'paymentMethod': paymentMethod,
        if (orderNo != null && orderNo.isNotEmpty) 'orderNo': orderNo,
      },
    );
  }

  /// 漏斗：渠道已拉起。
  void funnelLaunched(String paymentMethod) {
    _client.track(
      AnalyticsEventKey.funnelLaunched,
      etype: AnalyticsEtype.step,
      pageId: AnalyticsPageId.orderPaySheet,
      flowId: AnalyticsFlowId.orderPay,
      params: <String, Object?>{'paymentMethod': paymentMethod},
    );
  }

  /// 轮询一次订单状态（3 s × 20 次；默认 100% 采集，是未定态的唯一证据）。
  void pollTick({
    required int attempt,
    required int elapsedMs,
    required String status,
  }) {
    _client.track(
      AnalyticsEventKey.pollTick,
      etype: AnalyticsEtype.step,
      pageId: AnalyticsPageId.orderPaySheet,
      flowId: AnalyticsFlowId.orderPay,
      params: <String, Object?>{
        'attempt': attempt,
        'elapsedMs': elapsedMs,
        'status': status,
      },
    );
  }

  /// 轮询结束（paid / timeout / state_changed / not_found）。
  void pollFinish({
    required bool ok,
    required String outcome,
    required int attempts,
    required int elapsedMs,
  }) {
    _client.track(
      AnalyticsEventKey.pollFinish,
      etype: AnalyticsEtype.result,
      pageId: AnalyticsPageId.orderPaySheet,
      flowId: AnalyticsFlowId.orderPay,
      params: <String, Object?>{
        'ok': ok,
        'outcome': outcome,
        'attempts': attempts,
        'elapsedMs': elapsedMs,
      },
    );
  }

  /// 未定态：60 s 内没等到终态（钱可能到了但客户端没确认）。
  void pollTimeout({
    required int attempts,
    required String lastStatus,
    required int elapsedMs,
  }) {
    _client.track(
      AnalyticsEventKey.pollTimeout,
      etype: AnalyticsEtype.step,
      pageId: AnalyticsPageId.orderPaySheet,
      flowId: AnalyticsFlowId.orderPay,
      params: <String, Object?>{
        'attempts': attempts,
        'lastStatus': lastStatus,
        'elapsedMs': elapsedMs,
      },
    );
  }

  /// 会话放弃（编排器层）：stale / background / user_exit。
  void abandoned({
    required String reason,
    required String lastStatus,
    required int elapsedMs,
  }) {
    // 面板关闭 / 放弃：结束 order.pay.sheet 的停留计时（没有配对曝光时 leave 自动忽略）。
    _client.pageLeave(AnalyticsPageId.orderPaySheet, leave: 'back');
    _client.track(
      AnalyticsEventKey.abandoned,
      etype: AnalyticsEtype.step,
      pageId: AnalyticsPageId.orderPaySheet,
      flowId: AnalyticsFlowId.orderPay,
      params: <String, Object?>{
        'reason': reason,
        'lastStatus': lastStatus,
        'elapsedMs': elapsedMs,
      },
    );
  }

  /// 退后台暂停轮询。
  void pollPausedBackground({required int attempt, required int elapsedMs}) {
    _client.track(
      AnalyticsEventKey.pollPausedBackground,
      etype: AnalyticsEtype.step,
      pageId: AnalyticsPageId.orderPaySheet,
      flowId: AnalyticsFlowId.orderPay,
      params: <String, Object?>{'attempt': attempt, 'elapsedMs': elapsedMs},
    );
  }

  /// 结算开始（服务端确认到账 / 毛球回包）。
  void settleSubmit({
    required String paymentMethod,
    String? orderNo,
    bool orderResume = false,
  }) {
    _client.track(
      AnalyticsEventKey.settleSubmit,
      etype: AnalyticsEtype.submit,
      pageId: AnalyticsPageId.orderPaySheet,
      flowIds: _flows,
      params: <String, Object?>{
        'paymentMethod': paymentMethod,
        if (orderNo != null && orderNo.isNotEmpty) 'orderNo': orderNo,
        'orderResume': orderResume,
      },
    );
  }

  /// 结算结果。
  void settleResult({
    required bool ok,
    required int costMs,
    String? code,
    String? serverResultCode,
    bool settled = false,
  }) {
    _client.track(
      AnalyticsEventKey.settleResult,
      etype: AnalyticsEtype.result,
      pageId: AnalyticsPageId.orderPaySheet,
      flowIds: _flows,
      params: <String, Object?>{
        'ok': ok,
        'costMs': costMs,
        'settled': settled,
        if (!ok && code != null) 'code': code,
        if (serverResultCode != null && serverResultCode.isNotEmpty)
          'serverResultCode': serverResultCode,
      },
    );
  }

  /// 漏斗：渠道回执成功（客户端观测）。
  void funnelChannelPaid({required String paymentMethod, String? nativeCode}) {
    _client.track(
      AnalyticsEventKey.funnelChannelPaid,
      etype: AnalyticsEtype.step,
      pageId: AnalyticsPageId.orderPaySheet,
      flowId: AnalyticsFlowId.orderPay,
      params: <String, Object?>{
        'paymentMethod': paymentMethod,
        if (nativeCode != null && nativeCode.isNotEmpty)
          'nativeCode': nativeCode,
      },
    );
  }

  /// 漏斗：服务端确认到账（客户端轮询/回包观测）。
  void funnelSettled({required String paymentMethod, required bool settled}) {
    _client.track(
      AnalyticsEventKey.funnelSettled,
      etype: AnalyticsEtype.step,
      pageId: AnalyticsPageId.orderPaySheet,
      flowId: AnalyticsFlowId.orderPay,
      params: <String, Object?>{
        'paymentMethod': paymentMethod,
        'settled': settled,
      },
    );
  }

  /// 一次尝试的最终结论（每次尝试必须发一次）。
  void payResult({
    required bool ok,
    required String outcome,
    required String paymentMethod,
    required int totalCostMs,
    bool settled = false,
    String? code,
    int? priceMinor,
  }) {
    _client.track(
      AnalyticsEventKey.payResult,
      etype: AnalyticsEtype.result,
      pageId: AnalyticsPageId.orderPaySheet,
      flowIds: _flows,
      params: <String, Object?>{
        'ok': ok,
        'outcome': outcome,
        'paymentMethod': paymentMethod,
        'totalCostMs': totalCostMs,
        'settled': settled,
        if (!ok && code != null) 'code': code,
        'priceMinor': ?priceMinor,
      },
      flushNow: true,
    );
  }
}
