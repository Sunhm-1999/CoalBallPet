// 定向光边：全 App **唯一**一份「iPhone 那种高级感的边」（AGENTS §56/§58）。
//
// 高级感来自**光路与倒角**，不来自换色。一圈均匀描边（尤其整圈白光）读起来是廉价塑料；
// 真正的边是：**两段独立的光**——
//   ① 顶部靠右：从右上角附近向左渐隐（覆盖上边约 35%~45%）；
//   ② 左侧上段：从左上角附近向下渐隐（覆盖左边约 30%~40%）；
// 两段各自一条 1dp 发丝渐变描边（独立 Path + 独立 LinearGradient shader），都往圆角里绕
// [cornerWrap] × 90°，于是光读起来是「抛光倒角接住了一下」，而不是一条贴在边上的直线；
// 其余边**只留一条极弱暗边**（下缘 / 右侧），绝不整圈发光。再补两层克制的光：
// 贴边内侧的**轻微内发光** + 调用方自己挂的**柔和外发光**。
//
// 两个使用方（这一份是它们共用的实现）：
// - 宠物头像框 `pet_avatar_frame.dart` 的抛光档：它自己画环带 / 霜面 / 内接缝，只调用本文件的
//   [paintDirectedEdgeLight] 画这两段光与暗边（内发光裁到环带里）；
// - 毛球余额胶囊 `points_balance_capsule.dart`：直接叠一层 [PetDirectedEdgeLight]。
//
// **颜色规则**（与用户口径一字不差）：所有高光 / 内发光 / 暗边都由调用方从**元素原色**派生
// ——原色偏暗就提高明度做反光（不掺白），原色偏亮就降低透明度做边缘光（不换冷色），
// 本文件不认识任何色值，只认调用方传进来的三个颜色。

