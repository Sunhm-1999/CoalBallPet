// 智能喂食 · 服务介绍 / 开通页（营销页）。
//
// 2026-11-16 用户口径：
//   * 智能喂食只作用于**计划喂食**，主入口放在「喂食计划」页；
//   * 详情页未开通时不再挂大卡，开通后的状态在详情页 / 喂食记录里展示；
//   * 营销页首期只卖标准档位，重点是把「怎么工作、为什么值得」讲得好看、简洁。
//
// 数据与支付完全复用现有链路：档位来自设备套餐目录 `packageType=9`，下单走
// `SmartFeedingPurchaseControllerNotifier`，渠道拉起 / 轮询 / 收尾交给
// `DeviceServicePaymentRunner`（与云回看 / 全能 AI 同一套法币流程）。

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_messages.dart';
import '../orders/device_service_package_models.dart';
import '../orders/orders_models.dart';
import '../payments/device_service_payment_runner.dart';
import '../payments/service_agreement_link.dart';
import '../payments/service_payment_channels.dart';
import '../payments/service_purchase_controller_notifier.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_toast.dart';
import '../widgets/payment_service_agreement_row.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_aurora_scaffold.dart';
import '../widgets/pet_pressable.dart';
import 'devices_common.dart';
import 'devices_message_detail_widgets.dart';
import 'devices_smart_feeding_controller_notifier.dart';
import 'devices_smart_feeding_purchase_controller_notifier.dart';
import 'devices_smart_feeding_purchase_sheet.dart';

import '../theme/pet_typography.dart';

/// 打开「智能喂食」服务介绍 / 开通页。
Future<void> openSmartFeedingServicePage(
  BuildContext context, {
  required String license,
  required String deviceId,
  required String deviceName,
  required bool canPurchase,
}) {
  return Navigator.of(context).push(
    petSlideRoute<void>(
      pageBuilder: (_) => SmartFeedingServicePage(
        license: license,
        deviceId: deviceId,
        deviceName: deviceName,
        canPurchase: canPurchase,
      ),
    ),
  );
}

class SmartFeedingServicePage extends ConsumerStatefulWidget {
  const SmartFeedingServicePage({
    super.key,
    required this.license,
    required this.deviceId,
    required this.deviceName,
    required this.canPurchase,
  });

  /// 设备物理标识（不是 deviceId）；开通成功后刷新智能喂食状态用。
  final String license;

  /// 设备业务 ID（目录与下单按它校验设备归属 / 能力）。
  final String deviceId;

  /// 展示用设备名（「为『XX』开通」）。
  final String deviceName;

  /// 是否设备主人：分享成员只能查看介绍，不能购买。
  final bool canPurchase;

  @override
  ConsumerState<SmartFeedingServicePage> createState() =>
      _SmartFeedingServicePageState();
}

