import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_action_button.dart';

import '../theme/pet_typography.dart';

/// 「猫狗趴白色告示牌」那张插画（`PetAssets.petConfirmBoardCard`，900×900 画布）
/// 的**白色牌面矩形**（相对整图比例：左 / 右 / 上 / 下）。
///
/// 几个弹窗用的是同一张插画、同一块牌面，矩形只在这里写一份：退出登录
/// （`logout_confirm_dialog.dart`）、申请注销、补个体重提醒
/// （`pet_food_weight_prompt_dialog.dart`）与毛球不足
/// （`furball_insufficient_dialog.dart`）。换插画时按新图重新实测这一处。
const ({double left, double right, double top, double bottom})
kPetConfirmBoardCardRect = (
  left: 0.0796,
  right: 0.9191,
  top: 0.3514,
  bottom: 0.9907,
);

/// 「微笑猫狗趴白色告示牌」那张插画（`PetAssets.deactivationConfirmCard`，900×900
/// 画布）的**白色牌面矩形**（相对整图比例：左 / 右 / 上 / 下）。
///
/// 申请注销（`deactivation_confirm_dialog.dart`）与取消订单
/// （`order_cancel_confirm_dialog.dart`）共用这张插画与这块牌面，矩形只写一份；
/// 几何来自原图实测。换插画时按新图重新实测这一处。
const ({double left, double right, double top, double bottom})
kDeactivationBoardCardRect = (
  left: 0.0412,
  right: 0.9562,
  top: 0.3534,
  bottom: 0.9779,
);

/// **插画告示牌**的二次确认弹窗：白色牌面上叠标题 / 说明 / 两枚按钮。
///
/// 用户口径（2026-10-26）：
/// * 先是「点击申请注销账号的弹窗换成这个」——猫狗趴白色告示牌的插画；
/// * 接着「点击退出登录的弹窗使用这个，注意里面的文案和按钮要针对白色卡片位置、大小
///   适配一下」——同一套版式换成猫狗探头的插画。
///
/// 两次都强调**文字与按钮必须落在白色牌面之内**，所以这里把「插画 + 牌面矩形 +
/// 内容区」做成一份实现：`cardRect` 由调用方按自己那张插画实测给出（相对整图比例），
/// 内缩与上下留白按牌面尺寸等比计算，窄屏弹窗变小时内容区同步收紧。
///
/// 点「取消」/ 点遮罩 pop `false`，点主行动 pop `true`。
class PetIllustrationConfirmDialog extends StatelessWidget {
  const PetIllustrationConfirmDialog({
    required this.imageAsset,
    required this.cardRect,
    required this.title,
    required this.message,
    required this.cancelLabel,
    required this.confirmLabel,
    this.width = _defaultWidth,
    this.aspect = _defaultAspect,
    this.actionHeight = _defaultActionHeight,
    this.cancelKey,
    this.confirmKey,
    this.scrollableBody = false,
    this.titleLift = 0,
    this.messageLift = 0,
    super.key,
  });

  /// 插画资源（[PetAssets] 里的常量）。
  final String imageAsset;

  /// 白色牌面在插画里的矩形（相对整图的比例，0~1）。
  ///
  /// 由插画实测给出：左 / 右 / 上 / 下四条边。
  final ({double left, double right, double top, double bottom}) cardRect;

  final String title;
  final String message;
  final String cancelLabel;
  final String confirmLabel;

  /// 弹窗基准宽度；窄屏取 `屏幕宽 - 48`。
  final double width;

  /// 插画宽高比（宽 / 高）。
  final double aspect;

  /// 两枚按钮的可见高度（默认 42；「补个体重」弹窗沿用原来的 44）。
  final double actionHeight;

  /// 两枚按钮的 `ValueKey`（各调用方各自一套，出图 / 测试按各自 key 定位）。
  final Key? cancelKey;
  final Key? confirmKey;

  /// 正文是否包一层滚动容器。
  ///
  /// 默认 false：正文按普通 `Text` 排在「标题 → 说明 → Spacer → 按钮」里，适合
  /// 一两行的告示。福利中心「确认兑换」要放四行（兑换内容 / 活动价 / 要求 / 余额），
  /// 牌面放不下，那一处传 true——正文在牌面内可滚动，两枚按钮仍固定贴底。
  final bool scrollableBody;

  /// 标题的**视觉**上移量（dp，默认 0）。
  ///
  /// 只挪标题这一行（`Transform.translate`，不参与布局），下方正文与两枚按钮的位置
  /// 完全不动——福利中心「确认兑换」用它把标题往上提，同时保持小文案原位。
  final double titleLift;

