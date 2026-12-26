// 智能喂食购买确认与落地页入口。
//
// 2026-11-17 用户口径（逐字）：「智能喂食，需要有一个大的开关，在外面，默认不打开，
// 用户点击后提示是否想购买喂食计划，然后点击确认后进入落地页，用户不打开，当用户在
// 新建计划以后，回到列表，在提醒用户是否需要开启，用户点击确认后跳转落地页」
//
// 两条入口共用同一张确认弹窗：点大开关（afterNewPlan=false）与新建计划回到列表后的
// 二次提醒（afterNewPlan=true）；确认后都进同一个智能喂食服务落地页。
//
// 2026-11-17 用户口径（逐字）：「是否购买智能喂食计划的弹窗优化一下，改成图文形式的，
// 图为主，阐述智能喂食的好处」——先做过一版「整宽实拍头图 + 两条图文好处」。
//
// 2026-11-18 用户口径（逐字）：「喂食计划页面，点击智能喂食的开关，弹出的引导弹窗，
// 里面的计划喂食，余量检测这句话去掉」——上一版头图上的场景标签整个撤掉。
//
// 2026-11-18 用户口径（逐字）：「这个弹窗我觉得始终还是差点意思，可以去参考一下美团
// 会员的那种营销弹窗的内容，你做几个版本让我选一下」——按美团会员开通弹窗的内容骨架
// 出了 4 版设计样张（`deliverables/智能喂食购买弹窗-营销化改版/`：A 权益宫格 / B 实拍
// 故事 / C 礼包券 / D 轻提醒），用户选定 **A 版**，本文件按 A 版重做：
//
//   品牌渐变头图 + 白色「智能喂食服务卡」（斜压在渐变上，像一张会员卡）
//   → 一句好处大标题 + 一句解释
//   → 三宫格利益点（贴纸 + 短标题 + 六字注脚）
//   → 信任小字（只对这一台喂食器生效 · 随时可关）
//   → 通栏主 CTA + 文字「暂不」，右上角关闭键。
//
// 2026-11-18 第二轮用户口径（逐字）：「弹窗的文案精简一些，去掉无效文案」——
// 在 A 版骨架上做减法，不动布局：解释句去掉「摄像头先看一眼碗：」只留结果；三宫格
// 的三行六字注脚全部撤掉（前两条本来只是把标题换句话说）；「开通后，你会得到」这行
// 分组小标题、服务卡上的「服务卡」与「1 台喂食器适用」一并删掉（作用范围在信任小字里）。
// 留下的是：标题 + 一句结果 + 三条能力 + 服务信息 + 信任小字 + 一个主 CTA。
//
// 为什么是这一版：用户口径里的「差点意思」不在图，而在这张弹窗读起来仍像系统确认框
// ——标题是问句、两个按钮等宽、没有利益点清单、没有「点去开通」前的安全感。A 版把
// 主次、卖点、信任三件事补齐；实拍图那条线（B 版）留在 deliverables 里备选。

import 'package:flutter/material.dart';

import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_sticker_icon.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'devices_common_constants.dart';
import 'devices_smart_feeding_service_page.dart';

import '../theme/pet_typography.dart';

/// 未开通智能喂食时，先确认「是否购买」，确认后再进服务落地页。
///
/// [afterNewPlan] 只区分文案：用户刚新建计划回到列表时用「是否开启」的二次提醒，
/// 其余入口用「是否购买」的首次确认。
Future<void> promptSmartFeedingPurchase(
  BuildContext context, {
  required DeviceMessageCatalog messages,
  required String license,
  required String deviceId,
  required String deviceName,
  required bool canPurchase,
  required bool afterNewPlan,
}) async {
  // 分享成员没有购买权限：入口由调用方先用 toast 说明，这里不再弹购买弹窗。
  if (!canPurchase) return;
  final confirmed = await showDialog<bool>(
    context: context,
    barrierColor: PetColors.modalScrim,
    builder: (_) => _SmartFeedingPurchaseDialog(
      title: afterNewPlan
          ? messages.smartFeedingAfterPlanPromptTitle
          : messages.smartFeedingPurchasePromptTitle,
      messages: messages,
      dialogKey: ValueKey<String>(
        afterNewPlan
            ? 'smart-feeding-after-plan-prompt'
            : 'smart-feeding-purchase-prompt',
      ),
      cancelKey: ValueKey<String>(
        afterNewPlan
            ? 'smart-feeding-after-plan-cancel'
            : 'smart-feeding-purchase-cancel',
      ),
      confirmKey: ValueKey<String>(
        afterNewPlan
            ? 'smart-feeding-after-plan-confirm'
            : 'smart-feeding-purchase-confirm',
      ),
    ),
  );
  if (confirmed != true || !context.mounted) return;
  await openSmartFeedingServicePage(
    context,
    license: license,
    deviceId: deviceId,
    deviceName: deviceName,
    canPurchase: canPurchase,
  );
}

