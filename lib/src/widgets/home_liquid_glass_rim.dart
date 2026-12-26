import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 毛球小屋首页模块卡的**玻璃边**（soft glass 口径）。
///
/// 用户口径演进：
/// - 2026-10-08：白底上要看得出模块轮廓（当时靠一条暖棕发丝）；
/// - 2026-10-09（第一轮）：高光外面不能还有边框（暖棕发丝下线）；
/// - 2026-10-09（第二轮）：边框对齐 macOS 控制中心的液态玻璃（细湿边、无深色描边）；
/// - 2026-10-09（第三轮）：按设计稿加过「有色渐变边」——**第四轮已按用户口径下线**
///   （「边缘不需要用这个颜色，只是说参考」）；
/// - 2026-10-09（第四轮）：边框回到**无色**的柔光白边，玻璃质感对齐 soft glass 参考图；
/// - 2026-10-09（第五轮）：卡面改半透（见 `home_card_frame.dart`），边缘口径未动；
/// - 2026-10-09（第六轮）：**边缘亮度按方向变化**。用户口径（参考「MIDJOURNEY
///   SREF CODE」磨砂玻璃卡，并在三处圈出高光）：「红圈处会有高光，然后其他地方比较凝实，
///   我们 app 的四个边都是一样的，没有质感和层次」。
///   第四轮那条 `topLeft → bottomRight` 的线性渐变，四条边的亮度本来就接近，再加上
///   0.6 的高斯柔化，读出来就是「一圈均匀的淡描边」。那一轮改成：
///   **一条按方向明暗的细高光边 + 贴边一圈按方向加厚的厚度带**——上边最亮（右上角
///   最强）、左边次之、下边与右下明显收下去，而下半圈的玻璃同时更「凝实」。
/// - 2026-10-09（第七轮，本轮）：**那条高光边整体收淡到「玻璃自己的边」这一档**。
///   用户口径（同两张参考图对照）：「这个模块的边框，还是感觉多了一层白边」。
///   第六轮虽然把四条边做了明暗排序，但线本身仍是接近实白的一条（上边 100%、左边 95%、
///   下边 72%），在极光底上读出来就是**卡外面又套了一层白边**；参考图的边只有约
///   6% 的亮度差（199 vs 184），是玻璃边缘自己的一点点受光。本轮只动量级、不动结构：
///   线宽 1.5 → 1.2dp、柔化 0.35 → 0.6（打磨得更散）、整圈 alpha 收掉一半以上
///   （上边 100% → 45%、左边 95% → 28%、右下 45% → 8%），四角高光晕同步收掉一半左右。
///
/// 首页所有模块（宠物卡 / 一起长大 / 宫格入口卡 / 运动健康卡 / 快乐时光卡 / 饮水进食卡）
/// 共用这一份实现（AGENTS §56/§58），三层（全部画在内容之上）：
///
/// 1. **高光边**（[PetColors.homeGlassRimHighlight]）：一条打磨过的细白线，亮度按
///    **环绕方向**变化（第七轮口径：上边 45% → 左边 28% → 左下角 14% → 下边 8% →
///    右下角 8%），整圈不断线、不着色、不画深色描边——是「玻璃边自己受光」而不是
///    「卡外套了一圈白边」。
/// 2. **内缘厚度带**（[PetColors.homeGlassRimInnerEdge]）：裁到卡内、沿「外扩一圈」画的
///    模糊描边，只留卡内那一半——贴边一圈**更实**（同一深色，下半圈最实、上缘最淡），
///    玻璃因此有厚度；这也就是用户说的「其他地方比较凝实」。
/// 3. **四角高光晕**（[PetColors.homeGlassRimCornerBloom]）：同样裁到卡内，贴四角一小团
///    化开的柔光（右上角最亮），四条边的中点归零——参考图角上那道化开的亮。
///
/// 卡外投影**不在这里画**：仍由各卡自己的 `boxShadow` 负责。
///
/// 绘制在内容**之上**：满铺素材卡（宠物主体 / 海报 / 实拍照片）也必须露出这条边。
///
/// 打开/关闭由调用方决定：[HomeCardFrame] 在玻璃风格且卡面是玻璃时自动挂上，
/// 满铺插画卡（`glassSurface: false`）不挂——那张卡的边缘交给插画自己。
class HomeLiquidGlassRim extends StatelessWidget {
  const HomeLiquidGlassRim({
    required this.radius,
    this.highlight = PetColors.homeGlassRimHighlight,
    this.innerEdge = PetColors.homeGlassRimInnerEdge,
    this.cornerBloom = PetColors.homeGlassRimCornerBloom,
    this.innerShading = true,
    this.borderWidth = defaultBorderWidth,
    this.innerSpread = defaultInnerSpread,
    this.cornerBloomSpread = defaultCornerBloomSpread,
    super.key,
  });

  /// 边框线宽（逻辑像素），token 级固定值。
  ///
  /// soft glass 参考图的边是 1~2px 的白线，线宽取 1.2dp；线本身还带一点柔化。
  /// （2026-10-09 第七轮 1.5 → 1.2：线越细越像「玻璃的边」，越粗越像「套了一圈白边」。）
  static const double defaultBorderWidth = 1.2;

  /// 边框线的柔化半径（逻辑像素）：soft glass 的边是打磨过的，不是硬描边。
  ///
  /// 2026-10-09 第六轮 0.6 → 0.35：柔化太大时高光被摊平，四条边的明暗差会被糊掉
  /// （用户口径「没有质感和层次」的一半原因）。
  /// 2026-10-09 第七轮 0.35 → 0.6：明暗差这一条已经由「厚度带 + 四角晕」承担，边线
  /// 自己回到「打磨过」的散法——线本身收淡以后，硬边比软边更像一条描上去的白边。
  static const double edgeSoftness = 0.6;

