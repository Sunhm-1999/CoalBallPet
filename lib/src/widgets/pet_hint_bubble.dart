import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// 毛球提示气泡的材质常量：暖白竖直渐变底 + 暖褐落影。
///
/// 登录页顶部欢迎语气泡（2026 起）与添加设备扫描页的取景提示气泡共用同一份骨架，
/// 所以材质参数只此一处；尺寸、圆角、内边距、尾巴大小仍由调用方按各自画布比例给。
abstract final class PetHintBubbleSpec {
  /// 气泡底渐变的顶色（近白）。
  static const topColor = Color.fromRGBO(255, 255, 255, 0.98);

  /// 气泡底渐变的底色（暖白）。
  static const bottomColor = Color.fromRGBO(255, 247, 242, 0.96);

  /// 落影颜色（暖褐，透明度很低的柔和投影）。
  static const shadowColor = Color.fromRGBO(158, 96, 67, 0.12);

  static const shadowOffset = Offset(0, 10);
  static const shadowBlur = 22.0;

  /// 气泡内文字色（暖褐灰）。
  static const textColor = Color(0xFF685853);
}

/// 左侧带尖尾的提示气泡：毛球/宠物在左、文案在右时用。
///
/// 尾巴垂直居中、伸在气泡本体**左侧之外**（`Stack.clipBehavior = Clip.none` 不裁）。
/// [child] 的尺寸决定气泡大小；需要固定尺寸（如登录页按 390×844 设计稿等比缩放）
/// 就显式传 [width] / [height]，并用 [alignment] 对齐文字。
class PetHintBubble extends StatelessWidget {
  const PetHintBubble({
    required this.child,
    this.width,
    this.height,
    this.padding = EdgeInsets.zero,
    this.radius = 22,
    this.alignment,
    this.tailSize = const Size(18, 18),
    this.tailLeft = -10,
    this.faceColor,
    super.key,
  });

  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// 为 null 时气泡贴合 [child] 尺寸；非 null 时在气泡内按该对齐摆放（如左中对齐）。
  final Alignment? alignment;
  final Size tailSize;

  /// 尾巴左端相对气泡左缘的偏移（负值＝伸到气泡外）。
  final double tailLeft;

  /// 纯色实底面（含尾巴）；`null` = 默认「上白下暖白的竖向渐变」。
  ///
  /// 2026-11-18 用户口径（逐字）：「要纯白」——只有登录 / 注册 / 忘记密码三页传
  /// `Colors.white`；「能不能吃」页不传，保持既有渐变口径。
  final Color? faceColor;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: width,
          height: height,
          padding: padding,
          alignment: alignment,
          decoration: BoxDecoration(
            color: faceColor,
            gradient: faceColor != null
                ? null
                : const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      PetHintBubbleSpec.topColor,
                      PetHintBubbleSpec.bottomColor,
                    ],
                  ),
            borderRadius: BorderRadius.circular(radius),
            boxShadow: const [
              BoxShadow(
                color: PetHintBubbleSpec.shadowColor,
                offset: PetHintBubbleSpec.shadowOffset,
                blurRadius: PetHintBubbleSpec.shadowBlur,
              ),
            ],
          ),
          child: child,
        ),
        Positioned.fill(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Transform.translate(
              offset: Offset(tailLeft, 0),
              child: CustomPaint(
                size: tailSize,
                painter: PetHintBubbleTailPainter(color: faceColor),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 气泡尾巴：顶点朝左的实心三角，填充与气泡本体同一条竖直渐变。
class PetHintBubbleTailPainter extends CustomPainter {
  const PetHintBubbleTailPainter({this.color});

  /// 纯色填充；`null` = 沿用与气泡本体同一条竖直渐变。
  final Color? color;

  @override
  void paint(Canvas canvas, Size size) {
    // 2026-11-17：曾按用户口径「气泡左边的箭头不要那么尖」把尖端改成圆角钝头，
    // 同日用户口径「更丑了」→ 恢复为原来的直角三角尖。
    final path = Path()
      ..moveTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height / 2)
      ..close();
    final paint = Paint();
    final face = color;
    if (face != null) {
      paint.color = face;
    } else {
      paint.shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, size.height),
        const [PetHintBubbleSpec.topColor, PetHintBubbleSpec.bottomColor],
      );
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant PetHintBubbleTailPainter oldDelegate) =>
      oldDelegate.color != color;
}
