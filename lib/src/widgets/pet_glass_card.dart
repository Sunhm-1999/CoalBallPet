// 全 App 通用的**玻璃卡面**：近白静态玻璃 + 可选族色极光 + 1dp 暖发丝边 +
// 顶缘受光短线。
//
// 一份实现（AGENTS §56/§58）：账户入口卡、账号与安全页等共用，
// 差异只有圆角、落影、底色与「要不要极光」。底色 / 发丝边 / 受光短线 / 暖金副光的
// 默认值在 [PetGlassCardStyle]，调用方按页面传 `fill` / `rim` 即可。

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_glass_surface.dart';

class PetGlassCard extends StatelessWidget {
  const PetGlassCard({
    required this.borderRadius,
    required this.shadows,
    required this.child,
    this.accent,
    this.aurora = false,
    this.fill = PetGlassCardStyle.fill,
    this.rim = PetGlassCardStyle.rim,
    this.glint = PetGlassCardStyle.glint,
    this.showGlint = true,
    super.key,
  }) : assert(!aurora || accent != null, 'aurora 为真时必须给 accent');

  /// 外框圆角（同时用于裁剪、发丝边与顶缘受光的内缩）。
  final BorderRadius borderRadius;

  /// 落影由调用方给：横幅 / 设置卡 / 状态卡的量级不同。
  final List<BoxShadow> shadows;

  final Widget child;

  /// 极光主色（族色 / 品牌珊瑚 / 安全绿）；[aurora] 为假时可为空。
  final Color? accent;

  /// 是否铺极光（横幅、状态卡要；分组卡不要）。
  final bool aurora;

  final Color fill;

  /// 发丝边颜色；危险分组卡传浅红边。
  final Color rim;

  /// 顶缘受光短线颜色。
  final Color glint;

  /// 是否画顶缘受光短线；危险分组卡关掉更安静。
  final bool showGlint;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius.topLeft.x;
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: borderRadius, boxShadow: shadows),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: Stack(
          children: [
            PetGlassSurface(
              borderRadius: borderRadius,
              fill: fill,
              // 静态玻璃：卡面背后要么是滚动内容、要么是极光底，挂 `BackdropFilter`
              // 只会白付一次离屏渲染（见 `PetGlassSurface` 的 blurSigma 注释）。
              blurSigma: 0,
              rimWidth: 0,
              showTopGlint: false,
              child: Stack(
                fit: StackFit.passthrough,
                children: [
                  if (aurora)
                    Positioned.fill(child: _PetGlassAurora(accent: accent!)),
                  child,
                ],
              ),
            ),
            if (showGlint)
              Positioned(
                top: 1,
                left: radius,
                right: radius,
                height: 1,
                child: ColoredBox(color: glint),
              ),
            // 发丝边画在内容之上：1dp 边不被圆角裁掉，也不会被卡面内容盖住。
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: borderRadius,
                    border: Border.all(color: rim),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 极光：左上主光（20%）+ 右下暖金副光；纯装饰、不吃手势。
class _PetGlassAurora extends StatelessWidget {
  const _PetGlassAurora({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-1.25, -1.35),
                radius: 1.7,
                colors: [
                  accent.withValues(alpha: 0.2),
                  accent.withValues(alpha: 0),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomRight,
            child: FractionallySizedBox(
              widthFactor: 0.7,
              heightFactor: 1.5,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(1.1, 1.15),
                    radius: 1.2,
                    colors: [
                      PetGlassCardStyle.honeyAurora,
                      PetGlassCardStyle.honeyAurora.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
