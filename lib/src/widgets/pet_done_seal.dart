import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';

/// 「已经办完」的完成封章（HTML `.done-seal`）：30dp 成功绿圆球 + 白勾，进场带一次回弹。
///
/// 同一种「今天已经办完」状态统一使用这一枚完成封章
/// （AGENTS §56 / §58：同构的完成态只写一次）。
///
/// 尺寸、渐变、落影与回弹曲线一律沿用原实现：外框仍占
/// [PetSizes.touchTarget] 高（与行尾芯片同一档，换状态时行高不跳），30dp 圆球在格子里
/// 垂直居中。封章是**状态**不是按钮：不可点、不播按压反馈；读屏口径由所在卡片的语义
/// 标签给出（视觉元素本身不再重复念一遍）。
///
/// 2026-10-28 用户口径（附 2x 截图圈出球体顶部）：「这会完成的图标为什么有一条横向」——
/// 原先照搬 HTML `.done-seal` 的 `inset 0 1px 0 rgba(255,255,255,.35)`，在 Flutter 里画的
/// 是一枚 20dp 宽、1dp 高、方角的实心矩形：没有 CSS 的圆角裁剪，两端又落在球外（白叠白看不见），
/// 2x 下只剩中间一截被弦宽截断的亮条，读成一条硬横线。该高光已整段删除，球面只留
/// 左上→右下渐变与落影。
class PetDoneSeal extends StatelessWidget {
  const PetDoneSeal({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: PetSizes.touchTarget,
      child: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.55, end: 1),
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutBack,
          builder: (context, value, child) =>
              Transform.scale(scale: value, child: child),
          child: Container(
            width: _size,
            height: _size,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[PetColors.dailySealStart, PetColors.success],
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: PetColors.dailySealShadow,
                  offset: Offset(0, 5),
                  blurRadius: 12,
                ),
              ],
            ),
            child: const Icon(
              LucideIcons.check,
              size: PetIconSize.inline,
              color: PetColors.onCoral,
            ),
          ),
        ),
      ),
    );
  }

  static const double _size = 30;
}