import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 在 [canvas] 上画一层定向光边（函数形态：供已有自绘 painter 复用，不必再起一层控件）。
///
/// 图层顺序：**暗边 → 内发光 → 两段发丝光**。
///
/// - [radius]：外框圆角（光沿它绕倒角）。
/// - [topLight] / [leftLight]：两段光的亮端颜色（由元素原色派生）。
/// - [shade]：没被光扫到的下缘 / 右侧那条极弱暗边的颜色（**自带 alpha**）。
/// - [topLightLength] / [leftLightLength]：两段光各占对应边的比例。
/// - [strength]：整体强度（0 = 只画环带本体；底栏「边光收暗」就是靠它）。
/// - [glow]：内发光开关。
/// - [outerInset]：外沿相对本盒子的位置（0 = 贴盒子边；负数 = 向外扩，头像框环带会溢出）。
/// - [innerGlowWidth]：内发光线宽（调用方按自己的环带 / 边宽算好传进来）。
/// - [glowClip]：内发光的裁剪路径（头像框传环带；null = 不裁）。
/// - [minStraightRun]：高光在直边上至少要占到的长度（小尺寸上圆角会吃掉大半段光）。
/// - [cornerWrap]：两段光各绕圆角多少（× 90°）。
void paintDirectedEdgeLight(
  Canvas canvas,
  Size size, {
  required double radius,
  required Color topLight,
  required Color leftLight,
  required Color shade,
  required double topLightLength,
  required double leftLightLength,
  double strength = 1,
  bool glow = true,
  double hairlineWidth = 1,
  double hairlineBlur = 0.3,
  double innerGlowWidth = 2.4,
  double innerGlowBlur = 1.6,
  double innerGlowAlpha = 0.40,
  double shadeWidth = 1,
  double shadeSoftness = 0.8,
  double outerInset = 0,
  Path? glowClip,
  double minStraightRun = 3,
  double cornerWrap = 0.26,
}) {
  if (size.isEmpty) return;
  final light = strength.clamp(0.0, 1.0);
  final rect = Offset.zero & size;
  final outer = _outline(size, outerInset, radius);

  // ① 极弱暗边：沿外沿一条「上透明 → 下压深」的柔描边，裁在框内（只留贴着边的那半条）。
  //    它负责给没被光扫到的那几边一点厚度——不是描边，更不是发光。
  canvas.save();
  canvas.clipPath(outer);
  canvas.drawPath(
    _outline(size, outerInset + shadeWidth / 2, radius),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = shadeWidth
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadeSoftness)
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          shade.withValues(alpha: 0),
          shade.withValues(alpha: shade.a * light),
        ],
        stops: const <double>[0.34, 1],
      ).createShader(rect),
  );
  canvas.restore();

  // ② 两段定向光：发丝描边（1dp）+ 同源内发光（更宽更糊、更淡）。
  //    发丝贴外沿、内发光贴发丝内侧；两段的渐变方向相反——一段向左走、一段向下走。
  final coreDeflate = outerInset + hairlineWidth / 2;
  final glowDeflate = outerInset + hairlineWidth + innerGlowWidth / 2;
  if (glow) {
    canvas.save();
    if (glowClip != null) canvas.clipPath(glowClip);
    _strokeLight(
      canvas,
      directedEdgePath(
        size,
        radius: radius,
        deflate: glowDeflate,
        top: true,
        lightLength: topLightLength,
        minStraightRun: minStraightRun,
        cornerWrap: cornerWrap,
      ),
      color: topLight,
      from: Alignment.centerRight,
      to: Alignment.centerLeft,
      width: innerGlowWidth,
      blur: innerGlowBlur,
      alpha: light * innerGlowAlpha,
    );
    _strokeLight(
      canvas,
      directedEdgePath(
        size,
        radius: radius,
        deflate: glowDeflate,
        top: false,
        lightLength: leftLightLength,
        minStraightRun: minStraightRun,
        cornerWrap: cornerWrap,
      ),
      color: leftLight,
      from: Alignment.topCenter,
      to: Alignment.bottomCenter,
      width: innerGlowWidth,
      blur: innerGlowBlur,
      alpha: light * innerGlowAlpha,
    );
    canvas.restore();
  }
  _strokeLight(
    canvas,
    directedEdgePath(
      size,
      radius: radius,
      deflate: coreDeflate,
      top: true,
      lightLength: topLightLength,
      minStraightRun: minStraightRun,
      cornerWrap: cornerWrap,
    ),
    color: topLight,
    from: Alignment.centerRight,
    to: Alignment.centerLeft,
    width: hairlineWidth,
    blur: hairlineBlur,
    alpha: light,
  );
  _strokeLight(
    canvas,
    directedEdgePath(
      size,
      radius: radius,
      deflate: coreDeflate,
      top: false,
      lightLength: leftLightLength,
      minStraightRun: minStraightRun,
      cornerWrap: cornerWrap,
    ),
    color: leftLight,
    from: Alignment.topCenter,
    to: Alignment.bottomCenter,
    width: hairlineWidth,
    blur: hairlineBlur,
    alpha: light,
  );
}

/// 光在**亮端平台的占比**（0.38 ≈ 前 38% 保持接近满亮，之后渐隐到 0）。
///
/// 两段直落会让整条光读成一片「抹开的渐变」；有平台才有「抛光金属接住一条光、
/// 往一侧收掉」的质感，也才对得上「从右上角附近**向左渐隐**」——渐隐是那一段的尾巴。
const double directedEdgePlateau = 0.38;

