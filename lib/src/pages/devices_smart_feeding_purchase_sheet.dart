// 智能喂食 · 「立即购买」底部弹层。
//
// 2026-11-17 用户口径（逐字）：「底部的按钮一定不会第一时间展示价格，是一个立即购买
// 的按钮，其次点击后才是选择套餐，支付方式，然后支付」。
//
// 因此落地页底栏只保留一颗**不带价格**的「立即购买」；点它才弹出本浮层，浮层里自上
// 而下是「选择套餐 → 支付方式 → 立即支付」，价格只在浮层里、且只属于当前选中的
// 套餐。下单与支付链路一行未改：浮层只把选中的渠道交回落地页，仍由
// `SmartFeedingPurchaseControllerNotifier.purchase` + `DeviceServicePaymentRunner` 执行。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../device/device_messages.dart';
import '../orders/device_service_package_models.dart';
import '../orders/orders_models.dart';
import '../payments/payment_analytics.dart';
import '../payments/service_payment_channels.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/profile_formatters.dart';
import '../widgets/profile_painters.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'devices_cloud_service_widgets.dart';
import 'devices_common.dart';
import 'devices_smart_feeding_purchase_controller_notifier.dart';

import '../theme/pet_typography.dart';

/// 从底部弹出「选择套餐 / 支付方式 / 立即支付」浮层。
///
/// 返回用户确认的支付渠道；点 ✕ / 点遮罩 / 下拉关闭返回 null（= 这一次不下单）。
/// 浮层本身不创建订单，选中的渠道原样交回调用方。
Future<OrdersPaymentMethod?> showSmartFeedingPurchaseSheet(
  BuildContext context, {
  required String deviceId,
  required String deviceName,
}) {
  return showModalBottomSheet<OrdersPaymentMethod>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    constraints: const BoxConstraints(maxWidth: 600),
    sheetAnimationStyle: const AnimationStyle(
      duration: PetMotion.slow,
      reverseDuration: PetMotion.normal,
    ),
    builder: (_) =>
        SmartFeedingPurchaseSheet(deviceId: deviceId, deviceName: deviceName),
  );
}

/// 浮层本体：标题 + 适用设备 + 套餐列表 + 支付方式 + 立即支付。
///
/// 套餐选中态写回共享的 `smartFeedingPurchaseStateProvider`，落地页与浮层因此始终
/// 看同一个「当前档位」；支付方式只是浮层内的瞬时选择（不参与目录 / 下单状态）。
class SmartFeedingPurchaseSheet extends ConsumerStatefulWidget {
  const SmartFeedingPurchaseSheet({
    required this.deviceId,
    required this.deviceName,
    super.key,
  });

  /// 设备业务 ID：套餐目录与下单都按它校验归属 / 能力。
  final String deviceId;

  /// 展示用设备名（「为『XX』开通」）。
  final String deviceName;

  @override
  ConsumerState<SmartFeedingPurchaseSheet> createState() =>
      _SmartFeedingPurchaseSheetState();
}

