// 摄像机「全能 AI」购买落地页（独立路由页）。
//
// 对应 xiaohe 的 AllRoundAiUpgradeScreen：营销头图 + 套餐横滑卡 + 功能卖点 +
// 底部设备卡/价格/开通按钮 + 服务协议。
//
// 服务支付化改造（§C4）后本页为**法币购买**：套餐目录来自设备云服务法币目录
// （`packageType=6`），下单走 `POST .../service_packages/purchase`，支付渠道拉起、
// 等待窗口与轮询交给 `DeviceServicePaymentRunner`。改造前这里是毛球直购
// （余额不足弹「购买毛球」→ 毛球购买页 → 返回刷新余额），该链路已整体删除。

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:video_player/video_player.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../camera/camera_messages.dart';
import '../device/device_messages.dart';
import '../orders/ai_service_controller_notifier.dart';
import '../orders/device_service_package_controller_notifier.dart';
import '../orders/device_service_package_models.dart';
import '../orders/orders_models.dart';
import '../payments/device_service_payment_runner.dart';
import '../payments/payment_analytics.dart';
import '../payments/service_agreement_link.dart';
import '../payments/service_payment_channels.dart';
import '../payments/service_purchase_controller_notifier.dart';
import '../theme/pet_tokens.dart';
import '../widgets/agreement_link_text.dart';
import '../widgets/comic_icon.dart';
import '../widgets/profile_formatters.dart';
import 'camera_ai_common.dart';
import 'camera_ai_service_page.dart';
import 'devices_cloud_service_widgets.dart';
import 'devices_common.dart';

import '../theme/pet_typography.dart';

/// 全能 AI 套餐在服务端 `packageType` 里的取值（`6/7` 属全能 AI）。
const String _aiPackageType = '6';

/// 全能 AI 宣传视频：暂复用公开的 COS mp4 地址作为兜底。
///
/// 后续应由后端下发新的可播放地址（如 `/api/v1/user/get_resources_url`
/// 的 `aiIntroduceVideo`）替换此常量，避免客户端硬编码资源地址。
const _aiPromoVideoFallbackUrl =
    'https://xiaohe-public-1311597033.cos.ap-nanjing.myqcloud.com/'
    'video_b.mp4';

/// 套餐展示顺序：带「推荐」角标的套餐固定排第一位（默认推荐套餐），
/// 其余保持服务端顺序；无推荐角标时保持服务端原序。
List<DeviceServicePackageOffer> _orderedAiPackages(
  List<DeviceServicePackageOffer> packages,
) {
  if (packages.length < 2) return packages;
  final recommendedIndex = packages.indexWhere(
    (package) => cloudBadgeLabelFor(package.badgeCode) == '推荐',
  );
  if (recommendedIndex <= 0) return packages;
  final recommended = packages[recommendedIndex];
  return <DeviceServicePackageOffer>[
    recommended,
    ...packages.where((package) => package.packageId != recommended.packageId),
  ];
}

String _formatVideoTime(Duration duration) {
  final seconds = duration.inSeconds;
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return '$minutes:${rest.toString().padLeft(2, '0')}';
}

class CameraAiUpgradePage extends ConsumerStatefulWidget {
  const CameraAiUpgradePage({
    required this.license,
    required this.deviceId,
    required this.deviceName,
    this.initialServiceId,
    super.key,
  });

  final String license;
  final String deviceId;
  final String deviceName;

  /// 默认选中的套餐 serviceId（1 = 全能 AI；2 = AI + 云回看）。
  final int? initialServiceId;

  @override
  ConsumerState<CameraAiUpgradePage> createState() =>
      _CameraAiUpgradePageState();
}

class _CameraAiUpgradePageState extends ConsumerState<CameraAiUpgradePage> {
  int _selectedIndex = 0;
  bool _agreementChecked = true;

  AiServiceControllerArgs get _args =>
      (license: widget.license, deviceId: widget.deviceId);

