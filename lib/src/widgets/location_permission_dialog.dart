import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'illustration_confirm_dialog.dart';

/// 定位权限 / 定位服务引导的二次确认弹窗。
///
/// 用户口径 2026-11-10（逐字）：「需要定位权限的弹窗改为现在使用的较多的那种宠物卡片
/// 弹窗卡片，然后文案和按钮你要在卡片里适配好位置、大小」——版式直接复用全 App 用得
/// 最多的 [PetIllustrationConfirmDialog]（与「申请注销账号」「取消订单」同一张微笑猫狗
/// 趴白色告示牌插画、同一块牌面 [kDeactivationBoardCardRect]）：
///
/// * 标题 18 号居中落在牌面上部；
/// * 说明 12 号居中，中文两行、英文三行都放得下（可滚动兜底）；
/// * 「暂不 / 去设置」两枚**等宽** 42dp 胶囊按钮固定贴牌面底部。
///
/// 点「暂不」/ 点遮罩 pop `false`，点「去设置」pop `true`。
class LocationPermissionDialog extends StatelessWidget {
  const LocationPermissionDialog({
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
      // 牌面内侧可用宽约 246dp：中文说明两行、英文三行都能放下，超长时在牌面内滚动，
      // 两枚按钮仍固定贴底（与福利中心「确认兑换」同一口径）。
      scrollableBody: true,
      cancelKey: const ValueKey('activity-location-permission-cancel'),
      confirmKey: const ValueKey('activity-location-permission-confirm'),
    );
  }
}
