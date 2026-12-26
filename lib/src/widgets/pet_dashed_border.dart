import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 虚线圆角描边（只画边，不参与布局；虚线压在子级之上）。
///
/// 与 `pages/care_common.dart` 里 1dp 的 `CareDashedBorder` 区分：这里把线宽、
/// 短划与间距都参数化，供「添加本地音乐」这类比普通分隔线更醒目、但仍要弱于
/// 实心卡片的入口使用。子级自己负责底色、圆角与内距，本组件不裁切子级。
class PetDashedBorder extends StatelessWidget {
  const PetDashedBorder({
    required this.child,
    required this.radius,
    required this.color,
    this.strokeWidth = 1.5,
    this.dash = 4,
    this.gap = 3,
    super.key,
  });

  final Widget child;

  /// 圆角半径；应与子级自身的 `BorderRadius` 保持一致。
  final double radius;

  /// 虚线颜色。
  final Color color;

  /// 线宽（逻辑像素）。
  final double strokeWidth;

  /// 单段短划长度。
  final double dash;

  /// 短划之间的空隙。
  final double gap;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _PetDashedBorderPainter(
        color: color,
        radius: radius,
        strokeWidth: strokeWidth,
        dash: dash,
        gap: gap,
      ),
      child: child,
    );
  }
}

class _PetDashedBorderPainter extends CustomPainter {
  const _PetDashedBorderPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
    required this.dash,
    required this.gap,
  });

  final Color color;
  final double radius;
  final double strokeWidth;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    // 描边以路径为中心向两侧扩，往内收半个线宽，避免贴边那半条被裁掉。
    final inset = strokeWidth / 2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            inset,
            inset,
            math.max(0, size.width - strokeWidth),
            math.max(0, size.height - strokeWidth),
          ),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PetDashedBorderPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.radius != radius ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.dash != dash ||
        oldDelegate.gap != gap;
  }
}
