import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'pet_tokens.dart';

/// 全局「液态玻璃边框 + 1dp 外轮廓」卡片样式的共享材质描述。
///
/// 规则见根目录 `DESIGN.md` 第 4 节。所有参数只在这里定义一次：卡面保持
/// [PetColors.surface] 纯白，不加极光、tint、gloss、背景模糊或彩色阴影；
/// 外层只由共享的 `HomeLiquidGlassEdge` 绘制中性高光边、内缘厚度带、四角
/// 高光晕与 1dp 中性外轮廓线。
@immutable
class HomeLiquidGlassMaterial {
  const HomeLiquidGlassMaterial({
    required this.rimHighlight,
    required this.rimInnerEdge,
    required this.rimCornerBloom,
    required this.rimBorderWidth,
    required this.rimInnerSpread,
    required this.rimCornerBloomSpread,
    this.outlineColor,
    this.outlineWidth = 1,
  });

  /// 高光边的方向剖面（传给共享的 `HomeLiquidGlassRim`）。
  final Gradient rimHighlight;

  /// 内缘厚度带的方向剖面。
  final Gradient rimInnerEdge;

  /// 四角高光晕的方向剖面。
  final Gradient rimCornerBloom;

  /// 高光边线宽（逻辑像素）。
  final double rimBorderWidth;

  /// 内缘厚度带的扩散半径（逻辑像素）。
  final double rimInnerSpread;

  /// 四角高光晕的扩散半径（逻辑像素）。
  final double rimCornerBloomSpread;

  /// 可选的外轮廓细线颜色（画在液态玻璃边之上，不改 rim 本身参数）。
  final Color? outlineColor;

  /// 外轮廓细线线宽（逻辑像素）。
  final double outlineWidth;
}

/// 全局标准液态玻璃边框卡片的唯一 token 入口。
///
/// 只保留规范化后的 [standard]；试验标签与候选材质已一并移除。
/// 后续所有卡片统一时直接引用 [standard]，不要复制材质参数。
abstract final class PetHomeLiquidGlass {
  /// 原卡面 1dp 外描边让出的内容内缩。边框只画在外圈，内容仍按原 1dp
  /// 内缩，避免换样式后文字/图片的约束发生细微漂移。
  static const double contentInset = 1;

  /// 全局标准：白底液态玻璃边框 + 1dp 中性外轮廓细线。
  ///
  /// 使用的 rim 剖面是现成的纯白 / 中性灰 token，没有任何色相；卡面保持
  /// `PetColors.surface`，不铺背景模糊或染色。
  static const HomeLiquidGlassMaterial standard = HomeLiquidGlassMaterial(
    rimHighlight: PetColors.homePetCardRimHighlight,
    rimInnerEdge: _standardRimInnerEdge,
    rimCornerBloom: PetColors.homePetCardRimCornerBloom,
    rimBorderWidth: 1.4,
    rimInnerSpread: 7,
    rimCornerBloomSpread: 4,
    outlineColor: PetColors.surfaceBorder,
    outlineWidth: 1,
  );

  /// 标准内缘厚度剖面：只有中性灰的透明度变化，下缘 / 右下稍厚、上缘更淡。
  static const SweepGradient _standardRimInnerEdge = SweepGradient(
    colors: <Color>[
      Color(0x24171717),
      Color(0x30171717),
      Color(0x30171717),
      Color(0x24171717),
      Color(0x1A171717),
      Color(0x1A171717),
      Color(0x14171717),
      Color(0x1A171717),
      Color(0x24171717),
    ],
    stops: <double>[0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1],
  );
}
