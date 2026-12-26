import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_footer_safe_area.dart';

/// 详情页底部**贴底的圆角卡片条**（消息详情 / 每日必做详情共用）。
///
/// 用户口径 2026-10-29：「所有消息详情底部的红色按钮改为在一个底部的导航栏卡片里面，
/// 导航栏要有圆角，然后没有上描边」→「底部导航栏要贴底呀，左右也是拉伸到页面左右的」
/// ——一条**贴底、左右贴满页面**的圆角卡片条：只圆上沿两角（下沿与屏幕底齐平），
/// 安全区折进卡片内边距，卡片本身只有圆角 + 朝上的淡暖影，**不画上描边**
/// （不做 `Border(top:)` 那条线）。
///
/// 同日晚些时候「点击查看今日任务进入的页面底部的按钮改为一样的，带底部导航栏的」——
/// 每日必做详情页也换成这一条，两处只保留这一份实现（AGENTS §58）。
///
/// 2026-11-19 动作学习课程页也接这一条（原先自己画了一份同样的「贴底卡片条」）：
/// 那次一并暴露了「底栏没有真正贴底」的来源——安全区被外面又垫了一层，底栏被抬到
/// Home Indicator 上方，那条缝里还能看到正在滚的内容。现在安全区只在本组件内补一次，
/// 卡片下沿永远与屏幕底齐平。
class PetDetailBottomBar extends StatelessWidget {
  const PetDetailBottomBar({required this.child, this.padding, super.key});

  final Widget child;

  /// 内容内边距；**底部安全区由本组件统一追加**，调用方不要再加一次。
  ///
  /// 默认是详情页那一档（左右 16 / 上下 12）；动作学习课程页沿用自己那一套
  /// 20 gutter / 上下 8，以便与页面上方的卡片左缘对齐。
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