/// 取**一段**光的路径（[top] = 顶部靠右那一段，否则左侧上段那一段）。
///
/// 两段都是「直边 + 往圆角里绕 [cornerWrap] × 90°」：高光最亮的一点因此落在倒角肩上。
Path directedEdgePath(
  Size size, {
  required double radius,
  required double deflate,
  required bool top,
  required double lightLength,
  double minStraightRun = 3,
  double cornerWrap = 0.26,
}) {
  final rect = (Offset.zero & size).inflate(-deflate);
  final r = math.max(radius - deflate, 0.0);
  final wrap = math.pi * cornerWrap;
  if (top) {
    final tangentX = rect.right - r;
    final startX = math.min(
      tangentX - minStraightRun,
      rect.right - rect.width * lightLength,
    );
    final path = Path()..moveTo(startX, rect.top);
    if (r > 0 && wrap > 0) {
      path.arcTo(
        Rect.fromCircle(center: Offset(tangentX, rect.top + r), radius: r),
        -math.pi / 2,
        wrap,
        false,
      );
    } else {
      path.lineTo(rect.right, rect.top);
    }
    return path;
  }
  final endY = math.max(
    rect.top + rect.height * lightLength,
    rect.top + r + minStraightRun,
  );
  final path = Path();
  if (r > 0 && wrap > 0) {
    final center = Offset(rect.left + r, rect.top + r);
    path
      ..moveTo(
        center.dx + r * math.cos(math.pi + wrap),
        center.dy + r * math.sin(math.pi + wrap),
      )
      ..arcTo(
        Rect.fromCircle(center: center, radius: r),
        math.pi + wrap,
        -wrap,
        false,
      );
  } else {
    path.moveTo(rect.left, rect.top);
  }
  path.lineTo(rect.left, endY);
  return path;
}

/// 一段光的**发丝渐变描边**：沿路径方向的 LinearGradient（亮端 → 同色透明）。
///
/// 收尾色取**同色相 alpha = 0**（不是 `Colors.transparent`）：非预乘 sRGB 插值时
/// 0x00000000 会渗出灰调，把高光尾部染脏。
void _strokeLight(
  Canvas canvas,
  Path path, {
  required Color color,
  required Alignment from,
  required Alignment to,
  required double width,
  required double blur,
  required double alpha,
}) {
  if (alpha <= 0) return;
  final bounds = path.getBounds();
  if (bounds.isEmpty) return;
  final peak = color.withValues(alpha: color.a * alpha);
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur)
      ..shader = LinearGradient(
        begin: from,
        end: to,
        colors: <Color>[
          peak,
          peak,
          color.withValues(alpha: color.a * alpha * 0.55),
          color.withValues(alpha: 0),
        ],
        stops: const <double>[0, directedEdgePlateau, 0.72, 1],
      ).createShader(bounds),
  );
}

/// 按 [deflate] 取一条圆角矩形轮廓（正数向内收，负数向外扩）。
Path _outline(Size size, double deflate, double radius) {
  final rect = (Offset.zero & size).inflate(-deflate);
  return Path()..addRRect(
    RRect.fromRectAndRadius(
      rect,
      Radius.circular(math.max(radius - deflate, 0)),
    ),
  );
}

/// 定向光边的**叠加层**（直接放进 `Stack` 当最上面那层用）。
///
/// 自己不画底、不画内容：只画「两段光 + 极弱暗边（+ 内发光）」，因此可以叠在任何
/// 已经有底色 / 有内容的圆角面上。
class PetDirectedEdgeLight extends StatelessWidget {
  const PetDirectedEdgeLight({
    required this.radius,
    required this.topLight,
    required this.leftLight,
    required this.shade,
    this.topLightLength = 0.42,
    this.leftLightLength = 0.38,
    this.strength = 1,
    this.glow = true,
    this.hairlineWidth = 1,
    this.hairlineBlur = 0.3,
    this.innerGlowWidth = 2.4,
    this.innerGlowBlur = 1.6,
    this.innerGlowAlpha = 0.40,
    this.shadeWidth = 1,
    this.shadeSoftness = 0.8,
    this.outerInset = 0,
    super.key,
  });

  /// 外框圆角。
  final double radius;

  /// 两段光的亮端颜色、暗边颜色（都由元素原色派生）。
  final Color topLight;
  final Color leftLight;
  final Color shade;

  /// 两段光各占对应边的比例。
  final double topLightLength;
  final double leftLightLength;

  /// 整体强度（0~1）。
  final double strength;

  /// 内发光开关。
  final bool glow;

