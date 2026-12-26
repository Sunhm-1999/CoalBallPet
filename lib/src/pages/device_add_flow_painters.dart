import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

import '../theme/pet_typography.dart';

class DeviceAddConnectionPulsePainter extends CustomPainter {
  const DeviceAddConnectionPulsePainter({
    required this.primaryProgress,
    required this.secondaryProgress,
    required this.reducedMotion,
  });

  final double primaryProgress;
  final double? secondaryProgress;
  final bool reducedMotion;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    if (reducedMotion) {
      final paint = Paint()
        ..color = const Color(0x4D4397F7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawCircle(center, 74, paint);
      canvas.drawCircle(center, 89, paint);
      return;
    }

    _drawPulse(canvas, center, 74, primaryProgress);
    final secondary = secondaryProgress;
    if (secondary != null) {
      _drawPulse(canvas, center, 89, secondary);
    }
  }

  void _drawPulse(
    Canvas canvas,
    Offset center,
    double baseRadius,
    double progress,
  ) {
    final eased = Curves.easeOut.transform(progress.clamp(0.0, 1.0));
    final scale = ui.lerpDouble(0.72, 1.18, eased)!;
    final opacity = ui.lerpDouble(0.65, 0, eased)!;
    canvas.drawCircle(
      center,
      baseRadius * scale,
      Paint()
        ..color = const Color(0xFF4397F7).withValues(alpha: 0.36 * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * scale,
    );
  }

  @override
  bool shouldRepaint(covariant DeviceAddConnectionPulsePainter oldDelegate) =>
      oldDelegate.primaryProgress != primaryProgress ||
      oldDelegate.secondaryProgress != secondaryProgress ||
      oldDelegate.reducedMotion != reducedMotion;
}

class DeviceAddChevronUpPainter extends CustomPainter {
  const DeviceAddChevronUpPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(2, size.height * 0.65)
        ..lineTo(size.width / 2, size.height * 0.35)
        ..lineTo(size.width - 2, size.height * 0.65),
      Paint()
        ..color = PetColors.coralDeep
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class DeviceAddForwardPainter extends CustomPainter {
  const DeviceAddForwardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(0.75, 0.75)
        ..lineTo(size.width - 0.75, size.height / 2)
        ..lineTo(0.75, size.height - 0.75),
      Paint()
        ..color = const Color(0xFF4397F7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class DeviceAddMethodIconPainter extends CustomPainter {
  const DeviceAddMethodIconPainter({required this.kind});

  final int kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = kind == 0 ? PetColors.coralDeep : const Color(0xFF4397F7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (kind == 0) {
      canvas.drawPath(
        Path()
          ..moveTo(7, 7)
          ..lineTo(17, 17)
          ..lineTo(12, 22)
          ..lineTo(12, 2)
          ..lineTo(17, 7)
          ..lineTo(7, 17),
        paint,
      );
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(7, 2, 10, 20),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.drawRect(const Rect.fromLTWH(10, 6, 4, 4), paint);
      canvas.drawLine(const Offset(10, 13), const Offset(11, 13), paint);
      canvas.drawLine(const Offset(13, 13), const Offset(14, 13), paint);
      canvas.drawLine(const Offset(10, 16), const Offset(14, 16), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant DeviceAddMethodIconPainter oldDelegate) =>
      oldDelegate.kind != kind;
}

class DeviceAddWifiIconPainter extends CustomPainter {
  const DeviceAddWifiIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = const Color(0xFFD87259)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(3.5, 9.2)
        ..cubicTo(8.2, 5, 15.8, 5, 20.5, 9.2)
        ..moveTo(6.7, 12.7)
        ..cubicTo(9.7, 10, 14.3, 10, 17.3, 12.7)
        ..moveTo(9.8, 16.1)
        ..cubicTo(11, 15, 13, 15, 14.2, 16.1),
      paint,
    );
    canvas.drawCircle(
      const Offset(12, 19.2),
      1,
      Paint()..color = const Color(0xFFD87259),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class DeviceAddCellularIconPainter extends CustomPainter {
  const DeviceAddCellularIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final textPainter = TextPainter(
      text: const TextSpan(
        text: '4G',
        style: TextStyle(
          color: Color(0xFF57916A),
          fontFamily: PetFonts.latin,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.fixed,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(canvas, const Offset(1.5, 7));
    final paint = Paint()
      ..color = const Color(0xFF57916A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width - 13, size.height - 4),
      Offset(size.width - 13, size.height - 7),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - 7, size.height - 4),
      Offset(size.width - 7, size.height - 11),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - 1, size.height - 4),
      Offset(size.width - 1, size.height - 17),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class DeviceAddBluetoothRingsPainter extends CustomPainter {
  const DeviceAddBluetoothRingsPainter({
    required this.progress,
    required this.active,
  });

  final double progress;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    void drawPulse(double p) {
      final normalized = p < 0 ? p + 1 : p;
      final radius = ui.lerpDouble(54.7, 117.8, normalized)!;
      final alpha = ((1 - normalized) * (active ? 0.23 : 0.12) * 255).round();
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = Color.fromARGB(alpha, 242, 119, 108)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    drawPulse(progress);
    drawPulse((progress - 0.4667) % 1);
  }

  @override
  bool shouldRepaint(covariant DeviceAddBluetoothRingsPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.active != active;
}

class DeviceAddRefreshPainter extends CustomPainter {
  const DeviceAddRefreshPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = PetColors.coralDeep
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final rect = Rect.fromLTWH(2.2, 2.2, size.width - 4.4, size.height - 4.4);
    canvas.drawArc(rect, -math.pi * 0.15, math.pi * 1.55, false, paint);
    final tip = Offset(2.25, size.height * 0.43);
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(tip.dx, tip.dy - 4)
        ..lineTo(tip.dx + 4, tip.dy),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class DeviceAddClearPainter extends CustomPainter {
  const DeviceAddClearPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF6B7280)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      const Offset(1.5, 1.5),
      Offset(size.width - 1.5, size.height - 1.5),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - 1.5, 1.5),
      Offset(1.5, size.height - 1.5),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class DeviceAddEyePainter extends CustomPainter {
  const DeviceAddEyePainter({required this.obscured});

  final bool obscured;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF6B7280)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(1.5, size.height / 2)
      ..cubicTo(5, 4, 15, 4, size.width - 1.5, size.height / 2)
      ..cubicTo(15, size.height - 4, 5, size.height - 4, 1.5, size.height / 2);
    canvas.drawPath(path, paint);
    canvas.drawCircle(size.center(Offset.zero), 2.5, paint);
    if (obscured) {
      canvas.drawLine(
        const Offset(3, 3),
        Offset(size.width - 3, size.height - 3),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant DeviceAddEyePainter oldDelegate) =>
      oldDelegate.obscured != obscured;
}

class DeviceAddResetPainter extends CustomPainter {
  const DeviceAddResetPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = PetColors.coralDeep
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: 8.2);
    canvas.drawArc(rect, -math.pi * 0.78, math.pi * 1.65, false, paint);
    canvas.drawPath(
      Path()
        ..moveTo(5.5, 8.5)
        ..lineTo(5.5, 3.5)
        ..lineTo(10.5, 8.5),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 扫描页「相册」按钮的图标：24 画布内的相册（圆角外框 + 山形 + 太阳）。
///
/// 与同页 `DeviceAddHeader(dark: true)` 的前景同色（暖白 `0xFFF5F8FC`）：
/// 这枚按钮浮在深色相机预览上，取的是浮层前景口径而不是暖黑墨色。
class DeviceAddAlbumIconPainter extends CustomPainter {
  const DeviceAddAlbumIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = const Color(0xFFF5F8FC)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3, 4.5, 18, 15),
        const Radius.circular(4),
      ),
      paint,
    );
    // 太阳
    canvas.drawCircle(const Offset(9, 10), 2, paint);
    // 山形：左下到右上的一条折线，收在相框内
    canvas.drawPath(
      Path()
        ..moveTo(5, 18.5)
        ..lineTo(11, 13.5)
        ..lineTo(14.5, 16.5)
        ..lineTo(17, 14)
        ..lineTo(19, 15.8),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