class _SmartFeedingServicePageState
    extends ConsumerState<SmartFeedingServicePage> {
  /// 底栏协议勾选态：**默认不勾**（勾选才有意义，未勾选不放行下单）。
  ///
  /// 纯本地瞬时 UI 状态，与专属形象解锁底栏同一口径：只在本次打开
  /// 落地页期间有效，退出重进回到未勾选。
  bool _agreementAgreed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(smartFeedingPurchaseStateProvider(widget.deviceId).notifier)
            .load(),
      );
    });
  }

  void _toast(String message, {bool isError = false}) {
    if (message.isEmpty) return;
    showFurballToast(
      context,
      message: message,
      variant: isError ? FurballToastVariant.error : FurballToastVariant.normal,
    );
  }

  /// 当前账号 + 所选档位的渠道可见性（与云回看 / 全能 AI 页同一判定）。
  ServicePaymentChannels _channels(
    SmartFeedingPurchaseState state,
    DeviceServicePackageOffer? offer,
  ) {
    return resolveServicePaymentChannels(
      applePayEnabled: state.applePayEnabled,
      // 目录还没加载出档位时传 null：那是「还没有档位」，不是「未上架」。
      appleProductId: state.offers.isEmpty ? null : offer?.appleProductId,
    );
  }

  Future<void> _purchase(
    OrdersPaymentMethod method,
    DeviceServicePackageOffer offer,
  ) async {
    final messages = ref.read(deviceMessagesProvider);
    final paymentMessages = ref.read(paymentMessagesProvider);
    final state = ref.read(smartFeedingPurchaseStateProvider(widget.deviceId));
    final channels = _channels(state, offer);
    // 点击兜底：按与按钮渲染同一条判定再拦一次，避免「按钮没渲染却下得了单」。
    if (method == OrdersPaymentMethod.apple && !channels.showApple) {
      _toast(paymentMessages.planAppStoreUnsupported);
      return;
    }
    if (method != OrdersPaymentMethod.apple &&
        !channels.showWechat &&
        !channels.showAlipay) {
      _toast(paymentMessages.appStoreSubscriptionRequired);
      return;
    }
    if (state.submitting) return;
    final outcome = await ref
        .read(smartFeedingPurchaseStateProvider(widget.deviceId).notifier)
        .purchase(method);
    if (!mounted) return;
    switch (outcome) {
      case SmartFeedingPurchasePlaced(:final result):
        await _payPlacedOrder(result, offer, method);
      case SmartFeedingPurchaseDeviceMismatch():
        _toast(messages.smartFeedingPurchaseDeviceMismatch, isError: true);
      case SmartFeedingPurchasePlanMissing():
        _toast(messages.smartFeedingPurchasePlanMissing);
      case SmartFeedingPurchasePriceChanged():
        _toast(messages.smartFeedingPurchasePriceChanged);
      case SmartFeedingPurchaseFailed(:final message):
        _toast(message, isError: true);
    }
  }

  /// 待支付订单的支付编排：交给三个服务落地页共用的执行器。
  Future<void> _payPlacedOrder(
    OrdersDevicePackagePurchaseResult result,
    DeviceServicePackageOffer offer,
    OrdersPaymentMethod method,
  ) {
    final provider = smartFeedingStateProvider(widget.license);
    return DeviceServicePaymentRunner(
      ref: ref,
      flow: ServicePurchaseFlow.deviceService,
      // 智能喂食是「未开通 ⇒ 付款后才生效」，探测函数在付款前恒为 false，
      // 因此可以安全地把它当作这一笔的成功信号。
      probeEntitlement: () async {
        if (!mounted) return false;
        await ref.read(provider.notifier).refresh();
        if (!mounted) return false;
        return ref.read(provider).status?.entitled ?? false;
      },
      onPaid: _onPaid,
      onNotice: (message) {
        if (!mounted) return;
        _toast(message);
      },
    ).run(order: result, method: method, appleProductId: offer.appleProductId);
  }

  /// 权益生效后的收尾：刷新智能喂食状态、关页面、提示「设备联网后自动生效」。
  ///
  /// 页面下面就是「喂食计划」页：回到原页面后顶部卡片会直接变成已开通状态。
  Future<void> _onPaid() async {
    if (!mounted) return;
    final messages = ref.read(deviceMessagesProvider);
    await ref
        .read(smartFeedingStateProvider(widget.license).notifier)
        .refresh();
    if (!mounted) return;
    _toast(messages.smartFeedingPurchaseSuccess);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final provider = smartFeedingPurchaseStateProvider(widget.deviceId);
    final state = ref.watch(provider);
    final messages = ref.watch(deviceMessagesProvider);
    // 支付编排器的用户可见提示（渠道拉起失败 / 支付处理中 / 确认超时）只写进
    // `notice`，页面必须显式监听并弹出，否则会被静默吞掉。
    ref.listen(
      servicePurchaseControllerProvider.select((value) => value.notice?.token),
      (previous, next) {
        if (next == null || next == previous) return;
        final message = ref
            .read(servicePurchaseControllerProvider)
            .notice
            ?.message;
        if (message == null || message.isEmpty) return;
        _toast(message);
      },
    );
    return PopScope(
      // 支付在飞时不允许离开：页面一关，编排器手里的 ref 就失效了。
      canPop: !state.submitting,
      child: PetAuroraScaffold(
        appBar: AppBar(
          // 2026-11-17 用户口径（逐字）：「所有的标题和顶部的间距应该是一样的」
          // ——本页此前用 `AppBar` 默认的 56dp 工具栏高，标题中心比设备族 / 喂食计划 /
          // 消息等二级页的 76dp 页头高 10dp。这里补上统一页头高，标题回到与其它页
          // 同一条中线；左右留白同时补上横屏安全区（与 `DeviceSettingsAppBar` 同源）。
          toolbarHeight: PetSizes.pageHeaderHeight,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          automaticallyImplyLeading: false,
          centerTitle: true,
          leadingWidth: 60 + MediaQuery.paddingOf(context).left,
          leading: Padding(
            padding: EdgeInsets.only(
              left: PetSpacing.s3 + MediaQuery.paddingOf(context).left,
            ),
            child: Center(
              child: DeviceMessageBackButton(
                onTap: () => Navigator.of(context).maybePop(),
                semanticLabel: messages.smartFeedingServiceBackLabel,
              ),
            ),
          ),
          actions: const [SizedBox(width: 60)],
          title: Text(
            messages.smartFeedingServiceTitle,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.pageTitle,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
        body: ListView(
          key: const ValueKey('smart-feeding-service-scroll'),
          padding: const EdgeInsets.fromLTRB(
            PetSpacing.s4,
            PetSpacing.s3,
            PetSpacing.s4,
            PetSpacing.s6,
          ),
          children: [
            _ServiceHeroCard(
              deviceLabel: widget.canPurchase
                  ? messages.smartFeedingServiceDevice(widget.deviceName)
                  : messages.smartFeedingServiceDeviceView(widget.deviceName),
              brand: messages.smartFeedingServiceHeroKicker,
              title: messages.smartFeedingServiceHeroTitle,
              subtitle: messages.smartFeedingServiceHeroSubtitle,
            ),
            const SizedBox(height: PetSpacing.s4),
            // 图文讲清楚「它怎么判断」：碗里有粮 → 这顿不投喂；碗吃空了 → 照常投喂。
            _BowlDecisionCard(messages: messages),
            const SizedBox(height: PetSpacing.s4),
            // 两条好处只留标题 + 3D 图标：每条标题本身已是完整一句，不再配解释行
            //（2026-11-17「落地页里有很多废话，先去掉」；同日再按「一袋量最多能吃几天
            // 好像没有」撤掉省粮那条）。
            _BenefitShowcaseCard(
              title: messages.smartFeedingBenefitsTitle,
              benefits: [
                (
                  image: PetAssets.deviceFeedBowlIcon,
                  title: messages.smartFeedingBenefit1,
                  background: PetColors.peach,
                ),
                (
                  image: PetAssets.deviceFeedRecordIcon,
                  title: messages.smartFeedingBenefit2,
                  background: PetColors.successSoft,
                ),
              ],
            ),
            const SizedBox(height: PetSpacing.s4),
            _FaqCard(
              title: messages.smartFeedingFaqTitle,
              entries: [
                (messages.smartFeedingFaqQ1, messages.smartFeedingFaqA1),
                (messages.smartFeedingFaqQ2, messages.smartFeedingFaqA2),
              ],
            ),
          ],
        ),
        bottomNavigationBar: widget.canPurchase
            ? _buildBuyBar(state, messages)
            : _buildOwnerOnlyBar(messages),
      ),
    );
  }

  /// 点协议名：在 App 内打开线上《智能喂食服务协议》（与云回看 / 全能 AI 同一套 H5 页）。
  ///
  /// 点链接**不切换勾选**（与云回看 / 全能 AI 一致）：勾选仍要用户自己点。
  void _openAgreement() {
    final messages = ref.read(deviceMessagesProvider);
    unawaited(
      openServiceAgreementH5(
        context,
        url: smartFeedingServiceAgreementUrl,
        title: messages.smartFeedingAgreementTitle,
        language: messages.language,
      ),
    );
  }

  /// 底栏「立即购买」：**不展示价格**（2026-11-17 用户口径）。
  ///
  /// 点它才弹出「选择套餐 → 支付方式 → 立即支付」浮层；价格只在浮层里、且只跟随
  /// 当前选中的套餐出现。浮层只把选中的渠道交回来，下单 / 拉起 / 轮询仍走本页
  /// 既有的 [_purchase] → `DeviceServicePaymentRunner`。
  ///
  /// **协议门禁**（2026-11-17 用户口径：「立即购买的按钮下面，应该是一个协议的勾选」）：
  /// 未勾选协议时只提示、**不弹浮层、不下单**；拦截实现只有
  /// `requireServiceAgreement` 这一份，不在这里另写一遍。
  Future<void> _openPurchaseSheet() async {
    final provider = smartFeedingPurchaseStateProvider(widget.deviceId);
    if (ref.read(provider).submitting) return;
    final messages = ref.read(deviceMessagesProvider);
    if (!requireServiceAgreement(
      context,
      agreed: _agreementAgreed,
      hint: messages.smartFeedingAgreementRequiredHint,
    )) {
      return;
    }
    final method = await showSmartFeedingPurchaseSheet(
      context,
      deviceId: widget.deviceId,
      deviceName: widget.deviceName,
    );
    if (!mounted) return;
    if (method == null) {
      // 埋点：购买浮层被用户关闭（未选渠道即退出）⇒ `abandoned{panel_close}`。
      ref.read(servicePurchaseControllerProvider.notifier).abandonPanelClosed();
      return;
    }
    // 浮层停留期间目录可能被刷新（价格变更 / 档位下架）：以回来时的档位为准。
    final offer = ref.read(provider).selectedOffer;
    if (offer == null) {
      _toast(ref.read(deviceMessagesProvider).smartFeedingPurchaseEmpty);
      return;
    }
    await _purchase(method, offer);
  }

  Widget _buildBuyBar(
    SmartFeedingPurchaseState state,
    DeviceMessageCatalog messages,
  ) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: PetColors.surface,
        border: Border(top: BorderSide(color: PetColors.surfaceBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            PetSpacing.s4,
            PetSpacing.s3,
            PetSpacing.s4,
            PetSpacing.s2,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                height: PetSizes.controlLarge,
                child: PetPrimaryActionButton(
                  key: const ValueKey('smart-feeding-service-buy-now'),
                  label: messages.smartFeedingBuyNowAction,
                  onTap: state.submitting
                      ? null
                      : () => unawaited(_openPurchaseSheet()),
                  loading: state.submitting,
                  loadingLabel: messages.smartFeedingPurchasePaying,
                  height: PetSizes.controlLarge,
                  fontSize: PetTextSize.button,
                  feedback: PetPressFeedback.none,
                ),
              ),
              const SizedBox(height: PetSpacing.s1),
              // 「立即购买」下面首先是协议勾选（2026-11-17 用户口径）：
              // 方框 + 「我已阅读并同意《智能喂食服务协议》」，协议名可点开线上 H5；
              // 整行 44dp 触控高度，未勾选时点「立即购买」只提示、不放行。
              PaymentServiceAgreementRow(
                rowKey: const ValueKey('smart-feeding-service-agreement'),
                agreed: _agreementAgreed,
                label: messages.smartFeedingAgreementNotice,
                linkText: messages.smartFeedingAgreementLinkText,
                onLinkTap: _openAgreement,
                semanticLabel: _agreementAgreed
                    ? messages.smartFeedingAgreementCheckedSemantic
                    : messages.smartFeedingAgreementUncheckedSemantic,
                onTap: () =>
                    setState(() => _agreementAgreed = !_agreementAgreed),
              ),
              // 2026-11-17 用户口径（逐字）：「智能喂食页面的落地页的底部，开通后联网
              // 自动生效这个小字不要啊」——协议勾选下面那行灰色小字整条下线。
              // 底栏因此只剩「立即购买 + 协议勾选」两行，按钮与协议之间也不再插一段
              // 说明文字（`smartFeedingServicePayHint` 文案表条目保留：购买浮层的
              // 套餐名兜底仍引用它，见 `devices_smart_feeding_purchase_sheet.dart`）。
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOwnerOnlyBar(DeviceMessageCatalog messages) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: PetColors.surface,
        border: Border(top: BorderSide(color: PetColors.surfaceBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: PetSpacing.s5,
            vertical: PetSpacing.s3,
          ),
          child: Text(
            messages.smartFeedingServiceOwnerNote,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
            ),
          ),
        ),
      ),
    );
  }
}

