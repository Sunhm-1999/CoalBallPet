// 喂食器自定义绘制器。

import 'package:flutter/material.dart';

class FeederQrPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const count = 11;
    final cell = size.width / count;
    final paint = Paint()..color = const Color(0xFF111827);
    for (var row = 0; row < count; row++) {
      for (var column = 0; column < count; column++) {
        final finder =
            row < 3 && column < 3 ||
            row < 3 && column > 7 ||
            row > 7 && column < 3;
        final dark = finder || (row * 7 + column * 5 + row * column) % 5 < 2;
        if (dark) {
          canvas.drawRect(
            Rect.fromLTWH(column * cell, row * cell, cell + 0.2, cell + 0.2),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class FeederEditPainter extends CustomPainter {
  const FeederEditPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFC56A43)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.16, size.height * 0.84)
        ..lineTo(size.width * 0.36, size.height * 0.8)
        ..lineTo(size.width * 0.86, size.height * 0.3)
        ..lineTo(size.width * 0.65, size.height * 0.09)
        ..lineTo(size.width * 0.16, size.height * 0.62)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class FeederClockPainter extends CustomPainter {
  const FeederClockPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF4B5563)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(size.center(Offset.zero), size.width * 0.4, paint);
    canvas.drawLine(
      size.center(Offset.zero),
      Offset(size.width * 0.5, size.height * 0.25),
      paint,
    );
    canvas.drawLine(
      size.center(Offset.zero),
      Offset(size.width * 0.65, size.height * 0.6),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class FeederUnbindPainter extends CustomPainter {
  const FeederUnbindPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF135DB3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.33,
        size.height * 0.33,
        size.width * 0.34,
        size.height * 0.42,
      ),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.25, size.height * 0.33),
      Offset(size.width * 0.75, size.height * 0.33),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.42, size.height * 0.33),
      Offset(size.width * 0.42, size.height * 0.2),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.58, size.height * 0.2),
      Offset(size.width * 0.58, size.height * 0.33),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.13, size.height * 0.5),
      Offset(size.width * 0.25, size.height * 0.5),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.75, size.height * 0.5),
      Offset(size.width * 0.87, size.height * 0.5),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
