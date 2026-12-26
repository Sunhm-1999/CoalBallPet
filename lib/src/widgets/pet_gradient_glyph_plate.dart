import 'package:flutter/material.dart';

import '../theme/gradient_icon_tokens.dart';

/// 把**任意一份已有的矢量图形**套成「实色渐变底板 + 单色负形图形」的图标块。
///
/// 用户口径 2026-12：「app 内所有能见的图标，什么底栏的、分签的，都改成实色渐变扁平，
/// 图形层叫单色负形图形」。字形图标走 `ComicIcon`（它自己就会铺底板），而工程里还有一批
/// **自绘矢量图形**（安全围栏、设备类型图标、空态图形、日记页那几枚小符号……），它们各自
/// 是 `CustomPainter`，内部把颜色写死成各种深浅——逐份改内部配色既慢、又容易漏。
///
/// 本组件因此只做两件事：
/// 1. **底板**：按 [PetGradientIcons] 的几何与色值画一层实色渐变圆角方块；
/// 2. **图形层**：用 [ColorFilter.mode] + [BlendMode.srcIn] 把 [glyph] 的**所有颜色
///    统一压成** [PetGradientIcons.knockout]（只保留 alpha），于是任意多色 / 多深浅的
///    旧图形都会自动变成「一种颜色的负形」——原图形里的留白、笔画粗细、比例一行不动。
///
/// 因此调用点只需要「原来是 `Color` 参数的地方改传底板基色」，不必重画几何。
class PetGradientGlyphPlate extends StatelessWidget {
  const PetGradientGlyphPlate({
    required this.face,
    required this.glyph,
    this.size = 52,
    this.glyphScale = PetGradientIcons.glyphScale,
    this.plateRadiusRatio = PetGradientIcons.plateRadiusRatio,
    super.key,
  });

  /// 底板基色（渐变的亮端朝白抬、暗端朝黑压，全部由 [PetGradientIcons] 算）。
  final Color face;

  /// 要当负形画的矢量图形；按父级给的方形约束**铺满**（`CustomPaint` 通常如此）。
  final Widget glyph;

  /// 整枚图标的边长（含底板外的呼吸边，底板按 [PetGradientIcons.plateInsetRatio] 内缩）。
  final double size;

  /// 图形边长占底板边长的比例。
  final double glyphScale;

  /// 底板圆角占底板边长的比例。
  final double plateRadiusRatio;

  @override
  Widget build(BuildContext context) {
    final double plateSize = PetGradientIcons.plateSize(size);
    final double radius = plateSize * plateRadiusRatio;
    final double innerSize = plateSize * glyphScale;
    return SizedBox.square(
      dimension: size,
      child: Center(
        child: SizedBox.square(
          dimension: plateSize,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: PetGradientIcons.gradient(face),
              borderRadius: BorderRadius.circular(radius),
            ),
            child: Center(
              child: SizedBox.square(
                dimension: innerSize,
                child: ColorFiltered(
                  colorFilter: const ColorFilter.mode(
                    PetGradientIcons.knockout,
                    BlendMode.srcIn,
                  ),
                  child: glyph,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
