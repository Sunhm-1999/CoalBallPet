import '../config/app_config.dart';
import 'orders_repository.dart';

final class OrdersMessageCatalog {
  const OrdersMessageCatalog(this.language);

  const OrdersMessageCatalog.chinese() : language = AppLanguage.chinese;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  // ---------- 云回看 / 云存储权益开通页 + 全能 AI 开通页 ----------

  /// 云回看（云存储权益）开通页标题。
  ///
  /// 2026-11-25 用户口径（逐字）：「开通云存储权益页面的标题就是改为云回看服务」
  /// —— 原来写的是「开通云存储权益」，改成「云回看服务」（英文同步 'Cloud
  /// Playback'，与 App 内 `cloudPlaybackLabel` 同一叫法）。
  String get cloudServicePageTitle => _english ? 'Cloud Playback' : '云回看服务';

  /// 云回看开通页返回按钮的无障碍文案（回到设备消息卡的回看入口）。
  String get cloudServiceBackLabel => _english ? 'Back to playback' : '返回卡回看';

  /// 开通页「适用设备」默认展示：账号下有带摄像头设备但用户没显式选择时。
  ///
  /// 2026-11-12：云回看 / 全能 AI 权益都按设备的摄像头能力（`camera_ability=1`）
  /// 绑定，带摄像头的喂食器同样适用，文案不再写死「摄像机」。
  String get cloudCameraOneLabel =>
      _english ? '1 compatible device' : '当前 1 台可用设备';

  /// 开通页「适用设备」在账号下没有带摄像头设备时的提示。
  String get cloudCameraNoneLabel =>
      _english ? 'No compatible device' : '暂无可用设备';

  /// 下单前没有可用带摄像头设备的提示（云回看与全能 AI 开通页共用）。
  String get cameraRequiredNotice => _english
      ? 'No compatible device. Choose a camera-equipped device first'
      : '暂无可用的带摄像头设备，请先选择适用的设备';

  /// 选中的设备不是摄像机（`ORDER_DEVICE_REQUIREMENT_MISMATCH`）时的提示。
  String get cloudDeviceNotCameraNotice => _english
      ? 'This device is not a camera. Pick a camera device'
      : '该设备不是摄像机，请重新选择摄像机设备';

  /// 套餐已下架/目录刷新后原选中套餐不存在时的提示。
  String get cloudPlanCatalogChangedNotice => _english
      ? 'The plan list has changed. Choose a plan again'
      : '套餐目录已更新，请重新选择套餐';

  /// 服务端按目录实时价复核不通过时的提示（不按旧价成交）。
  String get cloudPlanPriceChangedNotice => _english
      ? 'The plan price has changed. Please confirm again'
      : '套餐价格已更新，请重新确认';

  String presentFailure(OrdersFailure failure) {
    // App Store 交易校验相关错误有专门文案（见 codex/code/code.md 登记），
    // 优先按服务端错误码匹配，再回退按失败类型匹配。
    return switch (failure.serverCode) {
      'ORDER_APPLE_TRANSACTION_INVALID' =>
        _english ? 'Payment verification failed. Try again' : '支付凭证校验失败，请重试',
      'ORDER_APPLE_PRODUCT_NOT_FOUND' =>
        _english ? 'This product is unavailable' : '该商品暂不可用，请稍后重试',
      'ORDER_APPLE_PRODUCT_LEVEL_MISMATCH' => _appleProductLevelMismatchText,
      'ORDER_PAYMENT_CREDENTIAL_MISSING' => _paymentCredentialMissingText,
      'ORDER_PAYMENT_CLOSE_FAILED' =>
        _english ? 'Could not cancel — try again' : '取消失败，请重试',
      _ => _presentByKind(failure),
    };
  }

  /// 支付宝订单缺少已保存的预下单凭证（`ORDER_PAYMENT_CREDENTIAL_MISSING`，409）时的提示。
  ///
  /// 触发场景：历史遗留或凭证保存环节失败的在途支付宝订单——支付宝不允许对同一商户订单号
  /// 重复预下单，服务端无法再为它生成可拉起的支付参数，重试永远不会成功。此前服务端把它当作
  /// 渠道不可用（503）返回，用户看到的是「服务暂时不可用，请稍后再试」并被引导反复重试；
  /// 现在按业务事实提示：这笔订单已不可支付，重新下单即可。
  String get _paymentCredentialMissingText => _english
      ? 'This order can no longer be paid. Please place a new order'
      : '该订单已无法支付，请重新下单';

  /// 会员档位低于折扣商品档位（如会员到期后仍用缓存折扣商品购买）时的提示：
  /// 引导重新进入购买页拉取当前档位商品（见 codex/code/code.md 登记）。
  String get _appleProductLevelMismatchText => _english
      ? 'Your membership tier has changed. Reopen the purchase page to pick the current option'
      : '会员档位已变化，请重新进入购买页选择当前档位商品';

  String _presentByKind(OrdersFailure failure) {
    return switch (failure.kind) {
      OrdersFailureKind.unauthenticated =>
        _english ? 'Your session has expired. Sign in again' : '登录状态已失效，请重新登录',
      OrdersFailureKind.permissionDenied =>
        _english ? 'You cannot view this order' : '当前账号无权查看该订单',
      OrdersFailureKind.notFound =>
        _english
            ? 'The order or account is no longer available'
            : '订单或账户不存在，请刷新后重试',
      OrdersFailureKind.validation =>
        _english ? 'The request could not be processed' : '请求参数异常，请稍后重试',
      OrdersFailureKind.conflict =>
        _english ? 'The data changed. Refresh and try again' : '数据状态已变化，请刷新后重试',
      OrdersFailureKind.insufficientPoints =>
        _english ? 'Not enough Furballs' : '毛球数量不足',
      OrdersFailureKind.deviceRequirementMismatch =>
        _english
            ? 'The device does not meet the benefit requirement'
            : '该设备不符合此权益的设备要求，请重新选择',
      OrdersFailureKind.rateLimited =>
        _english ? 'Too many requests. Try again later' : '操作过于频繁，请稍后再试',
      OrdersFailureKind.timeout =>
        _english ? 'The request timed out. Try again' : '请求超时，请重试',
      OrdersFailureKind.connection =>
        _english ? 'Unable to connect. Check your network' : '网络连接失败，请检查网络后重试',
      OrdersFailureKind.serviceUnavailable =>
        _english ? 'The service is temporarily unavailable' : '服务暂时不可用，请稍后再试',
      OrdersFailureKind.appleTransactionInvalid =>
        _english ? 'Payment verification failed. Try again' : '支付凭证校验失败，请重试',
      OrdersFailureKind.appleProductLevelMismatch =>
        _appleProductLevelMismatchText,
      OrdersFailureKind.contract =>
        _english
            ? 'The service response could not be processed'
            : '服务响应异常，请稍后再试',
      OrdersFailureKind.unsupportedPlatform =>
        _english
            ? 'This feature is unavailable on this platform'
            : '当前平台暂不支持此功能',
      OrdersFailureKind.sessionStorage =>
        _english
            ? 'The secure session could not be accessed'
            : '无法读取安全登录状态，请重新登录',
      OrdersFailureKind.cancelled => '',
      OrdersFailureKind.unknown =>
        _english ? 'Something went wrong. Try again' : '加载失败，请稍后重试',
    };
  }
}

// hot-reload probe marker
