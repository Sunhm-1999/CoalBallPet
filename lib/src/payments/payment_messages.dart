import '../config/app_config.dart';
import '../config/app_log.dart';
import 'iap_models.dart';
import 'payment_models.dart';

/// 支付与购买流程（微信支付 / 支付宝 / App Store 内购 / 下单支付结果）的用户可见文案。
///
/// 与其余目录同构：按语言切分，全部文案集中在此，页面不散落硬编码（AGENTS §27）。
///
/// 注意：第三方支付渠道名称（微信支付 / 支付宝 / App Store）属于**品牌名**，
/// 英文界面沿用官方英文写法（WeChat Pay / Alipay / App Store），不逐字直译——
/// 既有渠道名文案由 `profile_messages.dart` 的 `wechatPayLabel` / `alipayLabel`
/// 提供，本目录只负责「支付流程提示与结果」这一类文案。
final class PaymentMessageCatalog {
  const PaymentMessageCatalog(this.language);

  const PaymentMessageCatalog.chinese() : language = AppLanguage.chinese;

  const PaymentMessageCatalog.english() : language = AppLanguage.english;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  // ---------- 渠道结果 ----------

  String get paymentCompletedConfirming =>
      _english ? 'Payment complete — confirming it now' : '支付已完成，正在确认到账';

  String get paymentCancelled => _english ? 'Payment canceled' : '支付已取消';

  String get paymentFailed =>
      _english ? 'Payment failed. Try again' : '支付失败，请重试';

  /// 无法归类的内购失败：把原始 code 展示出来便于联调定位。
  String paymentFailedWithCode(String code) =>
      _english ? 'Payment failed ($code)' : '支付失败（$code）';

  String get paymentResultUnknown => _english
      ? 'Payment result unknown — refresh in a moment'
      : '支付结果未知，请稍后刷新';

  String get paymentResultTimeout => _english
      ? 'Still confirming the payment — refresh in a moment'
      : '支付结果确认超时，请稍后刷新';

  String get paymentWaitingCheck => _english
      ? 'Payment in progress — check the result later'
      : '支付处理中，请稍后查看结果';

  String get paymentPendingApproval => _english
      ? 'Payment pending — credited once it is approved'
      : '支付待确认，通过后自动到账';

  /// 设备/平台不支持该渠道（会员购买、毛球充值、法币落地页共用同一条口径）。
  String get devicePaymentUnsupported => _english
      ? 'This payment method is not supported on this device'
      : '当前设备暂不支持该支付方式';

  String get planAppStoreUnsupported => _english
      ? 'This plan cannot be paid via the App Store'
      : '该套餐暂不支持 App Store 支付';

  /// 白名单 iOS 账号点到了被隐藏的微信/支付宝入口（渠道展示门控的点击兜底，
  /// 正常渲染下不会出现）：引导去 App Store 完成订阅。
  String get appStoreSubscriptionRequired => _english
      ? 'Please complete the subscription in the App Store'
      : '请在 App Store 内完成订阅';

  /// 第三方渠道拉起结果 → 用户可见提示（唯一实现）。
  String paymentResult(PaymentResult result) => switch (result.status) {
    PaymentStatus.success => paymentCompletedConfirming,
    PaymentStatus.waitingCheck => paymentWaitingCheck,
    PaymentStatus.timeout => paymentResultTimeout,
    PaymentStatus.cancelled => paymentCancelled,
    PaymentStatus.failed => paymentFailed,
    PaymentStatus.unsupported => devicePaymentUnsupported,
    PaymentStatus.unknown => paymentResultUnknown,
  };

  /// App Store 内购结果 → 用户可见提示（唯一实现）。
  String iapResult(IapPurchaseStatus status) => switch (status) {
    IapPurchaseStatus.success => paymentCompletedConfirming,
    IapPurchaseStatus.cancelled => paymentCancelled,
    IapPurchaseStatus.pending => paymentPendingApproval,
    IapPurchaseStatus.failed => paymentFailed,
    IapPurchaseStatus.unsupported => devicePaymentUnsupported,
    IapPurchaseStatus.unknown => paymentResultUnknown,
  };

  /// App Store 购买失败时的具体提示：按原生桥归类错误码给出可理解的文案；
  /// 无法归类的失败把原始 code 直接展示在提示里（联调定位用），原始 message
  /// 打到调试日志。真机必须用最新代码的 debug 构建复现才能看到日志。
  String iapFailure(IapPurchaseResult purchase) {
    switch (purchase.code) {
      case 'STOREKIT_PRODUCT_NOT_FOUND':
        return _english
            ? 'This item is not on the App Store yet — try again later'
            : '该商品暂未在 App Store 上架，请稍后重试';
      case 'STOREKIT_NOT_AVAILABLE':
        return _english
            ? 'App Store payment is not supported on this device'
            : '当前设备暂不支持 App Store 支付';
      case 'STOREKIT_VERIFICATION_FAILED':
        return _english
            ? 'Transaction verification failed — try again'
            : '交易校验失败，请重试';
    }
    appLog(
      'apple_iap purchase failed: code=${purchase.code} '
      'message=${purchase.message}',
    );
    final code = purchase.code;
    return code == null || code.isEmpty
        ? paymentFailed
        : paymentFailedWithCode(code);
  }

  // ---------- 编排器流程提示 ----------

  /// 待确认轮询开始时的提示。
  String get pollingStarted =>
      _english ? 'Payment in progress — one moment…' : '支付处理中，请稍候…';

  /// 轮询探测到订单已支付。
  String get pollPaid => _english ? 'Payment complete' : '支付已完成';

  /// 订单已过期。
  String get orderExpired => _english
      ? 'This order expired — place a new one to buy'
      : '订单已过期，如需购买请重新下单';

  /// 订单已离开「待支付」且当前结果集里查不到（例如等待期间切了筛选）。
  String get orderStateChangedRefresh => _english
      ? 'Order status updated — check the latest result'
      : '订单状态已更新，请查看最新结果';

  /// 订单状态已更新（仍在结果集里）。
  String get orderStateUpdated => _english ? 'Order status updated' : '订单状态已更新';

  /// 轮询次数用尽仍未确认。
  String get pollTimedOut => paymentResultTimeout;

  // ---------- 法币落地页（设备云服务） ----------

  String get appleReceiptMissing => _english
      ? 'The transaction receipt is missing — retry from “My orders” later'
      : '交易凭证缺失，请稍后在「我的订单」重试';

  String get appleResultConfirmFailed => _english
      ? 'Could not confirm the payment — retry from “My orders” later'
      : '支付结果确认失败，请稍后在「我的订单」重试';

  String get paymentParamsFailed => _english
      ? 'Could not start the payment — try again later'
      : '支付参数生成失败，请稍后重试';
}
