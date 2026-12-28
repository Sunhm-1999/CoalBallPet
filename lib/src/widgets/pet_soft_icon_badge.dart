import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../theme/pet_icon_tones.dart';
import '../theme/pet_tokens.dart';

/// 平色「浅色圆角底 + 同色深图形」图标徽章。
///
/// 首页快捷入口、设备常用功能盘与「我的」页菜单共用同一结构：底色只取
/// [PetIconTone.soft]，图形取 [PetIconTone.deep]；没有渐变、描边或投影。
/// 调用点只决定尺寸与色板，不各写一套圆角方块。
class PetSoftIconBadge extends StatelessWidget {
  const PetSoftIconBadge({
    required this.tone,
    this.icon,
    this.vector,
    this.size = 40,
    this.glyphSize = 22,
    this.radius = PetRadius.sm,
    super.key,
  }) : assert(
         (icon == null ? 1 : 0) + (vector == null ? 1 : 0) == 1,
         'PetSoftIconBadge: icon / vector 必须二选一',
       );

  /// 浅底与深图形配色。
  final PetIconTone tone;

  /// Material / Lucide 字体系图标；与 [vector] 二选一。
  final IconData? icon;

  /// flutter_miuix 矢量图标；与 [icon] 二选一。
  final MiuixVectorIcon? vector;

  /// 底板边长（布局占位）。
  final double size;

  /// 图形边长。
  final double glyphSize;

  /// 底板圆角。
  final double radius;

  @override
  Widget build(BuildContext context) {
    final IconData? glyphIcon = icon;
    final MiuixVectorIcon? glyphVector = vector;
    final Widget glyph = glyphIcon != null
        ? Icon(glyphIcon, size: glyphSize, color: tone.deep)
        : MiuixIcon(vector: glyphVector, size: glyphSize, tint: tone.deep);
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tone.soft,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Center(child: glyph),
      ),
    );
  }
}
