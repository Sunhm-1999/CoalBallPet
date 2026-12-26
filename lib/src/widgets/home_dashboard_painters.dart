// 「毛球小屋」首页看板的自绘 painter 集合。
//
// 从 `home_dashboard.dart`（>4,300 行）按职责拆出（AGENTS §5：先拆无状态视觉
// 组件与纯绘制实现）。本文件只含纯绘制实现，不含业务逻辑；`home_dashboard.dart`
// 以 barrel `export` 保持既有 import 不变。抽取为纯搬运：颜色、路径、层级、
// `shouldRepaint` 判定逐字未改（私有类改为公开名以便跨文件引用）。

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';

class HomeDeviceLockPainter extends CustomPainter {
  const HomeDeviceLockPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 18;
    final sy = size.height / 18;
    canvas.save();
    canvas.scale(sx, sy);
    final paint = Paint()..color = const Color(0xFF918B86);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(4, 8, 10, 7),
        const Radius.circular(3),
      ),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(5.75, 9)
        ..lineTo(5.75, 6.5)
        ..cubicTo(5.75, 3.25, 12.25, 3.25, 12.25, 6.5)
        ..lineTo(12.25, 9),
      Paint()
        ..color = const Color(0xFF918B86)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Kept while the home pet card's share entry point is temporarily hidden.
// ignore: unused_element

class HomeShareIconPainter extends CustomPainter {
  const HomeShareIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFC4624A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawLine(const Offset(16.3, 19.2), const Offset(23.7, 14.7), paint)
      ..drawLine(const Offset(16.3, 20.8), const Offset(23.7, 25.3), paint)
      ..drawCircle(const Offset(14, 20), 2.5, paint)
      ..drawCircle(const Offset(26, 13), 2.5, paint)
      ..drawCircle(const Offset(26, 27), 2.5, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 「毛球」形象：一枚带绒尖的球 + 地面投影，可选弹跳 / 挤压动效。
///
/// 颜色走构造参数是为了**换语义复用**：图片加载占位沿用原来那套棕色（缺省值，行为
/// 与接入参数前完全一致），「专属形象」待生成占位由调用方传灰色 token
/// （见 `pages/pet_spine_avatar_page.dart`）。
class HomeImageFurBallPainter extends CustomPainter {
  HomeImageFurBallPainter(
    this.animation, {
    this.layerColor = const Color(0x1C5D483D),
    this.shapeColor = const Color(0xFF5D483D),
    this.shadowColor = const Color(0x150F172A),
  }) : super(repaint: animation);

  final Animation<double> animation;

  /// 图层整体色：`saveLayer` 用它的 alpha 决定整球的不透明度。
  final Color layerColor;

  /// 球体与全部绒尖的填充色。
  final Color shapeColor;

  /// 地面投影色。
  final Color shadowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final layerPaint = Paint()
      ..color = layerColor
      ..style = PaintingStyle.fill;
    final shapePaint = Paint()
      ..color = shapeColor
      ..style = PaintingStyle.fill;
    final shadowPaint = Paint()
      ..color = shadowColor
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    final baseCenter = Offset(size.width * 0.50, size.height * 0.58);
    final radius = size.shortestSide * 0.19;
    final progress = animation.value;
    final bounce = math.sin(progress * math.pi);
    final groundContact = 1 - bounce;
    final wobble = math.sin(progress * math.pi * 3) * (1 - bounce) * 0.06;
    final ballCenter = baseCenter - Offset(0, bounce * radius * 0.26);
    final scaleX = 1 + groundContact * 0.12 + wobble;
    final scaleY = 1 - groundContact * 0.16;
    final rotation = math.sin(progress * math.pi * 2) * 0.05;

    final shadowRect = Rect.fromCenter(
      center: Offset(baseCenter.dx, baseCenter.dy + radius * 0.58),
      width: radius * (1.12 + groundContact * 0.24),
      height: radius * (0.18 + groundContact * 0.06),
    );
    canvas.drawOval(shadowRect, shadowPaint);

    const mainTuftCount = 20;
    canvas.saveLayer(null, layerPaint);
    canvas.save();
    canvas
      ..translate(ballCenter.dx, ballCenter.dy)
      ..rotate(rotation)
      ..scale(scaleX, scaleY)
      ..translate(-baseCenter.dx, -baseCenter.dy);
    canvas.drawCircle(baseCenter, radius * 0.86, shapePaint);
    for (var index = 0; index < mainTuftCount; index++) {
      final sway = math.sin(progress * math.pi * 2 + index * 0.37) * 0.025;
      final sizeWave = math.sin(index * 1.7 + progress * 0.8) * 0.02;
      final angle = index * math.pi * 2 / mainTuftCount + sway;
      final tuftCenter =
          baseCenter +
          Offset(
            math.cos(angle) * radius * (0.92 + sizeWave),
            math.sin(angle) * radius * (0.92 + sizeWave),
          );
      canvas.drawCircle(tuftCenter, radius * (0.20 + sizeWave), shapePaint);
    }
    const softTuftCount = 10;
    for (var index = 0; index < softTuftCount; index++) {
      final sway = math.sin(progress * math.pi * 2 + index * 0.73) * 0.025;
      final sizeWave = math.sin(index * 2.2 + progress * 0.9) * 0.015;
      final angle = (index + 0.5) * math.pi * 2 / softTuftCount + sway;
      final tuftCenter =
          baseCenter +
          Offset(
            math.cos(angle) * radius * (1.02 + sizeWave),
            math.sin(angle) * radius * (1.02 + sizeWave),
          );
      canvas.drawCircle(tuftCenter, radius * 0.15, shapePaint);
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant HomeImageFurBallPainter oldDelegate) {
    // 颜色也在变化字段里：同一份动画实例换色（占位棕 → 灰色）必须重绘。
    return oldDelegate.animation != animation ||
        oldDelegate.layerColor != layerColor ||
        oldDelegate.shapeColor != shapeColor ||
        oldDelegate.shadowColor != shadowColor;
  }
}

class HomePlayIconPainter extends CustomPainter {
  const HomePlayIconPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final path = Path()
      ..moveTo(center.dx - 2.7, center.dy - 4.5)
      ..lineTo(center.dx + 4.1, center.dy)
      ..lineTo(center.dx - 2.7, center.dy + 4.5)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant HomePlayIconPainter oldDelegate) =>
      color != oldDelegate.color;
}

class HomePauseIconPainter extends CustomPainter {
  const HomePauseIconPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final scale = size.shortestSide / 16;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(3 * scale, 2 * scale, 4 * scale, 12 * scale),
        Radius.circular(scale),
      ),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(9 * scale, 2 * scale, 4 * scale, 12 * scale),
        Radius.circular(scale),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant HomePauseIconPainter oldDelegate) =>
      color != oldDelegate.color;
}

