import 'package:flutter/foundation.dart';

/// 数字商品支付渠道的可见性模式。
///
/// 见 [resolveServicePaymentChannels] 的口径说明。
enum ServicePaymentChannelMode {
  /// 微信 + 支付宝。
  wallet,

  /// 仅 App Store 订阅。
  appleOnly,

  /// 白名单 iOS 账号 + 该档位未上架 App Store：不出渠道，页面给提示。
  appleUnavailable,

  /// 白名单 iOS 账号但当前没有可选档位（目录加载中 / 无档位）：不出渠道，也不提示。
  noTier,
}

/// 数字商品（会员 / 毛球增购 / 设备云服务）的支付渠道可见性。
///
/// 页面只消费本对象的三个布尔量与「是否需要未上架提示」，不再各自手写平台判断。
final class ServicePaymentChannels {
  const ServicePaymentChannels._(this.mode);

  /// 微信 + 支付宝：**Android 与其他平台的固定口径**（不看白名单、不提供内购），
  /// iOS 非白名单账号同口径。
  static const ServicePaymentChannels wallet = ServicePaymentChannels._(
    ServicePaymentChannelMode.wallet,
  );

  /// 仅 App Store 订阅：iOS + 账号在 `ApplePayPhones` 白名单 + 该档位已上架。
  static const ServicePaymentChannels appleOnly = ServicePaymentChannels._(
    ServicePaymentChannelMode.appleOnly,
  );

  /// 白名单 iOS 账号 + 该档位未上架 App Store：**不出任何渠道**（不给钱包通道），
  /// 由页面按 [appleUnavailableHintNeeded] 展示「该套餐暂不支持 App Store 支付」。
  static const ServicePaymentChannels appleUnavailable =
      ServicePaymentChannels._(ServicePaymentChannelMode.appleUnavailable);

  /// 白名单 iOS 账号但还没有可选档位：不出渠道，也不提示（页面自己的
  /// 「套餐加载中 / 暂无套餐」文案仍在）。
  static const ServicePaymentChannels noTier = ServicePaymentChannels._(
    ServicePaymentChannelMode.noTier,
  );

  final ServicePaymentChannelMode mode;

  bool get showWechat => mode == ServicePaymentChannelMode.wallet;

  bool get showAlipay => mode == ServicePaymentChannelMode.wallet;

  bool get showApple => mode == ServicePaymentChannelMode.appleOnly;

  /// 三个渠道都不展示。
  bool get isEmpty => !showWechat && !showAlipay && !showApple;

  /// 是否应展示「该套餐暂不支持 App Store 支付」提示（仅未上架这一种空渠道场景，
  /// 目录加载中不算——那时的空渠道不是「未上架」）。
  bool get appleUnavailableHintNeeded =>
      mode == ServicePaymentChannelMode.appleUnavailable;
}

/// 解析数字商品页面的支付渠道可见性（**唯一实现**）。
///
/// 数字商品入口（云回看开通页、全能 AI 升级页、会员中心与毛球增购页）共用这一条；
/// 页面禁止再按平台各自判断。
///
/// 口径（2026-10-13 用户确认）：
/// 1. **只作用于 iOS**——Android 与其他平台**固定微信 + 支付宝**，白名单对它没有
///    任何影响，也不会出现 App Store 入口（内购在非 iOS 上本来就不可能拉起）；
/// 2. iOS + 账号在 `ApplePayPhones` 白名单（服务端 `applePayEnabled=true`）：
///    **只走 App Store 订阅**——该档位已上架（[appleProductId] 非空）时只渲染
///    App Store 一枚按钮，微信/支付宝隐藏；
/// 3. iOS + 白名单 + 该档位未上架：不给钱包通道，返回 [ServicePaymentChannels
///    .appleUnavailable]，页面提示「该套餐暂不支持 App Store 支付」；
/// 4. iOS + 非白名单账号：与 Android 一致，只展示微信 + 支付宝。
///
/// [applePayEnabled] 是服务端 `ApplePayPhones` 手机号白名单的逐账号判定结果
/// （设备套餐目录 / 会员中心 / 毛球增购目录接口同源，
/// 旧服务端不下发时按 `false`）；客户端**不硬编码手机号、不维护本地名单**。
///
/// [appleProductId] 传当前所选档位的 App Store 商品 ID，空串表示该档位未上架；
/// **传 `null` 表示当前没有可选档位**（目录加载中 / 没有档位）——此时白名单 iOS
/// 账号返回 [ServicePaymentChannels.noTier]，不展示渠道也不提示。
ServicePaymentChannels resolveServicePaymentChannels({
  required bool applePayEnabled,
  required String? appleProductId,
}) {
  // 非 iOS：固定微信 + 支付宝，白名单不参与判定。
  if (!isIosAppStorePaymentPlatform()) return ServicePaymentChannels.wallet;
  // iOS 非白名单账号：与 Android 同口径。
  if (!applePayEnabled) return ServicePaymentChannels.wallet;
  // 白名单 iOS 账号：只走 App Store 订阅。
  if (appleProductId == null) return ServicePaymentChannels.noTier;
  return appleProductId.trim().isEmpty
      ? ServicePaymentChannels.appleUnavailable
      : ServicePaymentChannels.appleOnly;
}

/// 当前是否为 iOS App Store 数字商品平台（渠道口径里唯一的平台原语）。
bool isIosAppStorePaymentPlatform() {
  return !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
}

/// 账号级口径：该账号在 iOS 上是否**只走 App Store 订阅**（白名单账号）。
///
/// 会员中心与毛球增购这两处是「一个账号一套渠道、档位只决定 Apple 是否可用」的页面
/// （页脚/套餐卡把渠道画成固定几枚按钮，档位差只影响 Apple 那枚是否出得来），因此
/// 用本判定取代逐档位调用 [resolveServicePaymentChannels]：
/// - 返回 true：微信/支付宝隐藏，App Store 按钮按所选档位 `appleProductId` 是否非空决定
///   （未上架时页面按下单前的既有提示拦截，与 β 口径一致）；
/// - 返回 false：Android/其他平台与 iOS 非白名单账号一律固定微信 + 支付宝。
bool isAppleExclusiveAccount({required bool applePayEnabled}) {
  return isIosAppStorePaymentPlatform() && applePayEnabled;
}