  /// 内缘厚度带的扩散半径（逻辑像素）：越宽，玻璃的「厚度」越明显。
  ///
  /// 12 是**模块卡**的档位（卡面大、留白多，一圈 12dp 的厚度读得出玻璃）；
  /// 小控件（如 56dp 的宠物头像框）要显式传小值，否则一圈厚度带会糊满整枚。
  static const double defaultInnerSpread = 12;

  /// 四角高光晕的扩散半径（逻辑像素）：玻璃四角的受光比边集中，贴角一小团柔光。
  static const double defaultCornerBloomSpread = 5;

  /// 卡片圆角半径（与卡片本体一致）。
  final double radius;

  /// 高光边的方向剖面（扫掠渐变，顺时针一圈：0 = 右中 → 0.5 = 左中 → 0.75 = 上中）。
  final Gradient highlight;

  /// 贴边一圈厚度带的方向剖面（下半圈最实、上缘最淡）。
  final Gradient innerEdge;

  /// 四角高光晕的方向剖面（四角最亮、四条边中点收干净）。
  final Gradient cornerBloom;

  /// 是否画卡内的贴边层次（厚度带 + 四角高光晕，玻璃的厚度与受光）。满铺插画卡不需要。
  final bool innerShading;

  /// 边框线宽；0 = 不画。
  final double borderWidth;

  /// 内缘厚度带的扩散半径；0 = 不画（见 [defaultInnerSpread]）。
  final double innerSpread;

  /// 四角高光晕的扩散半径；0 = 不画。
  final double cornerBloomSpread;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: HomeLiquidGlassRimPainter(
            radius: radius,
            highlight: highlight,
            innerEdge: innerEdge,
            cornerBloom: cornerBloom,
            innerShading: innerShading,
            borderWidth: borderWidth,
            innerSpread: innerSpread,
            cornerBloomSpread: cornerBloomSpread,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

/// [HomeLiquidGlassRim] 的绘制实现（见组件注释的三层说明）。
///
/// 三层都用 `SweepGradient`：扫掠以**卡片中心**为圆心，色标 0 / 0.25 / 0.5 / 0.75
/// 正对右中 / 下中 / 左中 / 上中，于是「同一个渐变」就给出了沿边缘一圈的明暗剖面
/// ——四角与四条边自然亮度不同，又不会有分段绘制的接缝。
class HomeLiquidGlassRimPainter extends CustomPainter {
  const HomeLiquidGlassRimPainter({
    required this.radius,
    required this.highlight,
    required this.innerEdge,
    required this.cornerBloom,
    required this.innerShading,
    required this.borderWidth,
    required this.innerSpread,
    this.cornerBloomSpread = HomeLiquidGlassRim.defaultCornerBloomSpread,
  });

  final double radius;
  final Gradient highlight;
  final Gradient innerEdge;
  final Gradient cornerBloom;
  final bool innerShading;

  /// 边框的线宽（逻辑像素）；0 = 不画。
  final double borderWidth;
  final double innerSpread;

  /// 四角高光晕的扩散半径（逻辑像素）；0 = 不画。
  final double cornerBloomSpread;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    // 内缘厚度带：裁到卡内，沿外扩一圈的圆角路径画高斯模糊描边，卡外那半边被裁掉，
    // 留下的是贴住内缘的一圈——贴边一圈更实（下半圈最实、上缘最淡），玻璃因此有厚度。
    if (innerShading && innerSpread > 0) {
      canvas.save();
      canvas.clipRRect(rrect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.inflate(innerSpread),
          Radius.circular(radius + innerSpread),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = innerSpread * 2
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, innerSpread)
          ..shader = innerEdge.createShader(rect),
      );
      canvas.restore();
    }

    // 四角高光晕：同样裁到卡内，贴四角一小团**柔光**（上两个角最亮、右上角最集中）。
    // 参考图的角上除了一条细线，还有一圈化开的亮——用户圈出的那三处高光主要就是它。
    if (innerShading && cornerBloomSpread > 0) {
      canvas.save();
      canvas.clipRRect(rrect);
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cornerBloomSpread * 2
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, cornerBloomSpread)
          ..shader = cornerBloom.createShader(rect),
      );
      canvas.restore();
    }

    // 高光边：贴住卡外沿的一条**打磨过的白线**，亮度跟着方向走（上最亮、左下角次之、
    // 下与右下收下去），整圈不断线，也不画任何深色描边；线本身带一点点高斯柔化，
    // 读起来是玻璃的反光边。画在厚度带与角晕**之上**，是被光打亮的那条边。
    // 2026-10-09 第七轮：这条线的 alpha 已整体收掉一半以上（见 pet_tokens 那一组），
    // 它现在是「玻璃边缘的一点点受光」，不再是卡外面套着的一圈白描边。
    if (borderWidth > 0) {
      final inset = borderWidth / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.deflate(inset),
          Radius.circular(math.max(radius - inset, 0)),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth
          ..maskFilter = const MaskFilter.blur(
            BlurStyle.normal,
            HomeLiquidGlassRim.edgeSoftness,
          )
          ..shader = highlight.createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(covariant HomeLiquidGlassRimPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.highlight != highlight ||
      oldDelegate.innerEdge != innerEdge ||
      oldDelegate.cornerBloom != cornerBloom ||
      oldDelegate.innerShading != innerShading ||
      oldDelegate.borderWidth != borderWidth ||
      oldDelegate.innerSpread != innerSpread ||
      oldDelegate.cornerBloomSpread != cornerBloomSpread;
}
