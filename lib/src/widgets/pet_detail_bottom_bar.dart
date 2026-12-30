import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_footer_safe_area.dart';

/// 详情页底部**贴底的圆角卡片条**。
///
/// 用户口径 2026-10-29：「所有消息详情底部的红色按钮改为在一个底部的导航栏卡片里面，
/// 导航栏要有圆角，然后没有上描边」→「底部导航栏要贴底呀，左右也是拉伸到页面左右的」
/// ——一条**贴底、左右贴满页面**的圆角卡片条：只圆上沿两角（下沿与屏幕底齐平），
/// 安全区折进卡片内边距，卡片本身只有圆角 + 朝上的淡暖影，**不画上描边**
/// （不做 `Border(top:)` 那条线）。
///
/// 安全区只在本组件内补一次，卡片下沿永远与屏幕底齐平。
class PetDetailBottomBar extends StatelessWidget {
  const PetDetailBottomBar({required this.child, this.padding, super.key});

  final Widget child;

  /// 内容内边距；**底部安全区由本组件统一追加**，调用方不要再加一次。
  ///
  /// 默认是详情页那一档（左右 16 / 上下 12）；调用方也可按自己的页面栅格覆盖。
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final safeBottom = petFooterSafeBottom(context);
    final contentPadding =
        padding ??
        const EdgeInsets.fromLTRB(
          PetSpacing.s4,
          PetSpacing.s3,
          PetSpacing.s4,
          PetSpacing.s3,
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: PetColors.taskSkinSurface,
        // 贴底条只圆上沿：下沿与屏幕底齐平，再给整圈圆角会露出背景的两个小三角。
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(PetRadius.card),
        ),
        boxShadow: PetShadows.bottomBarUp,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          contentPadding.left,
          contentPadding.top,
          contentPadding.right,
          contentPadding.bottom + safeBottom,
        ),
        child: child,
      ),
    );
  }
}