class _SmartFeedingPurchaseSheetState
    extends ConsumerState<SmartFeedingPurchaseSheet> {
  /// 用户点选的支付渠道；为 null 或已不可见（渠道矩阵变化）时回退到第一枚可见渠道。
  OrdersPaymentMethod? _method;

  /// 支付埋点：面板曝光与选渠道（智能喂食属设备服务，业务流 `order_service`）。
  PaymentAnalytics get _analytics => PaymentAnalytics(
    ref.read(analyticsClientProvider),
    businessFlowId: AnalyticsFlowId.orderService,
  );

  @override
  void initState() {
    super.initState();
    // 漏斗第 1 段：购买浮层（套餐 + 支付方式）曝光，一次浮层生命周期只发一次。
    _analytics.funnelView(entry: 'smart_feeding_sheet');
  }

  /// 点中某一枚支付方式：先记漏斗「选定渠道」，再切选中态（此时尚未下单）。
  void _selectMethod(OrdersPaymentMethod method) {
    setState(() => _method = method);
    _analytics.funnelChannelSelected(method.name);
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    final state = ref.watch(smartFeedingPurchaseStateProvider(widget.deviceId));
    final offer = state.selectedOffer;
    final channels = resolveServicePaymentChannels(
      applePayEnabled: state.applePayEnabled,
      // 目录还没加载出档位时传 null：那是「还没有档位」，不是「未上架」。
      appleProductId: state.offers.isEmpty ? null : offer?.appleProductId,
    );
    final methods = <OrdersPaymentMethod>[
      if (channels.showWechat) OrdersPaymentMethod.wechat,
      if (channels.showAlipay) OrdersPaymentMethod.alipay,
      if (channels.showApple) OrdersPaymentMethod.apple,
    ];
    final method = methods.contains(_method)
        ? _method
        : (methods.isEmpty ? null : methods.first);
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return ConstrainedBox(
      // 档位多 / 大字档时让内容区滚动，浮层最高占屏 88%，标题与支付栏始终可见。
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: PetBottomSheetSurface(
        key: const ValueKey('smart-feeding-purchase-sheet'),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                PetSpacing.s5,
                PetSpacing.s4,
                PetSpacing.s5,
                0,
              ),
              child: _header(messages),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  PetSpacing.s5,
                  PetSpacing.s4,
                  PetSpacing.s5,
                  // 没有支付栏（没档位）时由内容区自己吃掉底部安全区。
                  offer == null ? PetSpacing.s2 + safeBottom : PetSpacing.s2,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _sectionTitle(messages.smartFeedingPlansTitle),
                    const SizedBox(height: PetSpacing.s1),
                    Text(
                      messages.smartFeedingPlansHint,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.body,
                      ),
                    ),
                    const SizedBox(height: PetSpacing.s3),
                    _plans(state, messages),
                    if (state.offers.isNotEmpty) ...<Widget>[
                      const SizedBox(height: PetSpacing.s3),
                      _payHint(messages),
                    ],
                    if (offer != null) ...<Widget>[
                      const SizedBox(height: PetSpacing.s5),
                      _sectionTitle(messages.smartFeedingPaymentTitle),
                      const SizedBox(height: PetSpacing.s3),
                      _paymentMethods(
                        methods: methods,
                        channels: channels,
                        selected: method,
                        messages: messages,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (offer != null)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  PetSpacing.s5,
                  PetSpacing.s3,
                  PetSpacing.s5,
                  PetSpacing.s4 + safeBottom,
                ),
                child: _footer(
                  submitting: state.submitting,
                  offer: offer,
                  method: method,
                  messages: messages,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 标题居中 + 右上角 ✕；下面一行是「为『XX』开通」。
  Widget _header(DeviceMessageCatalog messages) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const SizedBox(width: PetSizes.controlSmall),
            Expanded(
              child: Text(
                messages.smartFeedingPurchaseTitle,
                textAlign: TextAlign.center,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.pageTitle,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
            PrototypeDialogCloseButton(
              key: const ValueKey('smart-feeding-purchase-sheet-close'),
              semanticLabel: messages.smartFeedingPurchaseClose,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: PetSpacing.s1),
        Text(
          messages.smartFeedingServiceDevice(widget.deviceName),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: PetColors.coralDeep,
            fontSize: PetTextSize.caption,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      textScaler: deviceTextScaler,
      style: const TextStyle(
        color: PetColors.text,
        fontSize: PetTextSize.bodyLarge,
        height: PetTextHeight.single,
        fontWeight: PetTextWeight.heavy,
      ),
    );
  }

  /// 套餐区：加载 / 失败重试 / 空态 / 可售档位。
  Widget _plans(
    SmartFeedingPurchaseState state,
    DeviceMessageCatalog messages,
  ) {
    if (state.offers.isNotEmpty) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var index = 0; index < state.offers.length; index++) ...<Widget>[
            if (index > 0) const SizedBox(height: PetSpacing.s2),
            _PlanTile(
              key: ValueKey(
                'smart-feeding-service-offer-${state.offers[index].packageId}',
              ),
              offer: state.offers[index],
              selected:
                  state.offers[index].packageId ==
                  state.selectedOffer?.packageId,
              messages: messages,
              onTap: state.submitting
                  ? null
                  : () => ref
                        .read(
                          smartFeedingPurchaseStateProvider(
                            widget.deviceId,
                          ).notifier,
                        )
                        .select(state.offers[index].packageId),
            ),
          ],
        ],
      );
    }
    if (state.isLoading) {
      return _hintRow(
        messages.smartFeedingPurchaseLoading,
        leading: const SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: PetColors.coral,
          ),
        ),
      );
    }
    if (state.hasError) {
      return _hintRow(
        messages.smartFeedingPurchaseLoadFailed,
        onTap: () => ref
            .read(smartFeedingPurchaseStateProvider(widget.deviceId).notifier)
            .load(),
      );
    }
    return _hintRow(messages.smartFeedingPurchaseEmpty);
  }

  /// 套餐区到支付方式区的过桥文案（先选套餐，再用下方支付方式开通）。
  Widget _payHint(DeviceMessageCatalog messages) {
    return Row(
      children: <Widget>[
        const Icon(LucideIcons.wallet, size: 16, color: PetColors.coralDeep),
        const SizedBox(width: PetSpacing.s2),
        Expanded(
          child: Text(
            messages.smartFeedingPlansPayHint,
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
    );
  }

  /// 支付方式：可见渠道逐行单选；一枚都没有时给出原因（未上架 / 账号不可用）。
  Widget _paymentMethods({
    required List<OrdersPaymentMethod> methods,
    required ServicePaymentChannels channels,
    required OrdersPaymentMethod? selected,
    required DeviceMessageCatalog messages,
  }) {
    if (methods.isEmpty) {
      final paymentMessages = ref.watch(paymentMessagesProvider);
      final hint = channels.appleUnavailableHintNeeded
          ? paymentMessages.planAppStoreUnsupported
          : messages.smartFeedingPaymentUnavailable;
      return _hintRow(hint);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(PetRadius.control),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: PetColors.surfaceMuted,
          borderRadius: BorderRadius.circular(PetRadius.control),
          border: Border.all(color: PetColors.surfaceBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (var index = 0; index < methods.length; index++) ...<Widget>[
              if (index > 0)
                const Divider(height: 1, color: PetColors.surfaceBorder),
              _PaymentMethodRow(
                method: methods[index],
                label: DeviceServicePaymentButtons.labelFor(
                  methods[index],
                  messages,
                ),
                selected: selected == methods[index],
                onTap: () => _selectMethod(methods[index]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _hintRow(String text, {Widget? leading, VoidCallback? onTap}) {
    final label = Text(
      text,
      textAlign: TextAlign.center,
      textScaler: deviceTextScaler,
      style: const TextStyle(
        color: PetColors.textSecondary,
        fontSize: PetTextSize.caption,
        height: PetTextHeight.title,
      ),
    );
    final content = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (leading != null) ...<Widget>[
          leading,
          const SizedBox(width: PetSpacing.s2),
        ],
        Flexible(child: label),
      ],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: PetSizes.controlLarge),
      child: Center(
        child: onTap == null
            ? content
            : DeviceTapTarget(
                onTap: onTap,
                semanticLabel: text,
                borderRadius: PetRadius.sm,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PetSpacing.s3,
                    vertical: PetSpacing.s2,
                  ),
                  child: content,
                ),
              ),
      ),
    );
  }

  /// 底栏：当前套餐价格 + 立即支付；价格只在这里出现，且跟随所选套餐。
  Widget _footer({
    required bool submitting,
    required DeviceServicePackageOffer offer,
    required OrdersPaymentMethod? method,
    required DeviceMessageCatalog messages,
  }) {
    final priceLabel = formatProfilePriceMinor(offer.priceMinor);
    final planLabel = offer.name.trim().isNotEmpty
        ? offer.name
        : messages.smartFeedingServicePayHint;
    return Row(
      children: <Widget>[
        Expanded(
          flex: 2,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                priceLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontFamily: PetFonts.latin,
                  fontSize: PetTextSize.section,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                planLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.textTertiary,
                  fontSize: PetTextSize.micro,
                  height: PetTextHeight.title,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: PetSpacing.s3),
        Expanded(
          flex: 3,
          child: SizedBox(
            height: PetSizes.controlMedium,
            child: PetPrimaryActionButton(
              key: const ValueKey('smart-feeding-purchase-sheet-pay'),
              label: messages.smartFeedingPayNowAction,
              onTap: method == null || submitting
                  ? null
                  : () => Navigator.of(context).pop(method),
              height: PetSizes.controlMedium,
              fontSize: PetTextSize.button,
              feedback: PetPressFeedback.none,
            ),
          ),
        ),
      ],
    );
  }
}

/// 单个可售档位：名称 + 描述 + 价格，整行可点选。
class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required super.key,
    required this.offer,
    required this.selected,
    required this.messages,
    required this.onTap,
  });

  final DeviceServicePackageOffer offer;
  final bool selected;
  final DeviceMessageCatalog messages;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final badge = cloudBadgeLabelFor(offer.badgeCode, messages);
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: offer.name,
      color: selected ? PetOptionSelectStyle.face : PetColors.surfaceMuted,
      pressedColor: PetColors.peach,
      borderRadius: PetRadius.control,
      border: selected
          ? PetOptionSelectStyle.border
          : Border.all(color: PetColors.surfaceBorder),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PetSpacing.s3,
          vertical: PetSpacing.s3,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    offer.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.label,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  if (offer.description.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: PetSpacing.s1),
                    Text(
                      offer.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.title,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: PetSpacing.s3),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                if (badge.isNotEmpty) ...<Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: PetSpacing.s2,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          PetColors.cloudServiceGold,
                          PetColors.cloudServiceGoldDeep,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.onCoral,
                        fontSize: PetType.microTiny,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                if (offer.hasStrikethroughPrice)
                  Text(
                    formatProfilePriceMinor(offer.originalPriceMinor),
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.textTertiary,
                      fontFamily: PetFonts.latin,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.single,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                Text(
                  formatProfilePriceMinor(offer.priceMinor),
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontFamily: PetFonts.latin,
                    fontSize: PetTextSize.body,
                    fontWeight: PetTextWeight.heavy,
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

/// 单枚支付方式行：品牌图标 + 名称 + 右侧选中圆。
///
/// 视觉与收银台的 `PetPayMethodPicker` 同源，但没有复用它：那边的取值类型是
/// `PaymentChannel`（只有微信 / 支付宝），而设备服务还要承载 iOS 白名单账号的
/// App Store 渠道；强行合并会让收银台也背上三渠道矩阵（§59 差异大于共性）。
class _PaymentMethodRow extends StatelessWidget {
  const _PaymentMethodRow({
    required this.method,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final OrdersPaymentMethod method;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框。
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: label,
      color: selected ? PetListSelectStyle.face : Colors.transparent,
      pressedColor: PetColors.peach,
      borderRadius: PetRadius.sm,
      border: selected ? PetListSelectStyle.border : null,
      child: Padding(
        padding: const EdgeInsets.all(PetSpacing.s3),
        child: Row(
          children: <Widget>[
            _PaymentMethodBadge(method: method),
            const SizedBox(width: PetSpacing.s3),
            Expanded(
              child: Text(
                label,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.label,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: selected ? PetColors.coral : PetColors.surface,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? PetColors.coral : PetColors.surfaceBorder,
                ),
              ),
              child: selected
                  ? const Icon(
                      LucideIcons.check,
                      size: PetIconSize.inline,
                      color: PetColors.onCoral,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// 渠道图标：微信 / 支付宝走「面性」品牌徽标，App Store 用近黑圆角方块 + 白色苹果标。
class _PaymentMethodBadge extends StatelessWidget {
  const _PaymentMethodBadge({required this.method});

  final OrdersPaymentMethod method;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 28,
      child: switch (method) {
        OrdersPaymentMethod.wechat => const CustomPaint(
          painter: WechatBadgePainter(),
        ),
        OrdersPaymentMethod.alipay => const CustomPaint(
          painter: AlipayBadgePainter(),
        ),
        OrdersPaymentMethod.apple => Container(
          decoration: BoxDecoration(
            color: PetPaymentBrand.apple,
            borderRadius: BorderRadius.circular(7),
          ),
          padding: const EdgeInsets.all(5),
          child: const CustomPaint(painter: ApplePayPainter()),
        ),
        OrdersPaymentMethod.unknown => const SizedBox.shrink(),
      },
    );
  }
}
