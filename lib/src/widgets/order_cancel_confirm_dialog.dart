import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'illustration_confirm_dialog.dart';

/// 「取消订单」的二次确认弹窗：**微笑猫狗趴白色告示牌**（与「申请注销账号」
/// 同一张插画、同一块牌面）+ 标题 / 说明 / 取消 / 取消订单。
///
/// 用户口径 2026-11-10（逐字）：「取消这笔订单的弹窗卡片复用跟点击申请注销的一样的，
/// 然后文案和按钮适配一下卡片，要在合适的位置」——版式直接复用
/// [PetIllustrationConfirmDialog]（标题在上、说明居中、两枚等宽按钮贴牌面底部，
/// 与注销弹窗逐 dp 一致），牌面矩形用 [kDeactivationBoardCardRect]；插画、牌面、
/// 按钮高度只有一份实现，这里只给文案与 key。
///
/// 牌面内侧可用宽约 246dp（320 弹窗），标题「取消这笔订单？」与说明一行、两枚按钮
/// 「取消 / 取消订单」都完整落在牌面之内，不压到猫咪狗狗的爪子与星星。
///
/// 点「取消」/ 点遮罩 pop `false`，点「取消订单」pop `true`。
class OrderCancelConfirmDialog extends StatelessWidget {
  const OrderCancelConfirmDialog({
    required this.title,
    required this.message,
    required this.cancelLabel,
    required this.confirmLabel,
    super.key,
  });

  final String title;
  final String message;
  final String cancelLabel;
  final String confirmLabel;

  @override
  Widget build(BuildContext context) {
    return PetIllustrationConfirmDialog(
      imageAsset: PetAssets.deactivationConfirmCard,
      cardRect: kDeactivationBoardCardRect,
      title: title,
      message: message,
      cancelLabel: cancelLabel,
      confirmLabel: confirmLabel,
      // 说明在牌面内可滚动：中文一行、英文两行（`The order will be closed. Place
      // a new one if you still need it.`）都放得下，两枚按钮仍固定贴牌面底部。
      scrollableBody: true,
      // 2026-11-10 用户口径（逐字）：「弹窗里的标题文案上移一点，小文案下移一些」——
      // 标题视觉上移 4dp、说明视觉下移 8dp（都只挪绘制、不参与布局），两枚按钮
      // 仍在牌面底部纹丝不动。
      titleLift: 4,
      messageLift: 8,
      cancelKey: const ValueKey('profile-order-cancel-cancel'),
      confirmKey: const ValueKey('profile-order-cancel-confirm'),
    );
  }
}