  /// 支付埋点：面板曝光与选渠道（全能 AI 属设备服务，业务流 `order_service`）。
  PaymentAnalytics get _paymentAnalytics => PaymentAnalytics(
    ref.read(analyticsClientProvider),
    businessFlowId: AnalyticsFlowId.orderService,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(aiServiceStateProvider(_args).notifier).load());
    });
    // `order_service.service_view`：全能 AI 落地页曝光（packageType=6）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(analyticsClientProvider)
          .track(
            AnalyticsEventKey.serviceView2,
            etype: AnalyticsEtype.page,
            pageId: AnalyticsPageId.orderAiUpgrade,
            params: <String, Object?>{
              'packageType': _aiPackageType,
              'entryPoint': 'device',
            },
          );
      // 漏斗第 1 段：底栏「档位 + 支付方式」支付面板曝光（一次页面生命周期只发一次）。
      _paymentAnalytics.funnelView(entry: 'ai_service');
    });
  }

  /// 点选档位卡：先记 `order_service.package_select`，再切换选中态。
  void _selectPackage(int index, DeviceServicePackageOffer package) {
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.packageSelect,
          etype: AnalyticsEtype.click,
          pageId: AnalyticsPageId.orderAiUpgrade,
          params: <String, Object?>{
            'packageId': package.packageId,
            'packageCode': package.packageCode,
            'packageType': package.packageType.value.toString(),
            'priceMinor': package.priceMinor,
            'deviceId': widget.deviceId,
          },
        );
    setState(() => _selectedIndex = index);
  }

  void _syncSelectedPackage(AiServiceState? previous, AiServiceState next) {
    if (next.packages.isEmpty) return;
    if (previous != null && identical(previous.packages, next.packages)) {
      return;
    }
    final packages = _orderedAiPackages(next.packages);
    final target = widget.initialServiceId;
    var index = 0;
    if (target != null) {
      final matched = packages.indexWhere(
        (package) => package.serviceId == target,
      );
      if (matched >= 0) index = matched;
    }
    setState(() => _selectedIndex = index);
  }

  DeviceServicePackageOffer? get _selectedPackage {
    final packages = _orderedAiPackages(
      ref.read(aiServiceStateProvider(_args)).packages,
    );
    if (packages.isEmpty) return null;
    return packages[_selectedIndex.clamp(0, packages.length - 1)];
  }

  /// 划线展示的「原价」（分）：服务端目录给了划线原价且确实高于售价时才展示；
  /// 否则不划线（法币口径没有会员折扣叠加，与毛球链路的划线逻辑不同）。
  int _originalPriceMinor(DeviceServicePackageOffer package) =>
      package.hasStrikethroughPrice ? package.originalPriceMinor : 0;

  /// 直接支付方式开通全能 AI：底栏点渠道 → 法币下单 → 拉起渠道 → 轮询权益生效。
  ///
  /// 支付渠道由底栏按钮决定；**不再弹「确认订单」浮层**——点支付就直接去拉渠道
  /// （用户口径 2026-10-12：中间那个确认订单弹窗不要，与会员中心 / 增购毛球同一口径）。
  /// 其余与改造前一致：不再有毛球余额预检与「购买毛球」引导，改为服务端按目录实时价
  /// 复核（价格不一致时不产生订单，提示按新目录重新确认）。
  Future<void> _activate(OrdersPaymentMethod method) async {
    final messages = ref.read(cameraMessagesProvider);
    final provider = aiServiceStateProvider(_args);
    final state = ref.read(provider);
    final package = _selectedPackage;
    // 点击兜底：按与按钮渲染同一条判定再拦一次（白名单 iOS 账号不走钱包渠道、
    // 其余账号不在 iOS 上走内购），避免出现「按钮没渲染却下得了单」的口径漏洞。
    final channels = resolveServicePaymentChannels(
      applePayEnabled: state.applePayEnabled,
      appleProductId: package?.appleProductId,
    );
    final paymentMessages = ref.read(paymentMessagesProvider);
    if (method == OrdersPaymentMethod.apple && !channels.showApple) {
      cameraAiToast(context, paymentMessages.planAppStoreUnsupported);
      return;
    }
    if (method != OrdersPaymentMethod.apple &&
        !channels.showWechat &&
        !channels.showAlipay) {
      cameraAiToast(context, paymentMessages.appStoreSubscriptionRequired);
      return;
    }
    if (package == null) {
      cameraAiToast(
        context,
        state.isLoading ? messages.packageLoadingHint : messages.noPackagesHint,
      );
      return;
    }
    if (!_agreementChecked) {
      cameraAiToast(context, messages.agreeAgreementHint);
      return;
    }
    if (state.submitting) return;
    // 漏斗第 2 段：用户选定渠道（尚未下单；渠道不可用 / 未勾选协议被拦下的不算）。
    _paymentAnalytics.funnelChannelSelected(method.name);
    final outcome = await ref
        .read(provider.notifier)
        .purchase(
          packageId: package.packageId,
          expectedPriceMinor: package.priceMinor,
          paymentMethod: method,
        );
    if (!mounted) return;
    switch (outcome) {
      case AiServicePurchasePlaced(:final result):
        await _payPlacedOrder(result, package, method);
      case AiServicePurchaseDeviceMismatch():
        cameraAiToast(context, messages.deviceNotSupportedHint, isError: true);
      case AiServicePurchasePlanMissing():
        cameraAiToast(context, messages.planCatalogUpdatedHint);
      case AiServicePurchasePriceChanged():
        cameraAiToast(context, messages.priceUpdatedHint);
      case AiServicePurchaseFailed(:final message):
        if (message.isNotEmpty) cameraAiToast(context, message, isError: true);
    }
  }

  /// 待支付订单的支付编排：交给三个落地页共用的执行器。
  Future<void> _payPlacedOrder(
    OrdersDevicePackagePurchaseResult result,
    DeviceServicePackageOffer package,
    OrdersPaymentMethod method,
  ) {
    return DeviceServicePaymentRunner(
      ref: ref,
      flow: ServicePurchaseFlow.deviceService,
      probeEntitlement: () async {
        await ref.read(aiServiceStateProvider(_args).notifier).refresh();
        return ref.read(aiServiceStateProvider(_args)).hasActiveAllRoundAi;
      },
      onPaid: _onPaid,
      onNotice: (message) => cameraAiToast(context, message),
    ).run(
      order: result,
      method: method,
      appleProductId: package.appleProductId,
    );
  }

  /// 权益已生效后的收尾：刷新设备套餐台账并进入全能 AI 服务页。
  Future<void> _onPaid() async {
    if (!mounted) return;
    unawaited(
      ref
          .read(deviceServicePackageStateProvider(widget.license).notifier)
          .refresh(),
    );
    cameraAiToast(
      context,
      ref.read(cameraMessagesProvider).activationSucceededHint,
    );
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => CameraAiServicePage(
          license: widget.license,
          deviceId: widget.deviceId,
          deviceName: widget.deviceName,
        ),
      ),
    );
  }

  void _copyDeviceId() {
    unawaited(Clipboard.setData(ClipboardData(text: widget.deviceId)));
    cameraAiToast(context, ref.read(cameraMessagesProvider).copiedHint);
  }

  /// 点「《全能 AI 报警服务协议》」：打开线上协议 H5（2026-11-28 用户口径）。
  ///
  /// 协议正文以线上 H5 为**唯一真源**（法务改版不必发版本），因此原先 App 内那份
  /// 协议弹窗（标题 + 4 条正文 + 「我已阅读并同意」）整体退役；H5 打不开时只提示一句，
  /// 不静默失败。
  void _openAgreement() {
    final messages = ref.read(cameraMessagesProvider);
    unawaited(
      openServiceAgreementH5(
        context,
        url: allRoundAiServiceAgreementUrl,
        title: messages.aiAgreementTitle,
        language: messages.language,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(cameraMessagesProvider);
    final provider = aiServiceStateProvider(_args);
    final state = ref.watch(provider);
    ref.listen(provider, _syncSelectedPackage);
    // 支付编排器的用户可见提示：渠道拉起失败/取消、内购失败、支付处理中、
    // 轮询收尾（已完成 / 已过期 / 确认超时）都只写进 `state.notice`，
    // 页面必须显式监听并弹出——否则这些结果会被静默吞掉（云回看页同样处理）。
    // token 单调递增，只在真正产生新提示时弹一次。
    ref.listen(
      servicePurchaseControllerProvider.select((state) => state.notice?.token),
      (previous, next) {
        if (next == null || next == previous) return;
        final message = ref
            .read(servicePurchaseControllerProvider)
            .notice
            ?.message;
        if (message == null || message.isEmpty) return;
        cameraAiToast(context, message);
      },
    );
    final package = _selectedPackage;
    return CameraAiPageScaffold(
      // 底部那条「设备包 + 支付渠道」是页面最底一行、带自己的近白面：底部安全区交给它
      // 补（条内那层 `SafeArea(top: false)` 因此在面内让出安全区，面一直铺到屏幕底），
      // 骨架不再吃底距——否则条下面漏一条极光底（2026-11-19 吸底条适配复核）。
      bodyOwnsBottomInset: true,
      child: Column(
        children: [
          CameraAiHeader(
            title: messages.upgradeAiServiceLabel,
            backLabel: messages.backLabel,
            onBack: () {
              // 埋点：支付进行中用户主动返回 ⇒ `abandoned{reason: user_exit}`；
              // 没有在飞的尝试时（submitting=false）自动 no-op。
              ref
                  .read(servicePurchaseControllerProvider.notifier)
                  .abandonUserExit();
              unawaited(Navigator.of(context).maybePop());
            },
          ),
          Expanded(child: _buildBody(state, messages)),
          _buildBottomBar(state, package, messages),
        ],
      ),
    );
  }

  Widget _buildBody(AiServiceState state, CameraMessageCatalog messages) {
    if (state.isLoading && state.packages.isEmpty) {
      return CameraAiLoading(copy: messages.packagesLoadingLabel);
    }
    if (state.hasError && state.packages.isEmpty) {
      return CameraAiErrorBlock(
        message: state.error ?? messages.packagesLoadFailedLabel,
        retryLabel: messages.reloadLabel,
        onRetry: () {
          unawaited(ref.read(aiServiceStateProvider(_args).notifier).load());
        },
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
      children: [
        _HeroIntro(messages: messages),
        const SizedBox(height: 22),
        _SectionTitle(title: messages.choosePlanLabel),
        const SizedBox(height: 10),
        _buildPackageList(state, messages),
        const SizedBox(height: 24),
        _SectionTitle(title: messages.whyNeededLabel),
        const SizedBox(height: 12),
        _FeatureList(messages: messages),
      ],
    );
  }

  Widget _buildPackageList(
    AiServiceState state,
    CameraMessageCatalog messages,
  ) {
    final packages = _orderedAiPackages(state.packages);
    if (packages.isEmpty) {
      return CameraAiCard(
        child: Center(
          child: Text(
            messages.noPackagesHint,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.body,
            ),
          ),
        ),
      );
    }
    return SizedBox(
      height: 170,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: packages.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final package = packages[index];
          return _PackageCard(
            package: package,
            selected: index == _selectedIndex,
            onTap: () => _selectPackage(index, package),
            messages: ref.watch(deviceMessagesProvider),
          );
        },
      ),
    );
  }

  Widget _buildBottomBar(
    AiServiceState state,
    DeviceServicePackageOffer? package,
    CameraMessageCatalog messages,
  ) {
    final ledgerActivated = ref
        .watch(deviceServicePackageStateProvider(widget.license))
        .hasAllRoundAi;
    // 渠道可见性（唯一判定，与云回看落地页同源）：Android 与其他平台固定微信 + 支付宝；
    // iOS 白名单账号只走 App Store 订阅（档位已上架才出按钮，未上架时不出渠道并给提示）。
    // 还没有可选档位（目录加载中 / 无档位）时传 null：不当作「未上架」。
    final channels = resolveServicePaymentChannels(
      applePayEnabled: state.applePayEnabled,
      appleProductId: package?.appleProductId,
    );
    final emptyHint = channels.appleUnavailableHintNeeded
        ? ref.watch(paymentMessagesProvider).planAppStoreUnsupported
        : null;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
      decoration: const BoxDecoration(
        color: Color(0xF2FFFFFF),
        border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DevicePackageCard(
              name: widget.deviceName,
              deviceId: widget.deviceId,
              activated: ledgerActivated || state.hasActiveAllRoundAi,
              onCopy: _copyDeviceId,
              messages: messages,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (package == null)
                        Text(
                          state.isLoading
                              ? messages.loadingDotsLabel
                              : messages.noPlanLabel,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.bodyLarge,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        )
                      else
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: formatProfilePriceMinor(
                                  package.priceMinor,
                                ),
                                style: const TextStyle(
                                  color: PetColors.text,
                                  fontFamily: PetFonts.latin,
                                  fontFamilyFallback: <String>['Noto Sans SC'],
                                  fontSize: PetTextSize.pageTitle,
                                  fontWeight: PetTextWeight.heavy,
                                ),
                              ),
                              if (_originalPriceMinor(package) > 0)
                                TextSpan(
                                  text: messages.originalPriceText(
                                    formatProfilePriceMinor(
                                      _originalPriceMinor(package),
                                    ),
                                  ),
                                  style: const TextStyle(
                                    color: PetColors.textTertiary,
                                    fontFamily: PetFonts.latin,
                                    fontFamilyFallback: <String>[
                                      'Noto Sans SC',
                                    ],
                                    fontSize: PetTextSize.micro,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 2),
                      // 法币化后不再展示毛球余额；这一行改为服务端目录下发的
                      // 副标题（如「全能 AI 权益 · 有效 30 天」），不本地拼接文案。
                      Text(
                        package?.description ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: PetColors.textTertiary,
                          fontSize: PetTextSize.micro,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // 底栏直接展示支付方式：点哪个渠道就用哪个渠道下单（确认订单弹窗
                // 内不再二次选渠道），与「增购毛球」页脚一致。
                Expanded(
                  flex: 3,
                  child: DeviceServicePaymentButtons(
                    onWechat: () =>
                        unawaited(_activate(OrdersPaymentMethod.wechat)),
                    onAlipay: () =>
                        unawaited(_activate(OrdersPaymentMethod.alipay)),
                    onApple: channels.showApple
                        ? () => unawaited(_activate(OrdersPaymentMethod.apple))
                        : null,
                    // 只把被点的那一枚渠道置灰（用户口径 2026-11-02）：不再用全局
                    // `submitting` 同时禁用三枚，避免「点微信、支付宝也跟着变灰」。
                    pendingMethod: state.pendingMethod,
                    showWechat: channels.showWechat,
                    showAlipay: channels.showAlipay,
                    emptyHint: emptyHint,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                DeviceTapTarget(
                  onTap: () =>
                      setState(() => _agreementChecked = !_agreementChecked),
                  semanticLabel: _agreementChecked
                      ? messages.agreementCheckedSemantic
                      : messages.agreementUncheckedSemantic,
                  borderRadius: 10,
                  child: ComicIcon(
                    _agreementChecked
                        ? LucideIcons.circleCheck
                        : LucideIcons.circle,
                    size: 20,
                    color: _agreementChecked
                        ? const Color(0xFF1978E4)
                        : const Color(0xFFC4B8B0),
                  ),
                ),
                const SizedBox(width: 6),
                // 协议名做成**行内链接**（2026-11-28 用户口径）：只有《全能 AI 报警服务
                // 协议》这一小段是珊瑚色下划线链接、点了打开线上 H5，行内其余部分是普通
                // 说明文字（原先整行都是链接、点了弹 App 内协议弹窗，该弹窗已退役）。
                Expanded(
                  child: AgreementLinkText(
                    text: messages.payAgreementNotice,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.micro,
                    ),
                    linkStyle: const TextStyle(
                      color: Color(0xFF1978E4),
                      fontSize: PetTextSize.micro,
                      fontWeight: PetTextWeight.bold,
                      decoration: TextDecoration.underline,
                      decorationColor: Color(0xFF1978E4),
                    ),
                    linkText: messages.aiAgreementLinkText,
                    onLinkTap: _openAgreement,
                    textScaler: deviceTextScaler,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroIntro extends StatelessWidget {
  const _HeroIntro({required this.messages});

  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF2F8FF), Color(0xFFF6FAFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBDDAFC)),
      ),
      child: Column(
        children: [
          Text(
            messages.focusIntroTitle,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF1F2937),
              fontSize: PetTextSize.pageTitle,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            messages.heroSubtitle,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.body,
              height: PetTextHeight.body,
            ),
          ),
          const SizedBox(height: 16),
          _AiPromoVideoPlayer(messages: messages),
        ],
      ),
    );
  }
}

