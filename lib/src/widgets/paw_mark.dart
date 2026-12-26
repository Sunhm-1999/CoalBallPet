import 'package:flutter/material.dart';

/// 爪印 logo 的**唯一几何来源**（AGENTS §56/§57）。
///
/// 品牌爪印在工程里有三处绘制面：填色图标 [PawMark]（启动页、底栏、入口装饰等）、
/// [PawMark] 的空心线框档（`strokeWidth`，图标自身的一种画法），以及首页入口的装饰淡爪印
/// （复用 [PawMark]）。几处必须同形，所以几何只写在这里一份——改爪形只改本函数。
/// **全 App 点击涟漪不用爪印**（用户口径 2026-10-08：「点击交互不要用 logo」），它走
/// `pet_tap_effect.dart` 里的「很淡的圆环 + 光晕」，与这里的几何无关。
///
/// 画布基准 **23 × 22**（[PawMark] 的原始比例）：四枚脚趾椭圆 + 一枚掌心圆角矩形。
/// 传进来的 [size] 按该基准等比缩放。
Path pawMarkPath(Size size) {
  final scaleX = size.width / 23;
  final scaleY = size.height / 22;

  Rect scaledRect(double left, double top, double width, double height) {
    return Rect.fromLTWH(
      left * scaleX,
      top * scaleY,
      width * scaleX,
      height * scaleY,
    );
  }

  final path = Path();
  for (final toe in <Rect>[
    scaledRect(0, 7, 6, 7),
    scaledRect(5, 1, 6, 7),
    scaledRect(12, 1, 6, 7),
    scaledRect(17, 7, 6, 7),
  ]) {
    path.addOval(toe);
  }
  path.addRRect(
    RRect.fromRectAndCorners(
      scaledRect(6, 12, 12, 10),
      topLeft: Radius.elliptical(6.6 * scaleX, 5.5 * scaleY),
      topRight: Radius.elliptical(6.6 * scaleX, 5.5 * scaleY),
      bottomLeft: Radius.elliptical(5.4 * scaleX, 4.5 * scaleY),
      bottomRight: Radius.elliptical(5.4 * scaleX, 4.5 * scaleY),
    ),
  );
  return path;
}

/// 爪印 logo 图标：`size` 宽的爪形，默认实心填色。
///
/// [strokeWidth] > 0 时改画**空心线框**（图标自身的另一种画法，与点击特效无关）：线框与
/// 填色共用 [pawMarkPath] 的同一条几何，只换画笔，不另画一份爪形。
class PawMark extends StatelessWidget {
  const PawMark({
    this.color = Colors.white,
    this.size = 20,
    this.strokeWidth = 0,
    super.key,
  });

  final Color color;
  final double size;

  /// 0 = 实心填充（既有全部用法保持不变）；> 0 = 按该线宽描边的空心线框。
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size * 22 / 23),
      painter: _PawMarkPainter(color, strokeWidth),
    );
  }
}

class _PawMarkPainter extends CustomPainter {
  const _PawMarkPainter(this.color, this.strokeWidth);

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    if (strokeWidth > 0) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
    } else {
      paint.style = PaintingStyle.fill;
    }
    canvas.drawPath(pawMarkPath(size), paint);
  }

  @override
  bool shouldRepaint(covariant _PawMarkPainter oldDelegate) {
    return color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
  }
}
