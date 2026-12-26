// 「我的」→ 铲屎官中心：会员档位视觉数据与自绘 painter。
//
// 从 `profile_page_widgets.dart`（>6,000 行）按职责拆出（AGENTS §5：先拆无状态
// 视觉组件与纯绘制实现）。本文件只包含**纯绘制/纯数据**实现，不含业务逻辑；
// `profile_page_widgets.dart` 以 barrel `export` 保持既有 import 不变。
// 抽取为纯搬运：绘制参数、颜色、路径、层级与顺序逐字未改。

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

class ProfileMembershipTierVisual {
  const ProfileMembershipTierVisual({
    required this.colors,
    required this.accent,
    required this.text,
    required this.muted,
    required this.border,
    required this.selectedBorder,
    required this.innerBorder,
    required this.chip,
  });

  final List<Color> colors;
  final Color accent;
  final Color text;
  final Color muted;
  final Color border;
  final Color selectedBorder;
  final Color innerBorder;
  final Color chip;
}

class ProfileMembershipSurfacePainter extends CustomPainter {
  const ProfileMembershipSurfacePainter({
    required this.planId,
    required this.visual,
  });

  final String? planId;
  final ProfileMembershipTierVisual visual;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // 统一背景色：取该档位渐变最深的主色铺满整卡，去掉「左上角起始近白色、
    // 向左上逐渐变白」的背景渐变。
    canvas.drawRect(rect, Paint()..color = visual.colors.last);

    if (planId != null) {
      _drawConicPattern(canvas, rect);
      _drawDiagonalPattern(canvas, size);
    }

    canvas.drawLine(
      const Offset(18, 0.5),
      const Offset(76, 0.5),
      Paint()
        ..color = const Color(0x9EFFFFFF)
        ..strokeWidth = 1,
    );
    canvas.drawLine(
      Offset(size.width * 0.58, size.height - 0.5),
      Offset(size.width * 0.67, size.height - 0.5),
      Paint()
        ..color = visual.accent.withValues(alpha: 0.18)
        ..strokeWidth = 1,
    );