  /// 发丝描边线宽 / 柔化半径。
  final double hairlineWidth;
  final double hairlineBlur;

  /// 内发光的线宽 / 模糊半径 / 相对透明度。
  final double innerGlowWidth;
  final double innerGlowBlur;
  final double innerGlowAlpha;

  /// 极弱暗边的线宽 / 柔化半径。
  final double shadeWidth;
  final double shadeSoftness;

  /// 外沿相对本盒子的位置（0 = 贴边；负数 = 向外扩）。
  final double outerInset;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: PetDirectedEdgeLightPainter(
          radius: radius,
          topLight: topLight,
          leftLight: leftLight,
          shade: shade,
          topLightLength: topLightLength,
          leftLightLength: leftLightLength,
          strength: strength,
          glow: glow,
          hairlineWidth: hairlineWidth,
          hairlineBlur: hairlineBlur,
          innerGlowWidth: innerGlowWidth,
          innerGlowBlur: innerGlowBlur,
          innerGlowAlpha: innerGlowAlpha,
          shadeWidth: shadeWidth,
          shadeSoftness: shadeSoftness,
          outerInset: outerInset,
        ),
      ),
    );
  }
}

/// [PetDirectedEdgeLight] 的绘制器：字段全部参与 [shouldRepaint] 比较（不无脑返回 true）。
class PetDirectedEdgeLightPainter extends CustomPainter {
  const PetDirectedEdgeLightPainter({
    required this.radius,
    required this.topLight,
    required this.leftLight,
    required this.shade,
    this.topLightLength = 0.42,
    this.leftLightLength = 0.38,
    this.strength = 1,
    this.glow = true,
    this.hairlineWidth = 1,
    this.hairlineBlur = 0.3,
    this.innerGlowWidth = 2.4,
    this.innerGlowBlur = 1.6,
    this.innerGlowAlpha = 0.40,
    this.shadeWidth = 1,
    this.shadeSoftness = 0.8,
    this.outerInset = 0,
  });

  final double radius;
  final Color topLight;
  final Color leftLight;
  final Color shade;
  final double topLightLength;
  final double leftLightLength;
  final double strength;
  final bool glow;
  final double hairlineWidth;
  final double hairlineBlur;
  final double innerGlowWidth;
  final double innerGlowBlur;
  final double innerGlowAlpha;
  final double shadeWidth;
  final double shadeSoftness;
  final double outerInset;

  @override
  void paint(Canvas canvas, Size size) {
    paintDirectedEdgeLight(
      canvas,
      size,
      radius: radius,
      topLight: topLight,
      leftLight: leftLight,
      shade: shade,
      topLightLength: topLightLength,
      leftLightLength: leftLightLength,
      strength: strength,
      glow: glow,
      hairlineWidth: hairlineWidth,
      hairlineBlur: hairlineBlur,
      innerGlowWidth: innerGlowWidth,
      innerGlowBlur: innerGlowBlur,
      innerGlowAlpha: innerGlowAlpha,
      shadeWidth: shadeWidth,
      shadeSoftness: shadeSoftness,
      outerInset: outerInset,
    );
  }

  @override
  bool shouldRepaint(covariant PetDirectedEdgeLightPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.topLight != topLight ||
      oldDelegate.leftLight != leftLight ||
      oldDelegate.shade != shade ||
      oldDelegate.topLightLength != topLightLength ||
      oldDelegate.leftLightLength != leftLightLength ||
      oldDelegate.strength != strength ||
      oldDelegate.glow != glow ||
      oldDelegate.hairlineWidth != hairlineWidth ||
      oldDelegate.hairlineBlur != hairlineBlur ||
      oldDelegate.innerGlowWidth != innerGlowWidth ||
      oldDelegate.innerGlowBlur != innerGlowBlur ||
      oldDelegate.innerGlowAlpha != innerGlowAlpha ||
      oldDelegate.shadeWidth != shadeWidth ||
      oldDelegate.shadeSoftness != shadeSoftness ||
      oldDelegate.outerInset != outerInset;
}