class _ServiceHeroCard extends StatelessWidget {
  const _ServiceHeroCard({
    required this.deviceLabel,
    required this.brand,
    required this.title,
    required this.subtitle,
  });

  final String deviceLabel;
  final String brand;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: PetColors.surface,
        border: Border.all(color: PetColors.surfaceBorder),
        borderRadius: BorderRadius.circular(PetRadius.cardLarge),
        boxShadow: PetShadows.deviceCardShell,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 透明底喂食器产品图 + 浅色渐变舞台，保持 2.0 比例。
          const AspectRatio(
            aspectRatio: 2.0,
            child: DeviceProductBackdrop(
              asset: deviceFeederProductAsset,
              tintColors: [
                Color(0xFFFFF7ED),
                Color(0xFFFFFFFF),
                Color(0xFFF3EEE6),
              ],
              tintStops: [0, 0.54, 1],
              imageAlignment: Alignment.center,
              imageWidthFactor: 0.55,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              PetSpacing.s4,
              PetSpacing.s4,
              PetSpacing.s4,
              PetSpacing.s5,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  brand,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.coralDeep,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: PetSpacing.s1),
                Text(
                  title,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.page,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: PetSpacing.s2),
                Text(
                  subtitle,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.body,
                  ),
                ),
                const SizedBox(height: PetSpacing.s3),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PetSpacing.s3,
                    vertical: PetSpacing.s1,
                  ),
                  decoration: BoxDecoration(
                    color: PetColors.surface,
                    border: Border.all(color: PetColors.surfaceBorder),
                    borderRadius: BorderRadius.circular(PetRadius.round),
                  ),
                  child: Text(
                    deviceLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.coralDeep,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 白卡分区（标题 + 内容）。
class _ServiceSectionCard extends StatelessWidget {
  const _ServiceSectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: PetColors.surface,
        border: Border.all(color: PetColors.surfaceBorder),
        borderRadius: BorderRadius.circular(PetRadius.card),
        boxShadow: PetShadows.deviceCardShell,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.bodyLarge,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: PetSpacing.s3),
          ...children,
        ],
      ),
    );
  }
}