/// 未开通智能喂食时的营销化购买弹窗（A 版「权益宫格」）。
///
/// 只服务 [promptSmartFeedingPurchase] 这一条链路，属于单页面私有的营销弹窗：
/// 骨架（渐变头图 + 服务卡 + 三宫格利益点 + 通栏 CTA）与 `FurballConfirmDialog` 的
/// 「圆形图标 + 标题 + 一段正文」差异大于共性，参数化只会让那个共享弹窗长出一堆
/// 一次性分支，所以按「仅单页面使用且无复用预期的私有布局」留在本文件。
///
/// 几何 / 配色 / 点缀参数全部在 [SmartFeedingPromptStyle]（AGENTS §51），
/// 贴纸复用 `PetAssets.deviceFeed*Icon`。
class _SmartFeedingPurchaseDialog extends StatelessWidget {
  const _SmartFeedingPurchaseDialog({
    required this.title,
    required this.messages,
    this.dialogKey,
    this.cancelKey,
    this.confirmKey,
  });

  final String title;
  final DeviceMessageCatalog messages;
  final Key? dialogKey;
  final Key? cancelKey;
  final Key? confirmKey;

  /// 弹窗最大宽度：平板 / 宽屏下不被 `Dialog` 默认内边距撑成一整条。
  static const double _maxWidth = 360;

