import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'soft_edge_feather.dart';

/// 毛球小屋卡片毛玻璃效果：真实磨砂玻璃面。
///
/// 借鉴移动端毛玻璃卡片通用的两层结构：
/// 1. 玻璃层背后的色彩光斑（aurora）——页面背景接近纯奶油色时，直接模糊背景
///    看不出玻璃感，必须先垫一层与卡片同色系的柔和光斑，让模糊“有内容可糊”；
/// 2. [BackdropFilter] 高斯模糊光斑与背景 + 半透明磨砂面（上亮下暗受光渐变）
///    + 极淡柔光。
/// 整体绘制在卡片内容之下，文字与图标保持清晰。
///
/// **边缘不在这里画**：2026-10-08 起首页卡片的边缘统一由 `HomeCardFrame` 挂的
/// `HomeLiquidGlassRim` 负责，这里再画一条会叠成两条边（AGENTS §56/§58）。
class HomeFrostedGlassEffect extends StatelessWidget {
  const HomeFrostedGlassEffect({
    required this.radius,
    this.auroraColors = const [
      Color(0xFFDAEBFE),
      Color(0xFFF2F8FF),
      Color(0xFFEAF4FF),
    ],
    this.blurSigma = 8,
    this.tintAlpha = 0.17,
    this.feather = 9,
    super.key,
  });

  /// 卡片圆角半径（逻辑像素）。
  final double radius;

  /// 玻璃背后的色彩光斑，取卡片原渐变同色系，保证玻璃面保留卡片色相。
  final List<Color> auroraColors;

  /// 背景高斯模糊强度（逻辑像素）。
  final double blurSigma;

  /// 半透明磨砂面的白度（0-1），越低越透。
  final double tintAlpha;

  /// 柔光扩散半径（逻辑像素），越大边缘越宽。
  final double feather;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1) 色彩光斑：画在模糊层之下，是玻璃磨砂纹理的来源。
            CustomPaint(painter: GlassAuroraPainter(colors: auroraColors)),
            // 2) 背景模糊 + 半透明磨砂面（上亮下暗，模拟玻璃受光）。
            BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 半透明磨砂面（上亮下暗，模拟玻璃受光）。
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(
                            alpha: (tintAlpha + 0.04).clamp(0.0, 1.0),
                          ),
                          Colors.white.withValues(alpha: tintAlpha),
                        ],
                        stops: const [0, 0.7],
                      ),
                    ),
                  ),
                  // 顶部斜向受光：左上到右下的极淡白光，形成玻璃反光。
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withValues(alpha: 0.1),
                          Colors.white.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.4],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // 3) 极淡柔光柔边。
            //
            // **不在这里画高光边**（`rimWidth: 0`）：卡片边缘统一由 `HomeCardFrame`
            // 挂的 `HomeLiquidGlassRim`（无色柔光白边）负责，两处都画会叠成两条边
            // （AGENTS §56/§58）。这里只留柔光。
            SoftEdgeFeather(
              radius: radius,
              feather: feather,
              color: const Color(0x26FFFFFF),
              rimWidth: 0,
            ),
          ],
        ),
      ),
    );
  }
}

/// 玻璃背后的柔和色彩光斑：先铺一层卡片同色系渐变，再叠加几个径向光斑，
/// 经 [BackdropFilter] 高斯模糊后形成磨砂玻璃的彩色纹理。
///
/// 自研磨砂面与 `flutter_glass_ui_kit` 版本共用同一光斑层，保证两种玻璃
/// 方案的对比只差在磨砂/模糊实现，而不是背景内容不同。
class GlassAuroraPainter extends CustomPainter {
  const GlassAuroraPainter({required this.colors, this.alpha = 1});

  final List<Color> colors;

  /// 光斑层整体的不透明度（0~1）。
  ///
  /// 用户口径 2026-10-09 第五轮（参考「MIDJOURNEY SREF CODE」与白玻璃胶囊那种质感）：
  /// 卡面要**半透**——背后的页面底色透得进来，卡片自己的色相退成一层淡淡的染色。
  /// 传 1 就是原来那层不透明晕染。
  final double alpha;

  static const _blobs =
      <({double x, double y, double r, int colorIndex, double alpha})>[
        (x: 0.10, y: 0.08, r: 0.46, colorIndex: 0, alpha: 0.95),
        (x: 0.90, y: 0.20, r: 0.40, colorIndex: 1, alpha: 0.85),
        (x: 0.26, y: 0.88, r: 0.46, colorIndex: 2, alpha: 0.9),
        (x: 0.80, y: 0.82, r: 0.36, colorIndex: 0, alpha: 0.65),
        (x: 0.55, y: 0.50, r: 0.30, colorIndex: 1, alpha: 0.5),
      ];

  @override
  void paint(Canvas canvas, Size size) {
    final op = alpha.clamp(0.0, 1.0);
    final palette = (colors.isNotEmpty ? colors : _defaultColors)
        .map((c) => c.withValues(alpha: c.a * op))
        .toList(growable: false);
    final c0 = palette[0 % palette.length];
    final c1 = palette[1 % palette.length];
    final c2 = palette[2 % palette.length];

    // 底色晕染：保证玻璃整体仍是原卡片色系。
    final base = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [c0, c1, c2],
        stops: const [0, 0.5, 1],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, base);

    for (final blob in _blobs) {
      final color = switch (blob.colorIndex) {
        0 => c0,
        1 => c1,
        _ => c2,
      };
      final center = Offset(size.width * blob.x, size.height * blob.y);
      final radius = size.shortestSide * blob.r;
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            // 光斑的不透明度要乘上整体 [alpha]（palette 里已经乘过一次），
            // 否则半透的那一档只有底色变透、光斑还是实心的。
            color.withValues(alpha: color.a * blob.alpha),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant GlassAuroraPainter oldDelegate) =>
      oldDelegate.colors != colors || oldDelegate.alpha != alpha;

  static const _defaultColors = [
    Color(0xFFDAEBFE),
    Color(0xFFF2F8FF),
    Color(0xFFEAF4FF),
  ];
}
