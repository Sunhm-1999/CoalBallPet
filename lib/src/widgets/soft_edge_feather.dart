import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 卡片羽化柔边：沿圆角边缘画一圈页面底色高斯模糊描边，让卡片边缘像羽化一样
/// 慢慢融入背景，替代生硬的描边。
///
/// 可选叠加一层「玻璃高光内缘」：1px 量级的半透明白色渐变描边（上亮下暗），
/// 模拟光源打在玻璃边缘上的反光，是移动端毛玻璃卡片通用的边框做法。
class SoftEdgeFeather extends StatelessWidget {
  const SoftEdgeFeather({
    this.radius = 21,
    this.feather = 6,
    this.color = PetColors.canvas,
    this.rimWidth = 0,
    this.rimInset = 1.5,
    this.rimHighlight = 0.5,
    super.key,
  });

  /// 卡片圆角半径（逻辑像素）。
  final double radius;

  /// 柔边扩散半径（逻辑像素）。
  final double feather;

  /// 柔边颜色，默认页面背景色，使边缘自然融入背景。
  final Color color;

  /// 玻璃高光内缘宽度（逻辑像素）；0 表示不绘制，仅保留羽化柔边。
  final double rimWidth;

  /// 高光内缘距卡片边缘的内缩距离（逻辑像素）。
  final double rimInset;

  /// 高光内缘顶部不透明度；底部自动取它的 0.35，形成上亮下暗的受光效果。
  final double rimHighlight;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: SoftEdgeFeatherPainter(
          radius: radius,
          feather: feather,
          color: color,
          rimWidth: rimWidth,
          rimInset: rimInset,
          rimHighlight: rimHighlight,
        ),
        size: Size.infinite,
      ),
    );
  }
}

/// 柔边绘制：沿圆角路径画一圈带高斯模糊的背景色描边；可叠加玻璃高光内缘。
class SoftEdgeFeatherPainter extends CustomPainter {
  const SoftEdgeFeatherPainter({
    required this.radius,
    required this.feather,
    required this.color,
    required this.rimWidth,
    required this.rimInset,
    required this.rimHighlight,
  });

  final double radius;
  final double feather;
  final Color color;
  final double rimWidth;
  final double rimInset;
  final double rimHighlight;

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = feather * 2;
    final inset = strokeWidth / 2;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, feather);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          inset,
          inset,
          size.width - inset * 2,
          size.height - inset * 2,
        ),
        Radius.circular(radius),
      ),
      paint,
    );

    // 玻璃高光内缘：细白色渐变描边，上亮下暗，模拟光打在玻璃边缘的反光。
    if (rimWidth > 0) {
      final rimRect = Rect.fromLTWH(
        rimInset,
        rimInset,
        size.width - rimInset * 2,
        size.height - rimInset * 2,
      );
      final rimPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rimWidth
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.5)
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: rimHighlight),
            Colors.white.withValues(alpha: rimHighlight * 0.55),
            Colors.white.withValues(alpha: rimHighlight * 0.35),
          ],
        ).createShader(rimRect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rimRect,
          Radius.circular(radius > rimInset ? radius - rimInset : 0),
        ),
        rimPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant SoftEdgeFeatherPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.feather != feather ||
      oldDelegate.color != color ||
      oldDelegate.rimWidth != rimWidth ||
      oldDelegate.rimInset != rimInset ||
      oldDelegate.rimHighlight != rimHighlight;
}
