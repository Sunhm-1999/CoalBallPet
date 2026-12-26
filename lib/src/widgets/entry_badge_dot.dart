import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 首页宠物卡竖排入口徽标右上角的提醒红点。
///
/// 与签到入口「未签到」红点共用同一视觉：14×14 danger 圆点、白色描边与
/// 浅色光晕，挂在 30×30 徽标右上角（top: -3 / right: -3）。调用方需把本
/// 组件放在 `Stack(clipBehavior: Clip.none)` 内，并在徽标外层为红点预留
/// 顶部 8px 内边距，避免被入口按钮的圆角裁剪。
///
/// 2026-10-23：小屋装扮「礼包」Tab 的红点也复用这一枚。那枚红点挂在 44dp 宽 /
/// 64dp 高的分类格上，且父级是**会裁剪**的横向滚动条，所以 [top] / [right] 允许传
/// 非负值把圆点收进 Tab 圆角内，[size] 也可以按 22dp 的小图标收一档；
/// 默认值与首页角标完全一致，既有调用方一行未改。
class EntryBadgeDot extends StatelessWidget {
  const EntryBadgeDot({
    this.top = -3,
    this.right = -3,
    this.size = 14,
    super.key,
  });

  /// 相对父 [Stack] 右上角的内缩 / 外溢偏移（dp）。
  ///
  /// 默认 `-3 / -3` = 溢出面片外一档（首页入口角标的既有挂法）；挂在会被裁剪的
  /// 父级里（如横向滚动条）时传非负值，圆点落在面片轮廓内。
  final double top;
  final double right;

  /// 圆点直径（dp）：入口角标 14；分类 Tab 这种 22dp 小图标的目标收一档。
  final double size;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      right: right,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: PetColors.danger,
          shape: BoxShape.circle,
          border: const Border.fromBorderSide(
            BorderSide(color: PetColors.surface, width: 2),
          ),
          boxShadow: [
            BoxShadow(
              color: PetColors.danger.withValues(alpha: 0.35),
              blurRadius: 5,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: SizedBox.square(dimension: size),
      ),
    );
  }
}