    // 质感增强：一层细腻的材质颗粒 + 一圈金属内缘，
    // 让卡面从「平面渐变色块」升级为「有厚度的实体材质」，而非生硬叠加。
    _drawFilmGrain(canvas, rect);
    _drawBevelDepth(canvas, rect);
    _drawInnerRim(canvas, rect);
  }

  /// 材质颗粒：极低透明度的细密明暗噪点，模拟真实印刷/金属表面的微观肌理，
  /// 让卡面摆脱纯色渐变带来的「塑料」感。采用固定随机种子保证重绘稳定，
  /// 颗粒刻意做细做密，观感是细腻胶片颗粒而非离散灰尘。
  void _drawFilmGrain(Canvas canvas, Rect rect) {
    final rnd = math.Random(0x5EED);
    final light = Paint()..color = const Color(0x0AFFFFFF);
    final dark = Paint()..color = const Color(0x12000000);
    const step = 2.3;
    for (var y = 1.0; y < rect.height; y += step) {
      for (var x = 1.0; x < rect.width; x += step) {
        final roll = rnd.nextDouble();
        if (roll < 0.42) continue;
        canvas.drawCircle(
          Offset(x + rnd.nextDouble() * step, y + rnd.nextDouble() * step),
          0.2 + rnd.nextDouble() * 0.45,
          rnd.nextInt(2) == 0 ? light : dark,
        );
      }
    }
  }

  /// 金属内缘：紧贴卡内沿的一圈细描边，受光侧亮、背光侧稍暗，收拢出清晰
  /// 的「卡身翻边」质感，与内高光/外阴影共同刻画出厚度。
  void _drawInnerRim(Canvas canvas, Rect rect) {
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      const Radius.circular(21.5),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0, 0.5, 1],
          colors: [Color(0xBFFFFFFF), Color(0x2EFFFFFF), Color(0x1A000000)],
        ).createShader(rect),
    );
  }

  /// 为会员卡增加「厚度质感」：顶部内侧受光高光 + 底部内侧背光阴影 +
  /// 斜向镜面反光，让卡片看起来是一个有厚度的实体，而非平面色块。
  void _drawBevelDepth(Canvas canvas, Rect rect) {
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(16));

    void inRrect(void Function() draw) {
      canvas.save();
      canvas.clipRRect(rrect);
      draw();
      canvas.restore();
    }

    // 顶部内侧高光：模拟上边缘受光，形成凸起的上侧坡面。
    inRrect(() {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment(0, -0.86),
            colors: [Color(0xB3FFFFFF), Color(0x00FFFFFF)],
          ).createShader(rect),
      );
    });

    // 左侧内侧高光：让左上边缘更亮，增强镜面/金属质感。
    inRrect(() {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment(-0.9, 0),
            colors: [Color(0x3DFFFFFF), Color(0x00FFFFFF)],
          ).createShader(rect),
      );
    });

    // 底部内侧阴影：模拟厚度下缘背光，收拢出卡片的「厚度」。
    inRrect(() {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment(0, 0.9),
            colors: [Color(0x26000000), Color(0x00000000)],
          ).createShader(rect),
      );
    });

    // 斜向镜面反光带：点睛高光，让卡面出现一道柔和扫光。
    inRrect(() {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment(-0.9, -0.7),
            end: Alignment(0.72, -0.08),
            stops: [0, 0.32, 0.5, 1],
            colors: [
              Color(0x00FFFFFF),
              Color(0x30FFFFFF),
              Color(0x0FFFFFFF),
              Color(0x00FFFFFF),
            ],
          ).createShader(rect),
      );
    });
  }

  void _drawConicPattern(Canvas canvas, Rect rect) {
    final (List<Color> colors, List<double> stops) = switch (planId) {
      'gold' => (
        <Color>[
          visual.accent.withValues(alpha: 0.11),
          const Color(0x00FFFFFF),
          const Color(0x52FFFFFF),
          const Color(0x00FFFFFF),
          visual.accent.withValues(alpha: 0.09),
          const Color(0x00FFFFFF),
          const Color(0x29FFFFFF),
          const Color(0x00FFFFFF),
        ],
        const [0, 0.10, 0.23, 0.36, 0.50, 0.63, 0.76, 0.88],
      ),
      'platinum' => (
        <Color>[
          visual.accent.withValues(alpha: 0.13),
          const Color(0x00FFFFFF),
          const Color(0x4DFFF6BC),
          const Color(0x00FFFFFF),
          visual.accent.withValues(alpha: 0.11),
          const Color(0x00FFFFFF),
          const Color(0x2EFFFFFF),
          const Color(0x00FFFFFF),
        ],
        const [0, 0.11, 0.24, 0.37, 0.50, 0.63, 0.76, 0.88],
      ),
      'diamond' => (
        <Color>[
          visual.accent.withValues(alpha: 0.09),
          const Color(0x00FFFFFF),
          const Color(0x3DFFFFFF),
          const Color(0x00FFFFFF),
          visual.accent.withValues(alpha: 0.07),
          const Color(0x00FFFFFF),
          const Color(0x14FFFFFF),
          const Color(0x00FFFFFF),
        ],
        const [0, 0.125, 0.25, 0.375, 0.50, 0.625, 0.75, 0.875],
      ),
      _ => (
        <Color>[
          visual.accent.withValues(alpha: 0.12),
          const Color(0x00FFFFFF),
          const Color(0x42FFFFFF),
          const Color(0x00FFFFFF),
          visual.accent.withValues(alpha: 0.09),
          const Color(0x00FFFFFF),
          const Color(0x1FFFFFFF),
          const Color(0x00FFFFFF),
        ],
        const [0, 0.125, 0.25, 0.375, 0.50, 0.625, 0.75, 0.875],
      ),
    };
    canvas.drawRect(
      rect,
      Paint()
        ..shader = SweepGradient(
          startAngle: math.pi / 4,
          endAngle: math.pi / 4 + math.pi * 2,
          center: const Alignment(0.74, 0.78),
          colors: colors,
          stops: stops,
        ).createShader(rect),
    );
  }

  void _drawDiagonalPattern(Canvas canvas, Size size) {
    void drawBand({
      required double x,
      required double angle,
      required Paint paint,
    }) {
      canvas.save();
      canvas.translate(x, size.height * 0.5);
      canvas.rotate(angle);
      canvas.drawLine(Offset(-size.height, 0), Offset(size.height, 0), paint);
      canvas.restore();
    }

    final firstAngle = planId == 'diamond' ? 2.32 : 2.30;
    final firstX = planId == 'diamond' ? size.width * 0.60 : size.width * 0.56;
    drawBand(
      x: firstX,
      angle: firstAngle,
      paint: Paint()
        ..color = visual.accent.withValues(alpha: 0.14)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
    if (planId != 'diamond') {
      drawBand(
        x: size.width * 0.73,
        angle: 0.86,
        paint: Paint()
          ..color = const Color(0x4DFFFFFF)
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant ProfileMembershipSurfacePainter oldDelegate) =>
      planId != oldDelegate.planId || visual != oldDelegate.visual;
}

/// 档位纹章：青铜爪印 / 白银吊饰 / 黄金勋章 / 铂金钻石 / 钻石星石。
///
/// 原先只有「未使用」的登记，2026-10-16 起被铲屎官中心的等级徽章正式用上
/// （画在 90×80 画布上，再等比缩进徽章），因此去掉 `unused_element` 抑制。
///
/// **2026-10-15 起暂无调用方**：等级徽章整块换成美术位图
/// （`assets/pet_app/membership_badges/`），绘制版只作回退口径保留，未删除。
class ProfileMembershipTierCornerOrnamentPainter extends CustomPainter {
  const ProfileMembershipTierCornerOrnamentPainter({required this.planId});

  final String? planId;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    switch (planId) {
      case 'gold':
        _paintSilver(canvas);
      case 'platinum':
        _paintGold(canvas);
      case 'diamond':
        _paintDiamond(canvas);
      case 'black':
        _paintBlack(canvas);
      default:
        _paintBronze(canvas);
    }
    canvas.restore();
  }

  void _paintBronze(Canvas canvas) {
    canvas.save();
    canvas.translate(-14.5, -8.5);
    canvas.rotate(-0.297);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 54, height: 28),
      Paint()
        ..color = const Color(0x24734327)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    final ringPaint = Paint()
      ..color = const Color(0xFFAA6843)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 54, height: 28),
      ringPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -1), width: 48, height: 22),
      Paint()
        ..color = const Color(0x75FFE1BA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.restore();

    canvas.save();
    canvas.translate(21, 9);
    canvas.rotate(0.175);
    final paw = Path()
      ..moveTo(-11.4, -17)
      ..lineTo(11.4, -17)
      ..lineTo(15, 8.16)
      ..lineTo(0, 17)
      ..lineTo(-15, 8.16)
      ..close();
    canvas.drawPath(
      paw,
      Paint()
        ..color = const Color(0x29734327)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawPath(
      paw,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEFBD80), Color(0xFFBD7247), Color(0xFF84482F)],
        ).createShader(const Rect.fromLTWH(-18, -20, 36, 48)),
    );
    canvas.drawPath(
      paw,
      Paint()
        ..color = const Color(0xFF965838)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawCircle(
      const Offset(0, -8),
      2.5,
      Paint()..color = const Color(0xFF925737),
    );
    canvas.drawCircle(
      const Offset(0, -8),
      1.2,
      Paint()..color = const Color(0xFFFFF1CF),
    );
    canvas.restore();
  }

  void _paintSilver(Canvas canvas) {
    final orbitPaint = Paint()
      ..color = const Color(0xFF879FAA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(-39, 12)
        ..cubicTo(-28, -16, 10, -29, 36, -9),
      orbitPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(-32, 21)
        ..cubicTo(-12, 33, 22, 25, 36, 5),
      orbitPaint,
    );

    final charm = Path()
      ..moveTo(-12, -12)
      ..lineTo(8, -4)
      ..lineTo(5, 15)
      ..lineTo(-8, 19)
      ..lineTo(-16, 7)
      ..close();
    canvas.drawPath(
      charm,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFDBE6E9), Color(0xFF91AAB6)],
        ).createShader(const Rect.fromLTWH(-18, -14, 28, 36)),
    );
    canvas.drawPath(
      charm,
      Paint()
        ..color = const Color(0xFF879FAA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawCircle(
      const Offset(-4, 2),
      2.5,
      Paint()..color = const Color(0xFF607985),
    );

    final leafPaint = Paint()..color = const Color(0xFFDCE7EA);
    for (final center in const [
      Offset(-27, -7),
      Offset(-19, -18),
      Offset(24, -18),
      Offset(31, -7),
    ]) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(center.dx < 0 ? -0.5 : 0.5);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 13, height: 7),
        leafPaint,
      );
      canvas.restore();
    }
  }

  void _paintGold(Canvas canvas) {
    final ribbon = Path()
      ..moveTo(-13, 4)
      ..lineTo(-21, 31)
      ..lineTo(-4, 22)
      ..lineTo(3, 34)
      ..lineTo(7, 4)
      ..close();
    canvas.drawPath(
      ribbon,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF6C85F), Color(0xFFB96F0E)],
        ).createShader(const Rect.fromLTWH(-24, 2, 32, 34)),
    );

    final medalRect = Rect.fromCenter(
      center: const Offset(0, -4),
      width: 40,
      height: 40,
    );
    canvas.drawCircle(
      const Offset(0, -4),
      20,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFF4BB), Color(0xFFEDC451), Color(0xFFB96F0E)],
        ).createShader(medalRect),
    );
    canvas.drawCircle(
      const Offset(0, -4),
      20,
      Paint()
        ..color = const Color(0xFFB77918)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );
    canvas.drawCircle(
      const Offset(0, -4),
      14,
      Paint()..color = const Color(0xFFFFE39A),
    );

    final star = Path()
      ..moveTo(0, -16)
      ..lineTo(4, -8)
      ..lineTo(13, -7)
      ..lineTo(6, -1)
      ..lineTo(8, 8)
      ..lineTo(0, 4)
      ..lineTo(-8, 8)
      ..lineTo(-6, -1)
      ..lineTo(-13, -7)
      ..lineTo(-4, -8)
      ..close();
    canvas.drawPath(star, Paint()..color = const Color(0xFFFFFDF4));
    canvas.drawCircle(
      const Offset(33, -18),
      2.2,
      Paint()..color = const Color(0xFFFFE39A),
    );
  }

  void _paintDiamond(Canvas canvas) {
    final gem = Path()
      ..moveTo(0, -20)
      ..lineTo(18, -6)
      ..lineTo(14, 16)
      ..lineTo(0, 23)
      ..lineTo(-14, 16)
      ..lineTo(-18, -6)
      ..close();
    const gemRect = Rect.fromLTWH(-20, -22, 40, 47);
    canvas.drawPath(
      gem,
      Paint()
        ..shader = const SweepGradient(
          startAngle: 0,
          endAngle: math.pi * 2,
          colors: [Color(0xFFF7FFFF), Color(0xFF9ED3DC), Color(0xFF4F899B)],
        ).createShader(gemRect),
    );
    canvas.drawPath(
      gem,
      Paint()
        ..color = const Color(0xFF70A0AD)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final facetPaint = Paint()
      ..color = const Color(0x66FFFFFF)
      ..strokeWidth = 1;
    canvas.drawLine(const Offset(0, -20), const Offset(0, 23), facetPaint);
    canvas.drawLine(const Offset(-18, -6), const Offset(0, 23), facetPaint);
    canvas.drawLine(const Offset(18, -6), const Offset(0, 23), facetPaint);

    for (final point in const [
      Offset(-25, 15),
      Offset(25, -15),
      Offset(5, -28),
    ]) {
      canvas.drawCircle(point, 1.2, Paint()..color = const Color(0xFFFFFFFF));
    }
  }

  void _paintBlack(Canvas canvas) {
    final orbit = Paint()
      ..color = const Color(0xFF6675C3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(-33, -16)
        ..cubicTo(-15, -31, 20, -26, 36, -6),
      orbit,
    );

    final gem = Path()
      ..moveTo(0, -22)
      ..lineTo(16, -8)
      ..lineTo(12, 14)
      ..lineTo(0, 21)
      ..lineTo(-12, 14)
      ..lineTo(-16, -8)
      ..close();
    canvas.drawPath(
      gem,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF7F5FF), Color(0xFFA9B4EE), Color(0xFF303873)],
        ).createShader(const Rect.fromLTWH(-18, -24, 36, 48)),
    );
    canvas.drawPath(
      gem,
      Paint()
        ..color = const Color(0xFF6675C3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawLine(
      const Offset(0, -22),
      const Offset(0, 21),
      Paint()
        ..color = const Color(0x99FFFFFF)
        ..strokeWidth = 1,
    );
    for (final point in const [
      Offset(-28, 10),
      Offset(30, -2),
      Offset(-4, -30),
    ]) {
      canvas.drawCircle(point, 1.3, Paint()..color = const Color(0xFFFFFFFF));
    }
  }

  @override
  bool shouldRepaint(
    covariant ProfileMembershipTierCornerOrnamentPainter oldDelegate,
  ) => planId != oldDelegate.planId;
}

