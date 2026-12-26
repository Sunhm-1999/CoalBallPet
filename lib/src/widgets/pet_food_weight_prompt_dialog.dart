import 'package:flutter/material.dart';

import '../pet_food/pet_food_messages.dart';
import '../theme/pet_tokens.dart';
import 'illustration_confirm_dialog.dart';

/// 营养搭配页「补个体重」提醒弹窗：**猫狗探头趴在白色告示牌上**的插画 + 文案 + 稍后 / 填写体重。
///
/// 演进：
/// * 2026-10-23 用户口径：「弹窗卡片换成这个，注意文案和按钮一定要在弹窗里左右居中」——
///   当时用的是竖版卡片插画 `weight-prompt-card.webp`（630×815），几何按那张图的卡片矩形
///   逐像素实测；
/// * 2026-10-26 用户口径：「更换能不能吃页面进入的补个体重的弹窗」——换成与**退出登录
///   二次确认**同一张方形告示牌插画（[PetAssets.petConfirmBoardCard]，900×900），版式
///   直接复用 [PetIllustrationConfirmDialog]：牌面左右各内缩 8%、上下留白按牌面高度
///   20% / 13%，标题 / 正文 / 两枚等宽按钮始终落在白牌之内，几何算法只有一处。
///
/// 点「填写体重」pop `true`（调用方接着开体重滚轮）；「稍后」或点遮罩 pop `false`。
class PetFoodWeightPromptDialog extends StatelessWidget {
  const PetFoodWeightPromptDialog({
    required this.messages,
    required this.petName,
    super.key,
  });

  final PetFoodMessageCatalog messages;

  /// 入口选中的那只宠物（正文里点名，用户口径 2026-10-23）。
  final String petName;

  /// 弹窗基准宽度：与退出登录那张告示牌弹窗同档（窄屏取 `屏宽 - 48`）。
  static const double _width = 320;

  @override
  Widget build(BuildContext context) {
    return PetIllustrationConfirmDialog(
      imageAsset: PetAssets.petConfirmBoardCard,
      // 牌面矩形与退出登录 / 毛球不足几个弹窗共用一份（见
      // `illustration_confirm_dialog.dart` 的 `kPetConfirmBoardCardRect`）。
      cardRect: kPetConfirmBoardCardRect,
      width: _width,
      // 按钮沿用原来那档 44dp（确认弹窗默认 42）。
      actionHeight: 44,
      title: messages.weightPromptTitle,
      message: messages.weightPromptBodyFor(petName),
      cancelLabel: messages.weightPromptLater,
      confirmLabel: messages.weightPromptConfirm,
      // 2026-11-25 用户口径（逐字）：「补个体重的弹窗，单独把补个体重的标题上移一些」
      // ——只上提标题这一行（`titleLift` 不参与布局），正文与两枚按钮位置不动。
      titleLift: 10,
      cancelKey: const ValueKey('pet-food-weight-prompt-later'),
      confirmKey: const ValueKey('pet-food-weight-prompt-confirm'),
    );
  }
}
