import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'illustration_confirm_dialog.dart';

/// 「退出登录」的二次确认弹窗：**猫咪 + 狗狗探头趴在白色告示牌上**的插画
/// + 标题 / 说明 / 取消 / 确认退出。
///
/// 用户口径 2026-10-26（附 1254×1254 插画）：「点击退出登录的弹窗使用这个，注意里面的
/// 文案和按钮要针对白色卡片位置、大小适配一下」——与「申请注销账号」那张共用
/// [PetIllustrationConfirmDialog]：插画、牌面矩形、按钮文案与 key 由这里给，几何算法
/// 只有一处（内容区落在牌面之内、离圆角足够远）。
///
/// 牌面矩形已抽到 `illustration_confirm_dialog.dart` 的
/// [kPetConfirmBoardCardRect]（同一张插画的几个弹窗共用一份）。
///
/// 点「取消」/ 点遮罩 pop `false`，点「确认退出」pop `true`。
class LogoutConfirmDialog extends StatelessWidget {
  const LogoutConfirmDialog({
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
      imageAsset: PetAssets.petConfirmBoardCard,
      cardRect: kPetConfirmBoardCardRect,
      title: title,
      message: message,
      cancelLabel: cancelLabel,
      confirmLabel: confirmLabel,
      cancelKey: const ValueKey('profile-logout-cancel'),
      confirmKey: const ValueKey('profile-logout-confirm'),
    );
  }
}