/// 「它怎么判断」的图文卡：碗里有粮 → 这顿不投喂；碗吃空了 → 照常投喂。
///
/// 卡片里只有一句引子（先拍一张碗里的照片）+ 两张判断卡。原来底部那条
/// 「看不清、镜头被挡、网断了都照常出粮」的安全说明已删除：同一句话现在写在主文案里
/// （[DeviceMessageCatalog.smartFeedingServiceHeroSubtitle]），这里不再重复。
class _BowlDecisionCard extends StatelessWidget {
  const _BowlDecisionCard({required this.messages});

  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return _ServiceSectionCard(
      title: messages.smartFeedingHowItWorksTitle,
      children: [
        Text(
          messages.smartFeedingStep1Detail,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: PetColors.textSecondary,
            fontSize: PetTextSize.caption,
            height: PetTextHeight.body,
          ),
        ),
        const SizedBox(height: PetSpacing.s3),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _DecisionTile(
                  image: PetAssets.deviceFeedBowlIcon,
                  badge: messages.smartFeedingDecisionFullBadge,
                  title: messages.smartFeedingDecisionFullTitle,
                  detail: messages.smartFeedingDecisionFullDetail,
                  background: PetColors.peach,
                  badgeForeground: PetColors.coralDeep,
                ),
              ),
              const SizedBox(width: PetSpacing.s2),
              Expanded(
                child: _DecisionTile(
                  image: PetAssets.feederDeviceEntryIcon,
                  badge: messages.smartFeedingDecisionEmptyBadge,
                  title: messages.smartFeedingDecisionEmptyTitle,
                  detail: messages.smartFeedingDecisionEmptyDetail,
                  background: PetColors.successSoft,
                  badgeForeground: PetColors.success,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DecisionTile extends StatelessWidget {
  const _DecisionTile({
    required this.image,
    required this.badge,
    required this.title,
    required this.detail,
    required this.background,
    required this.badgeForeground,
  });

  final String image;
  final String badge;
  final String title;
  final String detail;
  final Color background;
  final Color badgeForeground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(PetSpacing.s3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(PetRadius.control),
      ),
      child: Column(
        children: [
          SizedBox.square(
            dimension: 76,
            child: Image.asset(
              image,
              fit: BoxFit.contain,
              cacheWidth: 256,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(height: PetSpacing.s2),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: PetSpacing.s2,
              vertical: 1,
            ),
            decoration: BoxDecoration(
              color: PetColors.surface,
              border: Border.all(color: PetColors.surfaceBorder),
              borderRadius: BorderRadius.circular(PetRadius.round),
            ),
            child: Text(
              badge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: deviceTextScaler,
              style: TextStyle(
                color: badgeForeground,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
          const SizedBox(height: PetSpacing.s1),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.label,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            detail,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.title,
            ),
          ),
        ],
      ),
    );
  }
}

/// 两条好处：3D 图标 + 一句标题（不再有解释行）。
class _BenefitShowcaseCard extends StatelessWidget {
  const _BenefitShowcaseCard({required this.title, required this.benefits});

  final String title;
  final List<({String image, String title, Color background})> benefits;

  @override
  Widget build(BuildContext context) {
    return _ServiceSectionCard(
      title: title,
      children: [
        for (var index = 0; index < benefits.length; index++) ...[
          if (index > 0) const SizedBox(height: PetSpacing.s3),
          _BenefitShowcaseRow(
            image: benefits[index].image,
            title: benefits[index].title,
            background: benefits[index].background,
          ),
        ],
      ],
    );
  }
}

class _BenefitShowcaseRow extends StatelessWidget {
  const _BenefitShowcaseRow({
    required this.image,
    required this.title,
    required this.background,
  });

  final String image;
  final String title;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 68,
          height: 68,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(PetRadius.control),
          ),
          child: Image.asset(
            image,
            fit: BoxFit.contain,
            cacheWidth: 256,
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(width: PetSpacing.s3),
        Expanded(
          child: Text(
            title,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.label,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ],
    );
  }
}

class _FaqCard extends StatelessWidget {
  const _FaqCard({required this.title, required this.entries});

  final String title;
  final List<(String, String)> entries;

  @override
  Widget build(BuildContext context) {
    return _ServiceSectionCard(
      title: title,
      children: [
        for (var index = 0; index < entries.length; index++) ...[
          if (index > 0) const SizedBox(height: PetSpacing.s3),
          Text(
            entries[index].$1,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.label,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: PetSpacing.s1),
          Text(
            entries[index].$2,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
            ),
          ),
        ],
      ],
    );
  }
}
