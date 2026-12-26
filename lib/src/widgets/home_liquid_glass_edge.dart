import 'package:flutter/material.dart';

import '../theme/pet_home_liquid_glass_tokens.dart';
import '../theme/pet_tokens.dart';
import 'home_liquid_glass_rim.dart';

/// 全局「液态玻璃边框 + 1dp 外轮廓」卡片样式共用的边框层。
///
/// 标准见根目录 `DESIGN.md` 第 4 节。卡面本身仍是 [PetColors.surface] 白色，
/// 不铺极光、不染色、不做背景模糊；这里只画共享的 [HomeLiquidGlassRim]
/// （高光边、内缘厚度带、四角高光晕）和压在其上的 1dp 中性细线。
class HomeLiquidGlassEdge extends StatelessWidget {
  const HomeLiquidGlassEdge({
    required this.radius,
    required this.material,
    super.key,
  });

  /// 卡片圆角（与 `HomeCardFrame.radius` 一致）。
  final double radius;

  /// 标准边框材质；唯一预设见 [PetHomeLiquidGlass.standard]。
  final HomeLiquidGlassMaterial material;

  @override
  Widget build(BuildContext context) {
    final outlineColor = material.outlineColor;
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned.fill(
            child: HomeLiquidGlassRim(
              radius: radius,
              highlight: material.rimHighlight,
              innerEdge: material.rimInnerEdge,
              cornerBloom: material.rimCornerBloom,
              borderWidth: material.rimBorderWidth,
              innerSpread: material.rimInnerSpread,
              cornerBloomSpread: material.rimCornerBloomSpread,
            ),
          ),
          if (outlineColor != null)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radius),
                  border: Border.all(
                    color: outlineColor,
                    width: material.outlineWidth,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
