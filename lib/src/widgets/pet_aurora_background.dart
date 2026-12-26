import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 全 App 的**极光底**（用户口径 2026-10-08 第二轮：App 整体风格参考 Claude 移动端
/// 的浅色 mesh/极光渐变底 + 玻璃面 + 胶囊）。
///
/// 只负责画「底色渐变 + 五枚光斑」，不叠纸张纹理——纹理由 [PetAppBackground] 叠在
/// 它上面（全 App 一张底，首页也走同一张）。
///
/// 性能口径（AGENTS §24）：整页静态绘制，`CustomPainter` 无字段变化 → `shouldRepaint`
/// 恒为 false，外层再套 `RepaintBoundary`，一帧只画一次；**不做实时背景采样、不做
/// 动画**（首页已有多个 `BackdropFilter`，底再采样一次就是低端机掉帧）。
///
/// 构图：光斑集中在画面上部 ~85%，底部回落到 [PetColors.auroraBaseBottom] 之后不再
/// 有光斑，这样页面下半的卡片柔边（`SoftEdgeFeather`）仍能用一个平色对齐。
class PetAuroraBackground extends StatelessWidget {
  const PetAuroraBackground({super.key});

  @override
  Widget build(BuildContext context) {
    // 清白主题不再叠加极光光斑；保留旧 Painter 供历史调用方编译。
    return const ColoredBox(color: PetColors.canvas);
  }
}

/// 一枚极光光斑：中心位置按画布宽/高的比例给，半径按画布**短边**的比例给
/// （短边口径让手机与平板上的构图比例一致，不会在宽屏上摊平）。
@immutable
class AuroraBlob {
  const AuroraBlob({
    required this.centerX,
    required this.centerY,
    required this.radius,
    required this.color,
    required this.alpha,
  });

  final double centerX;
  final double centerY;
  final double radius;
  final Color color;
  final double alpha;
}

class PetAuroraPainter extends CustomPainter {
  const PetAuroraPainter();

  /// 四枚光斑（自上而下）：天蓝 / 奶油高光 / 暖橙 / 珊瑚粉。
  ///
  /// 顺序即绘制顺序：珊瑚粉压在暖橙之上。底部（0.85h 以下）刻意不放光斑。
  ///
  /// 只有两枚主色（天蓝 + 暖橙）是照参考图来的；**不放薄荷/绿**——薄荷与暖底的黄
  /// 一叠会在画面左侧渗出青绿调，参考图的极光里没有这一族，工程里本来又有大量绿色
  /// 卡面，底再绿会被读成「第二种品牌色」。
  static const List<AuroraBlob> blobs = <AuroraBlob>[
    AuroraBlob(
      centerX: 0.28,
      centerY: 0.12,
      radius: 0.78,
      color: PetColors.auroraBlue,
      alpha: PetColors.auroraBlueAlpha,
    ),
    AuroraBlob(
      centerX: 0.70,
      centerY: 0.02,
      radius: 0.50,
      color: PetColors.auroraCream,
      alpha: PetColors.auroraCreamAlpha,
    ),
    AuroraBlob(
      centerX: 0.96,
      centerY: 0.36,
      radius: 0.80,
      color: PetColors.auroraPeach,
      alpha: PetColors.auroraPeachAlpha,
    ),
    AuroraBlob(
      centerX: 0.46,
      centerY: 0.50,
      radius: 0.72,
      color: PetColors.auroraCoral,
      alpha: PetColors.auroraCoralAlpha,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            PetColors.auroraBaseTop,
            PetColors.auroraBaseMid,
            PetColors.auroraBaseBottom,
          ],
          stops: [0, 0.55, 1],
        ).createShader(Offset.zero & size),
    );

    final unit = size.shortestSide;
    for (final blob in blobs) {
      final center = Offset(
        size.width * blob.centerX,
        size.height * blob.centerY,
      );
      final radius = unit * blob.radius;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              blob.color.withValues(alpha: blob.alpha),
              blob.color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant PetAuroraPainter oldDelegate) {
    // 全部取值都是 const 常量（[blobs] 是编译期常量列表），没有任何可变化字段。
    return false;
  }
}