class ProfileMembershipBackgroundPatternPainter extends CustomPainter {
  const ProfileMembershipBackgroundPatternPainter({
    required this.tierId,
    required this.accent,
  });

  final String tierId;

  /// 当前档位主色。由调用侧（`_tierVisual`）传入，**不在这里再写一份档位色表**
  /// （AGENTS §56：同一份档位配色只有一处实现）。
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 底色：参考图（快手成长中心）从上到下「淡紫 → 近白 → 冷白」的走向。
    // 页面不再随档位整屏换暖色，档位身份交给徽章 / 进度轴 / 权益图标（见下两处辉光）。
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, .42, 1],
          colors: [
            PetColors.membershipPageTop,
            PetColors.membershipPageMid,
            PetColors.membershipPageBottom,
          ],
        ).createShader(rect),
    );

    // 顶部柔光：等级徽章背后那一圈偏白的亮部。
    _drawGlow(
      canvas,
      rect,
      center: const Alignment(0, -.9),
      radius: size.width * .9,
      color: PetColors.membershipPageGlowWarm,
    );

    // 档位辉光：右上角一圈档位色——档位差异全部收在这一圈里。
    _drawGlow(
      canvas,
      rect,
      center: const Alignment(.98, -.18),
      radius: size.width * .78,
      color: accent.withValues(alpha: .18),
    );

    // 底部冷光：与顶部呼应，避免下半屏发死白。
    _drawGlow(
      canvas,
      rect,
      center: const Alignment(-.92, .98),
      radius: size.width * .86,
      color: PetColors.membershipPageGlowCool,
    );
  }

  void _drawGlow(
    Canvas canvas,
    Rect rect, {
    required Alignment center,
    required double radius,
    required Color color,
  }) {
    final origin = center.withinRect(rect);
    canvas.drawCircle(
      origin,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: origin, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(
    covariant ProfileMembershipBackgroundPatternPainter oldDelegate,
  ) => tierId != oldDelegate.tierId || accent != oldDelegate.accent;
}

/// 等级徽章（参考图中心那颗「V5」玻璃盾）。
///
/// 造型取「圆角六边形 + 玻璃渐变 + 棱面」，配色沿用该档位的三段渐变
/// （[colors]，与档位卡面同源），因此青铜/白银/黄金/铂金/钻石各有自己的玻璃色。
/// 徽章内部的档位文字与纹章由 Widget 层叠在上面，painter 只画壳。
///
/// 用户口径 2026-11-29：铲屎官中心顶部标题下面这枚徽章「不要阴影」——
/// 原先画在壳外的那圈档位色模糊光晕（`MaskFilter.blur` 的外发光）整块撤掉，
/// 壳的渐变 / 棱面 / 内高光 / 双层描边一字未动。
///
/// **2026-10-15 起暂无调用方**：等级徽章整块换成美术位图
/// （`assets/pet_app/membership_badges/`，见 `ProfileMembershipLevelBadge`），
/// 这套自绘壳只作回退口径保留，未删除。
class ProfileMembershipLevelBadgePainter extends CustomPainter {
  const ProfileMembershipLevelBadgePainter({
    required this.colors,
    required this.accent,
  });

  /// 该档位的三段渐变（浅 → 深），与 `ProfileMembershipTierVisual.colors` 同源。
  final List<Color> colors;

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = _hexPath(size, size.width * .13);

    // 玻璃主体：上浅下深的三段档位渐变；最深一段再往档位主色压一档，
    // 让徽章比同色的浅卡面更「实」（参考图的徽章是整页最饱和的一块）。
    final stops = colors.length >= 3
        ? colors
        : <Color>[colors.first, colors.last, colors.last];
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, .5, 1],
          colors: <Color>[
            stops[0],
            stops[1],
            Color.lerp(stops[2], accent, .22) ?? stops[2],
          ],
        ).createShader(rect),
    );

    // 棱面：六个顶点连到中心的一束白线，做出「晶体切面」的折射感。
    final center = Offset(size.width / 2, size.height / 2);
    final facet = Paint()
      ..color = const Color(0x24FFFFFF)
      ..strokeWidth = 1;
    for (final vertex in _hexVertices(size)) {
      canvas.drawLine(center, vertex, facet);
    }

    // 顶部内高光：上半部一层自上而下的白，压出玻璃的厚度。
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment(0, -.1),
          colors: [Color(0x8CFFFFFF), Color(0x00FFFFFF)],
        ).createShader(rect),
    );
    canvas.restore();

    // 内缘：左上受光的一圈白描边（渐变收口，右下自然消失）。
    canvas.drawPath(
      _hexPath(Size(size.width - 3.2, size.height - 3.2), size.width * .13),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0, .55, 1],
          colors: [Color(0xE6FFFFFF), Color(0x4DFFFFFF), Color(0x00FFFFFF)],
        ).createShader(rect),
    );

    // 外缘：档位主色的一圈细描边，把徽章从底上「切」出来。
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = accent.withValues(alpha: .38),
    );
  }

  List<Offset> _hexVertices(Size size) {
    final w = size.width;
    final h = size.height;
    return <Offset>[
      Offset(w * .5, h * 0),
      Offset(w * .96, h * .25),
      Offset(w * .96, h * .75),
      Offset(w * .5, h * 1),
      Offset(w * .04, h * .75),
      Offset(w * .04, h * .25),
    ];
  }

  /// 圆角六边形：对每个顶点用相邻边收一个二次贝塞尔圆角。
  Path _hexPath(Size size, double radius) {
    final vertices = _hexVertices(size);
    final path = Path();
    final n = vertices.length;
    for (var i = 0; i < n; i++) {
      final prev = vertices[(i - 1 + n) % n];
      final curr = vertices[i];
      final next = vertices[(i + 1) % n];
      final toPrev = prev - curr;
      final toNext = next - curr;
      final r = math.min(
        radius,
        math.min(toPrev.distance, toNext.distance) / 2,
      );
      final start = curr + toPrev / toPrev.distance * r;
      final end = curr + toNext / toNext.distance * r;
      if (i == 0) {
        path.moveTo(start.dx, start.dy);
      } else {
        path.lineTo(start.dx, start.dy);
      }
      path.quadraticBezierTo(curr.dx, curr.dy, end.dx, end.dy);
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(
    covariant ProfileMembershipLevelBadgePainter oldDelegate,
  ) => accent != oldDelegate.accent || !listEquals(colors, oldDelegate.colors);
}

/// 档位进度轴（参考图的「V4 —— V5·区间 —— V6」）。
///
/// 只画轨道与节点，节点标签由 Widget 层用同一套等分位置排布（[labelCenters]），
/// 因此文字与圆点天然对齐。当前档位用「实心主色点 + 白环」标出。
class ProfileMembershipTierProgressPainter extends CustomPainter {
  const ProfileMembershipTierProgressPainter({
    required this.count,
    required this.currentIndex,
    required this.accent,
  });

  final int count;
  final int currentIndex;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    if (count < 2) return;
    final centers = labelCenters(size.width, count);
    final y = size.height / 2;

    // 轨道：一条 5dp 的胶囊底线 + 已到达段的高亮。
    //
    // 2026-10-20 最终口径（用户：「线不要渐变的效果」「要跟后面的点一样的颜色」）：
    // **整条线不再有渐变**，拆成两段纯色——未到达段用「未到达点」的颜色、已到达段用
    // 「已到达点」的颜色，线与点因此永远同色；节点也不再按位置取渐变值。
    //
    // 档位处仍是圆点，当前点**不压白圈**（白圈比线高，会把线切断，读成「点浮在缺口上」）。
    final track = Rect.fromLTRB(centers.first, y - 2.5, centers.last, y + 2.5);
    final trackRadius = Radius.circular(track.height / 2);
    final reached = currentIndex.clamp(0, count - 1);

    // 两档纯色：与节点用的是同一组值（`idle` 合成到卡面白、`reached` 直接用 accent）。
    final idleColor = Color.alphaBlend(
      accent.withValues(alpha: .34),
      PetColors.membershipCard,
    );
    final reachedColor = accent;

    // 底：未到达段纯色。
    canvas.drawRRect(
      RRect.fromRectAndRadius(track, trackRadius),
      Paint()..color = idleColor,
    );
    if (reached > 0) {
      // 已到达段：纯色 accent（与已到达点同色），不是渐变。
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            centers.first,
            track.top,
            centers[reached],
            track.bottom,
          ),
          trackRadius,
        ),
        Paint()..color = reachedColor,
      );
    }

    for (var i = 0; i < count; i++) {
      final center = Offset(centers[i], y);
      if (i == reached) {
        // 当前点：一圈柔光 + 实心 accent（**不压白圈**）。
        canvas.drawCircle(
          center,
          10,
          Paint()
            ..color = accent.withValues(alpha: .20)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
        canvas.drawCircle(center, 6, Paint()..color = reachedColor);
      } else {
        // 普通点：已到达用 accent、未到达用 idle —— 与它脚下那截线**同一个颜色**。
        canvas.drawCircle(
          center,
          i < reached ? 4.0 : 3.4,
          Paint()..color = i < reached ? reachedColor : idleColor,
        );
      }
    }
  }

  /// 每个节点的圆心 x（等分排布，首尾各留半格）。
  static List<double> labelCenters(double width, int count) {
    final inset = width / (2 * count);
    final step = (width - inset * 2) / (count - 1);
    return <double>[for (var i = 0; i < count; i++) inset + step * i];
  }

  @override
  bool shouldRepaint(
    covariant ProfileMembershipTierProgressPainter oldDelegate,
  ) =>
      count != oldDelegate.count ||
      currentIndex != oldDelegate.currentIndex ||
      accent != oldDelegate.accent;
}

class ProfileMembershipFooterTopBorderPainter extends CustomPainter {
  const ProfileMembershipFooterTopBorderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 20)
      ..arcToPoint(
        const Offset(20, 0),
        radius: const Radius.circular(16),
        clockwise: true,
      )
      ..lineTo(size.width - 20, 0)
      ..arcToPoint(
        Offset(size.width, 20),
        radius: const Radius.circular(16),
        clockwise: true,
      );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xF0EEE0D8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class ProfileMembershipTierMarkPainter extends CustomPainter {
  const ProfileMembershipTierMarkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height) * .66;
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: side,
      height: side,
    );
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(math.pi / 4);
    canvas.translate(-size.width / 2, -size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(1.5)),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ProfileMembershipTierMarkPainter oldDelegate) =>
      color != oldDelegate.color;
}

class ProfileBenefitCheckPainter extends CustomPainter {
  const ProfileBenefitCheckPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * .12, size.height * .55)
      ..lineTo(size.width * .39, size.height * .78)
      ..lineTo(size.width * .9, size.height * .22);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant ProfileBenefitCheckPainter oldDelegate) =>
      color != oldDelegate.color;
}