  /// 三条利益点：3D 贴纸 + 一句五个字的收益。
  ///
  /// 2026-11-18 用户口径「去掉无效文案」后这里只剩标题：原来每条下面那行六字注脚
  /// （「新粮不压旧粮」「每顿都查得到」）只是把标题换句话说，删掉不丢信息。
  /// 与落地页 `smartFeedingBenefit1..2` 的分工见 `device_messages.dart` 那段注释。
  List<({String image, String title, Color background})> _benefits() {
    return <({String image, String title, Color background})>[
      (
        image: PetAssets.deviceFeedBowlIcon,
        title: messages.smartFeedingPromptBenefit1Title,
        background: PetColors.peach,
      ),
      (
        image: PetAssets.deviceFeedRecordIcon,
        title: messages.smartFeedingPromptBenefit2Title,
        background: PetColors.successSoft,
      ),
      (
        image: PetAssets.deviceFeedPlanIcon,
        title: messages.smartFeedingPromptBenefit3Title,
        background: PetColors.cloudServiceGoldSoft,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final benefits = _benefits();
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s6,
        vertical: PetSpacing.s6,
      ),
      // 高度不另设上限：`Dialog` 已经按内边距给出可用高度，下面的 `Flexible` 在这段
      // 高度里先滚正文（小屏 / 横屏 / 系统字号偏大时按钮始终留在可点区）。
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        child: Container(
          key: dialogKey,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: PetColors.surface,
            borderRadius: BorderRadius.circular(PetRadius.cardLarge),
            boxShadow: PetShadows.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHero(context),
              // 头图固定，正文按剩余高度先滚：小屏 / 系统字号偏大时不会把按钮挤出屏幕。
              Flexible(
                child: SingleChildScrollView(
                  child: _buildBody(title, benefits),
                ),
              ),
              _buildFooter(context),
            ],
          ),
        ),
      ),
    );
  }

  /// 品牌渐变头图：两枚柔光圆 + 白色服务卡（斜 4°）+ 计划贴纸 + 闪光点 + 关闭键。
  ///
  /// 这一层是 A 版与「图文弹窗」最大的差别：照片不再当主视觉，改由一张会员卡式的
  /// 服务卡承担「这是什么服务」；实拍图那条线留在 B 版设计样张里。
  Widget _buildHero(BuildContext context) {
    return SizedBox(
      height: SmartFeedingPromptStyle.heroHeight,
      child: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: PetColors.referenceGradient),
            ),
          ),
          const Positioned(
            left: SmartFeedingPromptStyle.heroGlowTopLeft,
            top: SmartFeedingPromptStyle.heroGlowTopTop,
            child: _HeroGlow(
              size: SmartFeedingPromptStyle.heroGlowTopSize,
              color: SmartFeedingPromptStyle.heroGlowTop,
            ),
          ),
          const Positioned(
            right: SmartFeedingPromptStyle.heroGlowBottomRight,
            bottom: SmartFeedingPromptStyle.heroGlowBottomBottom,
            child: _HeroGlow(
              size: SmartFeedingPromptStyle.heroGlowBottomSize,
              color: SmartFeedingPromptStyle.heroGlowBottom,
            ),
          ),
          Positioned(
            left: SmartFeedingPromptStyle.serviceCardLeft,
            top: SmartFeedingPromptStyle.serviceCardTop,
            child: Transform.rotate(
              angle: SmartFeedingPromptStyle.serviceCardRotation,
              child: _ServiceCard(messages: messages),
            ),
          ),
          Positioned(
            right: SmartFeedingPromptStyle.heroStickerRight,
            top: SmartFeedingPromptStyle.heroStickerTop,
            child: Transform.rotate(
              angle: SmartFeedingPromptStyle.heroStickerRotation,
              child: const PetStickerIcon(
                PetAssets.deviceFeedPlanIcon,
                size: SmartFeedingPromptStyle.heroStickerSize,
              ),
            ),
          ),
          for (final sparkle in SmartFeedingPromptStyle.sparkles)
            Positioned(
              left: sparkle.left,
              right: sparkle.right,
              top: sparkle.top,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: sparkle.color,
                ),
                child: SizedBox.square(dimension: sparkle.size),
              ),
            ),
          Positioned(
            top: PetSpacing.s1,
            right: PetSpacing.s1,
            // 可见部分缩到 30dp 的白圆底 + 0.85 倍叉号；外层仍是 40dp 触控槽位，
            // 点起来和缩之前一样大（`transformHitTests: false` 只缩画面不缩热区）。
            child: SizedBox.square(
              dimension: SmartFeedingPromptStyle.closeSlot,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: SmartFeedingPromptStyle.closeChip,
                    ),
                    child: SizedBox.square(
                      dimension: SmartFeedingPromptStyle.closeChipExtent,
                    ),
                  ),
                  Transform.scale(
                    scale: SmartFeedingPromptStyle.closeGlyphScale,
                    transformHitTests: false,
                    child: PrototypeDialogCloseButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      semanticLabel: messages.smartFeedingPurchaseClose,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 正文：一句好处标题 + 一句解释 + 三宫格利益点 + 信任小字。
  Widget _buildBody(
    String headline,
    List<({String image, String title, Color background})> benefits,
  ) {
    return Padding(
      padding: SmartFeedingPromptStyle.bodyPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            headline,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.section,
              height: PetTextHeight.single,
              letterSpacing: 0.3,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: SmartFeedingPromptStyle.titleToSub),
          Text(
            messages.smartFeedingPromptSubtitle,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
            ),
          ),
          const SizedBox(height: SmartFeedingPromptStyle.subToGrid),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var index = 0; index < benefits.length; index++) ...[
                  if (index > 0)
                    const SizedBox(width: SmartFeedingPromptStyle.tileGap),
                  Expanded(
                    child: _BenefitTile(
                      image: benefits[index].image,
                      title: benefits[index].title,
                      background: benefits[index].background,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: SmartFeedingPromptStyle.gridToTrust),
          Text(
            messages.smartFeedingPromptTrustNote,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ],
      ),
    );
  }

  /// 底部：通栏主 CTA + 文字「暂不」。
  ///
  /// 主次必须分开（美团会员弹窗的写法）：主 CTA 是整条珊瑚渐变，取消是只有一行字，
  /// 两个等宽按钮会让弹窗重新读成「是 / 否」确认框。
  Widget _buildFooter(BuildContext context) {
    return Padding(
      padding: SmartFeedingPromptStyle.footerPadding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            height: SmartFeedingPromptStyle.ctaHeight,
            child: PetDialogActionButton(
              key: confirmKey,
              label: messages.smartFeedingPurchasePromptConfirm,
              primary: true,
              height: SmartFeedingPromptStyle.ctaHeight,
              fontSize: PetTextSize.button,
              onTap: () => Navigator.of(context).pop(true),
            ),
          ),
          const SizedBox(height: SmartFeedingPromptStyle.ctaToCancel),
          PetPressable(
            key: cancelKey,
            onTap: () => Navigator.of(context).pop(false),
            borderRadius: PetRadius.glassControl,
            semanticLabel: messages.smartFeedingPurchasePromptCancel,
            child: SizedBox(
              height: SmartFeedingPromptStyle.cancelHeight,
              child: Center(
                child: Text(
                  messages.smartFeedingPurchasePromptCancel,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textTertiary,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.fixed,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 头图上的柔光圆（会员卡体积感的底光）。
class _HeroGlow extends StatelessWidget {
  const _HeroGlow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      child: SizedBox.square(dimension: size),
    );
  }
}

/// 白色「智能喂食服务卡」：贴纸 + 服务名 + 未开通 + 一句适用说明。
///
/// 是这一版里唯一承担「这是什么服务」的物件——压住头图渐变，靠一张实白卡面与
/// 一条虚线齿边做出会员卡的质感。
class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.messages});

  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: SmartFeedingPromptStyle.serviceCardWidth,
      height: SmartFeedingPromptStyle.serviceCardHeight,
      padding: SmartFeedingPromptStyle.serviceCardPadding,
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(
          SmartFeedingPromptStyle.serviceCardRadius,
        ),
        border: Border.all(color: SmartFeedingPromptStyle.serviceCardRim),
        boxShadow: SmartFeedingPromptStyle.serviceCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const PetStickerIcon(
                PetAssets.deviceFeedBowlIcon,
                size: SmartFeedingPromptStyle.serviceCardStickerSize,
              ),
              const SizedBox(width: PetSpacing.s2),
              Expanded(
                child: Text(
                  messages.smartFeedingTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.single,
                    letterSpacing: 1,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              const SizedBox(width: PetSpacing.s2),
              _InactivePill(label: messages.smartFeedingStatusInactive),
            ],
          ),
          const Spacer(),
          const SizedBox(
            height: SmartFeedingPromptStyle.hairlineThickness,
            child: CustomPaint(
              painter: _DashedHairlinePainter(
                color: SmartFeedingPromptStyle.hairline,
                dash: SmartFeedingPromptStyle.hairlineDash,
                gap: SmartFeedingPromptStyle.hairlineGap,
              ),
            ),
          ),
          const SizedBox(
            height: SmartFeedingPromptStyle.serviceCardHairlineToFoot,
          ),
          Text(
            messages.smartFeedingServicePayHint,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.coralDeep,
              fontSize: PetType.microTiny,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ),
    );
  }
}

