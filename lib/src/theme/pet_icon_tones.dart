import 'package:flutter/material.dart';

import 'pet_tokens.dart';

/// 一枚语义图标「浅色圆角底 + 同色深图形」的配色对。
///
/// 深色图形对各自浅底与白卡都保持 ≥ 4.5:1 对比度，供入口、功能盘与菜单图标
/// 共用；不要把这里的颜色当成状态色（正常 / 异常仍走语义状态色）。
@immutable
final class PetIconTone {
  const PetIconTone({required this.soft, required this.deep});

  /// 圆角底浅色。
  final Color soft;

  /// 压在浅底上的图形色。
  final Color deep;
}

/// 全 App 语义图标的浅底 / 深图形色板。
///
/// 橙 / 绿 / 蓝 / 紫沿用毛球小屋快捷入口既有的四配色；琥珀用于计划、提醒与
/// 订单类入口；中性灰用于设置、协议等次要项。
abstract final class PetIconTones {
  static const orange = PetIconTone(
    soft: PetColors.homeQuickGuideSoft,
    deep: PetColors.homeQuickGuideDeep,
  );

  static const green = PetIconTone(
    soft: PetColors.homeQuickEatSoft,
    deep: PetColors.homeQuickEatDeep,
  );

  static const blue = PetIconTone(
    soft: PetColors.homeQuickPolicySoft,
    deep: PetColors.homeQuickPolicyDeep,
  );

  static const violet = PetIconTone(
    soft: PetColors.homeQuickBreedSoft,
    deep: PetColors.homeQuickBreedDeep,
  );

  static const amber = PetIconTone(
    soft: Color(0xFFFEF3C7),
    deep: Color(0xFFB45309),
  );

  static const stone = PetIconTone(
    soft: Color(0xFFF3F4F6),
    deep: Color(0xFF4B5563),
  );
}
