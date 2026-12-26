import 'package:flutter/material.dart';

import '../profile/profile_messages.dart';
import 'pet_weight_picker.dart';

/// 「我的」宠物详情页的**体重选择弹层**（2026-10-23）。
///
/// 用户口径：「我的宠物页面没有对应加体重选项呢，创建宠物档案页都加了」，随后确认
/// 「两处体重弹窗要一样」——所以这里**不自己画版式**，直接复用创建宠物档案页同一个
/// [PetWeightPickerPanel]（标题 17 / 滚轮 210 / 圆角 30 / 「确定」46），只由
/// `showModalBottomSheet` 提供遮罩与出入场。
///
/// 返回值是选中的千克数；点遮罩 / 叉号返回 `null`（不改值）。
class PetWeightSheet extends StatelessWidget {
  const PetWeightSheet({
    required this.initial,
    required this.safeBottom,
    required this.messages,
    super.key,
  });

  /// 已选的体重（`null` = 还没选 → 滚轮停在共享默认档 5.0 kg；调用方一般会先填好
  /// 物种默认值，见 `petDefaultWeightKg`）。
  final double? initial;
  final double safeBottom;
  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return PetWeightPickerPanel(
      panelKey: const ValueKey('profile-pet-weight-sheet'),
      closeKey: const ValueKey('profile-pet-weight-close'),
      confirmKey: const ValueKey('profile-pet-weight-confirm'),
      selectedKg: initial,
      safeBottom: safeBottom,
      title: messages.selectWeightLabel,
      confirmLabel: messages.confirmLabel,
      onClose: () => Navigator.pop(context),
      onConfirmed: (kilograms) => Navigator.pop(context, kilograms),
    );
  }
}
