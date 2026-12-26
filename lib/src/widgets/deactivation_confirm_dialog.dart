import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'illustration_confirm_dialog.dart';

/// 「申请注销账号」的二次确认弹窗：**微笑猫狗趴白色告示牌** + 文案 + 取消 / 确认注销。
///
/// 用户口径 2026-10-26（附 1254×1254 插画）：「点击申请注销账号的弹窗换成这个，注意里面
/// 的文字和按钮位置要对」——插画里的白色告示牌就是内容区：标题、说明与两枚按钮全部落在
/// 牌面之内，不压到猫咪狗狗的爪子、脸和星星。
///
/// 几何来自原图实测（换算到 900×900 画布）：牌面 x `0.0412..0.9562` /
/// y `0.3534..0.9779`。版式与「退出登录」那张共用 [PetIllustrationConfirmDialog]，
/// 插画、牌面矩形、按钮文案与 key 由这里给，几何算法只有一处。
///
/// 点「取消」/ 点遮罩 pop `false`，点「确认注销」pop `true`。
class DeactivationConfirmDialog extends StatelessWidget {
  const DeactivationConfirmDialog({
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
      cancelKey: const ValueKey('profile-deactivation-cancel'),
      confirmKey: const ValueKey('profile-deactivation-confirm'),
    );
  }
}
