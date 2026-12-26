// 猫砂盆共享绘制组件。

import 'dart:math' as math;

import 'package:flutter/material.dart';

class LitterCleanBasketPainter extends CustomPainter {
  const LitterCleanBasketPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 24;
    final sy = size.height / 24;
    final paint = Paint()
      ..color = const Color(0xFF4397F7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * math.min(sx, sy)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.save();
    canvas.scale(sx, sy);
    canvas.drawPath(
      Path()
        ..moveTo(5, 8)
        ..lineTo(19, 8)
        ..lineTo(18, 19)
        ..lineTo(6, 19)
        ..close(),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(8, 8)
        ..lineTo(8, 6)
        ..cubicTo(8, 3.8, 9.8, 2, 12, 2)
        ..cubicTo(14.2, 2, 16, 3.8, 16, 6)
        ..lineTo(16, 8),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(8, 14)
        ..cubicTo(10.7, 15.8, 13.3, 15.8, 16, 14),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class LitterClockPainter extends CustomPainter {
  const LitterClockPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF514842)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final center = size.center(Offset.zero);
    canvas.drawCircle(center, size.width * 0.4, paint);
    canvas.drawLine(center, Offset(center.dx, size.height * 0.25), paint);
    canvas.drawLine(
      center,
      Offset(size.width * 0.66, size.height * 0.62),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class LitterDownPainter extends CustomPainter {
  const LitterDownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF514842)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.32, size.height * 0.42)
        ..lineTo(size.width * 0.5, size.height * 0.6)
        ..lineTo(size.width * 0.68, size.height * 0.42),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