/// 服务卡右上角的「未开通」小胶囊。
class _InactivePill extends StatelessWidget {
  const _InactivePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: SmartFeedingPromptStyle.pillPadding,
      decoration: BoxDecoration(
        color: PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.round),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textScaler: deviceTextScaler,
        style: const TextStyle(
          color: PetColors.textTertiary,
          fontSize: PetType.microTiny,
          height: PetTextHeight.single,
          fontWeight: PetTextWeight.bold,
        ),
      ),
    );
  }
}

/// 三宫格里的一格：3D 贴纸 + 一句五个字的收益。
class _BenefitTile extends StatelessWidget {
  const _BenefitTile({
    required this.image,
    required this.title,
    required this.background,
  });

  final String image;
  final String title;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      padding: SmartFeedingPromptStyle.tilePadding,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(SmartFeedingPromptStyle.tileRadius),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PetStickerIcon(image, size: SmartFeedingPromptStyle.tileIconSize),
          const SizedBox(height: SmartFeedingPromptStyle.tileIconToTitle),
          Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ),
    );
  }
}

/// 服务卡里的那条虚线（票券齿边感）。
class _DashedHairlinePainter extends CustomPainter {
  const _DashedHairlinePainter({
    required this.color,
    required this.dash,
    required this.gap,
  });

  final Color color;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height
      ..strokeCap = StrokeCap.butt;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      final end = (x + dash).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedHairlinePainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.dash != dash ||
        oldDelegate.gap != gap;
  }
}