  /// 正文的**视觉**下移量（dp，默认 0）。
  ///
  /// 与 [titleLift] 同一套写法：只挪正文这一块（`Transform.translate`，不参与布局），
  /// 标题与两枚按钮的位置完全不动。
  ///
  /// 2026-11-10 用户口径（逐字）：「弹窗里的标题文案上移一点，小文案下移一些」——
  /// 取消订单弹窗传值，把标题与说明在牌面上拉开一档；其它调用方不传，默认 0 不变。
  final double messageLift;

  static const double _defaultWidth = 320;
  static const double _defaultAspect = 1;
  static const double _defaultActionHeight = 42;

  /// 牌面内左右再收一档（牌面宽度的 8%）：牌面圆角半径不小，文字与按钮必须离
  /// 左右边缘足够远，否则会压到圆角 / 描边。
  static const double _cardInsetRatio = 0.08;

  /// 牌面内上下留白的比例（相对牌面高度）：窄屏弹窗变小时同步收紧，内容不会顶破牌面。
  static const double _plateTopPaddingRatio = 0.20;
  static const double _plateBottomPaddingRatio = 0.13;

  @override
  Widget build(BuildContext context) {
    final resolvedWidth = math.min(
      width,
      MediaQuery.sizeOf(context).width - 48,
    );
    final height = resolvedWidth / aspect;
    final cardWidth = resolvedWidth * (cardRect.right - cardRect.left);
    final inset = cardWidth * _cardInsetRatio;
    final plateHeight = height * (cardRect.bottom - cardRect.top);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.zero,
      alignment: Alignment.center,
      child: SizedBox(
        width: resolvedWidth,
        height: height,
        child: Stack(
          children: [
            // 插画本身带圆角与柔和落影，不再套一层白卡。
            Positioned.fill(
              child: Image.asset(
                imageAsset,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                excludeFromSemantics: true,
                errorBuilder: (context, error, stackTrace) =>
                    const SizedBox.shrink(),
              ),
            ),
            // 内容区＝白色牌面（内缩后的矩形）。
            Positioned(
              left: resolvedWidth * cardRect.left + inset,
              right: resolvedWidth * (1 - cardRect.right) + inset,
              top: height * cardRect.top + plateHeight * _plateTopPaddingRatio,
              bottom:
                  height * (1 - cardRect.bottom) +
                  plateHeight * _plateBottomPaddingRatio,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Transform.translate(
                    offset: Offset(0, -titleLift),
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.section,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                  // 标题与说明之间留 12dp：原来 6dp 两行贴得太近（用户口径
                  // 2026-10-26：「无论是注销弹窗还是退出登录弹窗，小文案和标题都太近了」）。
                  const SizedBox(height: 12),
                  if (scrollableBody) ...[
                    // 可滚动正文用 `Expanded`（不用 `Flexible`）：单子滚动视图在松约束
                    // 下可能只取内容高，按钮就会浮在牌面中间；紧约束撑满剩余空间，
                    // 两枚按钮才稳定贴在牌面底部（2026-10-29 用户口径「按钮位置不对咯」）。
                    Expanded(
                      child: SingleChildScrollView(
                        child: Transform.translate(
                          offset: Offset(0, messageLift),
                          child: Text(
                            message,
                            textAlign: TextAlign.center,
                            textScaler: PetType.fixedTextScaler,
                            style: const TextStyle(
                              // 2026-11-19 用户口径（逐字）：「确认申请注销的的弹窗的
                              // 确认申请注销标题下面的文案是绿色的，应该是灰色的」——
                              // `textSecondary`(#5F7568) 是薄荷灰、在白牌面上读作绿色；
                              // 换成插画白卡专用的小文案暖灰 [warmMutedInk]。
                              color: PetColors.warmMutedInk,
                              fontSize: PetTextSize.caption,
                              height: PetTextHeight.body,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ] else ...[
                    Transform.translate(
                      offset: Offset(0, messageLift),
                      child: Text(
                        message,
                        textAlign: TextAlign.center,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          // 同上：插画白卡上的说明文案统一暖灰，不再是薄荷绿。
                          color: PetColors.warmMutedInk,
                          fontSize: PetTextSize.caption,
                          height: PetTextHeight.body,
                        ),
                      ),
                    ),
                    const Spacer(),
                  ],
                  // 两枚按钮**等宽**、整组居中（与补体重弹窗同一口径）。
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: PetDialogActionButton(
                          key: cancelKey,
                          label: cancelLabel,
                          height: actionHeight,
                          onTap: () => Navigator.of(context).pop(false),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: PetDialogActionButton(
                          key: confirmKey,
                          label: confirmLabel,
                          height: actionHeight,
                          primary: true,
                          onTap: () => Navigator.of(context).pop(true),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