class HomeChevronPainter extends CustomPainter {
  const HomeChevronPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF6B7280)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.3, size.height * 0.3)
        ..lineTo(size.width * 0.65, size.height * 0.5)
        ..lineTo(size.width * 0.3, size.height * 0.7),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 宠物卡左上角点赞徽标：白色胶囊 + 珊瑚心形 + 计数，计数用 FittedBox
/// 收缩，避免长数字撑破布局；红心与数量下方追加细进度条，表达累计爱心
/// 到下一等级的进度（满级为满条）。爱心使用 Material 圆润心形图标
/// [LucideIcons.heart]，不重复手绘贝塞尔路径。

class PetLikeBurstPainter extends CustomPainter {
  PetLikeBurstPainter({
    required this.animation,
    required this.position,
    required this.seed,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final Offset position;
  final int seed;

  static const _popEnd = 0.2;
  static const _floatStart = 0.14;
  static const _floatEnd = 0.88;
  static const _fadeStart = 0.68;
  static const _particleCount = 6;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    final center = position;

    final pop = (t / _popEnd).clamp(0.0, 1.0);
    final scale = t < _popEnd
        ? 0.2 + 0.92 * Curves.easeOutBack.transform(pop)
        : 1.12 -
              0.12 *
                  Curves.easeOut.transform(
                    ((t - _popEnd) / (1 - _popEnd)).clamp(0.0, 1.0),
                  );
    final float = ((t - _floatStart) / (_floatEnd - _floatStart)).clamp(
      0.0,
      1.0,
    );
    final floatCurve = Curves.easeOut.transform(float);
    final drift = math.sin(t * math.pi * 3) * 7 * floatCurve;
    final dy = -88 * floatCurve;
    final opacity = t < 0.08
        ? t / 0.08
        : (t > _fadeStart ? 1 - (t - _fadeStart) / (1 - _fadeStart) : 1.0);
    final rotation = math.sin(t * math.pi * 2.2) * 0.07 * floatCurve;

    final heartPath = _petLikeHeartPath().shift(const Offset(-12, -19.5));
    canvas.save();
    canvas.translate(center.dx + drift, center.dy + dy);
    canvas.rotate(rotation);
    canvas.scale(scale);
    canvas.drawPath(
      heartPath.shift(const Offset(0, 1.6)),
      Paint()
        ..color = PetColors.likeHeartSoft.withValues(alpha: opacity * 0.9)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawPath(
      heartPath,
      Paint()..color = PetColors.likeHeart.withValues(alpha: opacity),
    );
    canvas.drawPath(
      heartPath,
      Paint()
        ..color = Colors.white.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();

    final particlePop = ((t - 0.02) / 0.5).clamp(0.0, 1.0);
    final particleCurve = Curves.easeOutCubic.transform(particlePop);
    final particleFade = t < 0.15
        ? t / 0.15
        : (t > 0.55 ? 1 - (t - 0.55) / 0.45 : 1.0);
    for (var index = 0; index < _particleCount; index++) {
      final angle =
          math.pi * 2 / _particleCount * index + _seedUnit(index + 1) * 0.7;
      final radius = 26 + 26 * particleCurve;
      final particleCenter =
          center + Offset(math.cos(angle), math.sin(angle)) * radius;
      final size = 5.0 + 4.0 * _seedUnit(index + 7);
      final color = index.isEven ? PetColors.honey : PetColors.likeHeart;
      final alpha = particleFade * (0.75 + 0.25 * _seedUnit(index + 3));
      canvas.save();
      canvas.translate(particleCenter.dx, particleCenter.dy + dy * 0.35);
      canvas.scale(size / 24);
      canvas.drawPath(
        heartPath,
        Paint()..color = color.withValues(alpha: alpha.clamp(0.0, 1.0)),
      );
      canvas.restore();
    }
  }

  double _seedUnit(int salt) {
    final value = math.sin(seed * 12.9898 + salt * 78.233) * 43758.5453;
    return value - value.floorToDouble();
  }

  @override
  bool shouldRepaint(covariant PetLikeBurstPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.position != position ||
        oldDelegate.seed != seed;
  }
}

/// 点赞心形路径（24 单位坐标系，中心在 (12, 24)）。
Path _petLikeHeartPath() {
  return Path()
    ..moveTo(12, 24)
    ..cubicTo(10.5, 22.8, 6.5, 20.3, 6.5, 17)
    ..cubicTo(6.5, 15, 10.5, 15, 12, 17)
    ..cubicTo(13.5, 15, 17.5, 15, 17.5, 17)
    ..cubicTo(17.5, 20.3, 13.5, 22.8, 12, 24)
    ..close();
}