/// 全能 AI 宣传视频播放器（网络 mp4，自动循环播放）。
///
/// 播放/暂停、静音、进度与控件显隐均为本地瞬时 UI 状态，不进 Riverpod；
/// 交互对齐工程云回看播放器：播放中显示控件 2.5s 后自动隐藏，暂停时常驻。
class _AiPromoVideoPlayer extends StatefulWidget {
  const _AiPromoVideoPlayer({required this.messages});

  final CameraMessageCatalog messages;

  @override
  State<_AiPromoVideoPlayer> createState() => _AiPromoVideoPlayerState();
}

class _AiPromoVideoPlayerState extends State<_AiPromoVideoPlayer> {
  VideoPlayerController? _controller;
  bool _initializing = false;
  bool _loadFailed = false;
  bool _controlsVisible = true;
  Timer? _controlsTimer;

  static const _controlsAutoHideDelay = Duration(milliseconds: 2500);

  @override
  void initState() {
    super.initState();
    unawaited(_initPlayer());
  }

  @override
  void dispose() {
    _controlsTimer?.cancel();
    unawaited(_controller?.dispose());
    super.dispose();
  }

  Future<void> _initPlayer() async {
    _controlsTimer?.cancel();
    final old = _controller;
    _controller = null;
    old?.dispose();
    if (!mounted) return;
    setState(() {
      _initializing = true;
      _loadFailed = false;
      _controlsVisible = true;
    });
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(_aiPromoVideoFallbackUrl),
    );
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted || _controller != controller) {
        controller.dispose();
        return;
      }
      await controller.setLooping(true);
      await controller.play();
      setState(() {
        _initializing = false;
        _loadFailed = false;
      });
      _restartAutoHideTimer();
    } catch (_) {
      if (!mounted || _controller != controller) {
        controller.dispose();
        return;
      }
      setState(() {
        _initializing = false;
        _loadFailed = true;
      });
    }
  }

  void _retry() {
    unawaited(_initPlayer());
  }

  void _handleTap() {
    if (_loadFailed) {
      _retry();
      return;
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (_controlsVisible) {
      _controlsTimer?.cancel();
      setState(() => _controlsVisible = false);
    } else {
      _showControls();
    }
  }

  void _showControls() {
    _controlsTimer?.cancel();
    setState(() => _controlsVisible = true);
    _restartAutoHideTimer();
  }

  void _restartAutoHideTimer() {
    _controlsTimer?.cancel();
    final controller = _controller;
    if (!(controller?.value.isPlaying ?? false)) return;
    _controlsTimer = Timer(_controlsAutoHideDelay, () {
      if (!mounted) return;
      setState(() => _controlsVisible = false);
    });
  }

  Future<void> _togglePlay() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      _controlsTimer?.cancel();
      await controller.pause();
    } else {
      await controller.play();
      _restartAutoHideTimer();
    }
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _toggleMute() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    await controller.setVolume(controller.value.volume == 0 ? 1 : 0);
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _seek(double fraction) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final duration = controller.value.duration;
    await controller.seekTo(
      Duration(
        milliseconds: (duration.inMilliseconds * fraction.clamp(0.0, 1.0))
            .round(),
      ),
    );
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return ClipRRect(
      key: const ValueKey('ai-promo-video-player'),
      borderRadius: BorderRadius.circular(12),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: ColoredBox(
          color: const Color(0xFF000000),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (ready)
                FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: controller.value.size.width,
                    height: controller.value.size.height,
                    child: VideoPlayer(controller),
                  ),
                ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, 0.55, 1],
                    colors: [
                      Color(0x0A000000),
                      Color(0x00000000),
                      Color(0x99000000),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _handleTap,
                ),
              ),
              if (_initializing)
                const Center(
                  child: SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: PetColors.onCoral,
                    ),
                  ),
                ),
              if (_loadFailed) Center(child: _buildRetryBadge()),
              if (ready)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    ignoring: !_controlsVisible,
                    child: ExcludeSemantics(
                      excluding: !_controlsVisible,
                      child: AnimatedOpacity(
                        key: const ValueKey('ai-promo-video-controls'),
                        opacity: _controlsVisible ? 1 : 0,
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 200),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                          child: _buildControls(controller),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRetryBadge() {
    final messages = widget.messages;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0x85000000),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x8CFFFFFF)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            messages.videoLoadFailedLabel,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.onCoral,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            messages.tapToRetryLabel,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xE6FFFFFF),
              fontSize: PetTextSize.micro,
              height: PetTextHeight.body,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControls(VideoPlayerController controller) {
    final messages = widget.messages;
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final duration = value.duration;
        final fraction = duration == Duration.zero
            ? 0.0
            : (value.position.inMilliseconds / duration.inMilliseconds).clamp(
                0.0,
                1.0,
              );
        final muted = value.volume == 0;
        return Row(
          children: [
            _VideoControlButton(
              key: const ValueKey('ai-promo-video-play'),
              semanticLabel: value.isPlaying
                  ? messages.pauseLabel
                  : messages.playLabel,
              icon: value.isPlaying ? LucideIcons.pause : LucideIcons.play,
              onTap: _togglePlay,
            ),
            const SizedBox(width: 2),
            Text(
              '${_formatVideoTime(value.position)} / '
              '${_formatVideoTime(duration)}',
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.onCoral,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.medium,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: _buildProgressBar(fraction)),
            const SizedBox(width: 4),
            _VideoControlButton(
              key: const ValueKey('ai-promo-video-volume'),
              semanticLabel: muted ? messages.unmuteLabel : messages.muteLabel,
              icon: muted ? LucideIcons.volumeX : LucideIcons.volume2,
              onTap: _toggleMute,
            ),
          ],
        );
      },
    );
  }

  Widget _buildProgressBar(double fraction) {
    return Semantics(
      slider: true,
      label: widget.messages.playbackProgressSemantic,
      value: '${(fraction * 100).round()}%',
      child: SizedBox(
        key: const ValueKey('ai-promo-video-progress'),
        height: 44,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) =>
                  _seek((details.localPosition.dx / width).clamp(0.0, 1.0)),
              onHorizontalDragUpdate: (details) =>
                  _seek((details.localPosition.dx / width).clamp(0.0, 1.0)),
              child: Center(
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(
                      height: 3,
                      decoration: BoxDecoration(
                        color: const Color(0x5CFFFFFF),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: fraction,
                      child: Container(
                        height: 3,
                        decoration: BoxDecoration(
                          color: PetColors.surface,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    Positioned(
                      left: (width * fraction - 5).clamp(0.0, width - 10),
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: PetColors.surface,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 播放器控制栏图标按钮：固定 44×44 触控区，可见图标不被默认最小尺寸撑开。
class _VideoControlButton extends StatelessWidget {
  const _VideoControlButton({
    super.key,
    required this.semanticLabel,
    required this.icon,
    required this.onTap,
  });

  final String semanticLabel;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: 44,
          child: ComicIcon(icon, size: 22, color: PetColors.onCoral),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      textScaler: deviceTextScaler,
      style: const TextStyle(
        color: PetColors.text,
        fontSize: PetTextSize.section,
        fontWeight: PetTextWeight.heavy,
      ),
    );
  }
}

class _PackageCard extends StatelessWidget {
  const _PackageCard({
    required this.package,
    required this.selected,
    required this.onTap,
    required this.messages,
  });

  final DeviceServicePackageOffer package;
  final bool selected;
  final VoidCallback onTap;

  /// 角标文案语言（角标由服务端机器码本地化，缺省中文）。
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: package.name,
      borderRadius: 16,
      color: selected ? PetOptionSelectStyle.face : const Color(0xFFFFFFFF),
      pressedColor: PetColors.peach,
      border: selected
          ? PetOptionSelectStyle.border
          : Border.all(color: const Color(0xFFE5E7EB)),
      child: SizedBox(
        width: 148,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    package.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF1F2937),
                      fontSize: PetTextSize.label,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: formatProfilePriceMinor(package.priceMinor),
                          style: const TextStyle(
                            color: PetColors.text,
                            fontFamily: PetFonts.latin,
                            fontFamilyFallback: <String>['Noto Sans SC'],
                            fontSize: PetTextSize.page,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    // 时长文案改为服务端目录下发的描述（如「全能 AI 权益 ·
                    // 有效 30 天」），不再本地由周期枚举拼「1 个月」。
                    package.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.caption,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            if (cloudBadgeLabelFor(package.badgeCode, messages).isNotEmpty)
              Positioned(
                left: 0,
                top: -6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF5DA4F5), Color(0xFFF59E0B)],
                    ),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(12),
                      bottomRight: Radius.circular(12),
                    ),
                  ),
                  child: Text(
                    cloudBadgeLabelFor(package.badgeCode, messages),
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.onCoral,
                      fontSize: PetTextSize.micro,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FeatureList extends StatelessWidget {
  const _FeatureList({required this.messages});

  final CameraMessageCatalog messages;

  static const _icons = <IconData>[
    LucideIcons.eye,
    LucideIcons.sparkles,
    LucideIcons.search,
    LucideIcons.slidersHorizontal,
  ];

  @override
  Widget build(BuildContext context) {
    final features = messages.aiFeatureItems;
    return Column(
      children: [
        for (var index = 0; index < features.length; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: CameraAiCard(
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F8FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ComicIcon(
                      _icons[index],
                      color: const Color(0xFF1978E4),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          features[index].title,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.body,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          features[index].subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetColors.textSecondary,
                            fontSize: PetTextSize.caption,
                            height: PetTextHeight.title,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _DevicePackageCard extends StatelessWidget {
  const _DevicePackageCard({
    required this.name,
    required this.deviceId,
    required this.activated,
    required this.onCopy,
    required this.messages,
  });

  final String name;
  final String deviceId;
  final bool activated;
  final VoidCallback onCopy;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return CameraAiCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      radius: 14,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? messages.unnamedDeviceLabel : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.label,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onCopy,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          messages.deviceIdLabel(deviceId),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetColors.textTertiary,
                            fontSize: PetTextSize.micro,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const ComicIcon(
                        LucideIcons.copy,
                        size: 12,
                        color: Color(0xFF6B7280),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: activated
                  ? const Color(0xFFDCFCE7)
                  : const Color(0xFFF2F8FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              activated ? messages.activatedLabel : messages.notActivatedLabel,
              textScaler: deviceTextScaler,
              style: TextStyle(
                color: activated
                    ? const Color(0xFF15803D)
                    : const Color(0xFF1978E4),
                fontSize: PetTextSize.micro,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
