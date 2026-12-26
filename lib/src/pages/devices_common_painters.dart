// 设备页共享绘制组件。

import 'package:flutter/material.dart';

import 'devices_common_types.dart';

class DeviceProductPainter extends CustomPainter {
  const DeviceProductPainter(this.type);

  final DeviceKind type;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final shadow = Paint()..color = const Color(0x3DD9D8D6);
    canvas.drawOval(const Rect.fromLTWH(21, 71, 58, 14), shadow);
    switch (type) {
      case DeviceKind.camera:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(18, 23, 64, 55),
            const Radius.circular(12),
          ),
          Paint()..color = const Color(0xFFF3F1EF),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(27, 29, 46, 40),
            const Radius.circular(13),
          ),
          Paint()..color = const Color(0xFFE5E5E5),
        );
        canvas.drawCircle(
          const Offset(50, 49),
          16,
          Paint()..color = const Color(0xFF303536),
        );
        canvas.drawCircle(
          const Offset(50, 49),
          9,
          Paint()..color = const Color(0xFF71878B),
        );
        canvas.drawCircle(
          const Offset(50, 49),
          4,
          Paint()..color = const Color(0xFFB9D4D5),
        );
        canvas.drawCircle(
          const Offset(69, 35),
          2.5,
          Paint()..color = const Color(0xFFEA7B5C),
        );
      case DeviceKind.feeder:
        final body = Path()
          ..moveTo(29, 24)
          ..lineTo(71, 24)
          ..lineTo(67, 68)
          ..cubicTo(66, 77, 58, 82, 50, 82)
          ..cubicTo(42, 82, 34, 77, 33, 68)
          ..close();
        canvas.drawPath(body, Paint()..color = const Color(0xFFF1EFEB));
        canvas.drawPath(
          Path()
            ..moveTo(24, 73)
            ..lineTo(76, 73)
            ..lineTo(71, 88)
            ..lineTo(29, 88)
            ..close(),
          Paint()..color = const Color(0xFFF5F2EE),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(36, 38, 28, 15),
            const Radius.circular(5),
          ),
          Paint()..color = const Color(0xFFE2785A),
        );
        canvas.drawCircle(
          const Offset(50, 45.5),
          3,
          Paint()..color = Colors.white,
        );
      case DeviceKind.litter:
        final body = Path()
          ..moveTo(18, 76)
          ..lineTo(18, 49)
          ..cubicTo(18, 29, 32, 15, 50, 15)
          ..cubicTo(68, 15, 82, 29, 82, 49)
          ..lineTo(82, 76)
          ..cubicTo(82, 83, 76, 88, 69, 88)
          ..lineTo(31, 88)
          ..cubicTo(24, 88, 18, 83, 18, 76)
          ..close();
        canvas.drawPath(body, Paint()..color = const Color(0xFFF1EFEB));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(29, 33, 42, 45),
            const Radius.circular(16),
          ),
          Paint()..color = const Color(0xFF2E302E),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(25, 78, 50, 9),
            const Radius.circular(4.5),
          ),
          Paint()..color = const Color(0xFFEA7B5C),
        );
        canvas.drawCircle(
          const Offset(50, 23),
          3,
          Paint()..color = const Color(0xFF92C49C),
        );
      case DeviceKind.collar:
        final strap = Path()
          ..moveTo(16, 45)
          ..cubicTo(34, 29, 66, 29, 84, 45)
          ..lineTo(84, 62)
          ..cubicTo(66, 78, 34, 78, 16, 62)
          ..close();
        canvas.drawPath(strap, Paint()..color = const Color(0xFFE2785A));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(39, 35, 22, 37),
            const Radius.circular(8),
          ),
          Paint()..color = const Color(0xFFF1EFEB),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(43, 42, 14, 16),
            const Radius.circular(4),
          ),
          Paint()..color = const Color(0xFF323A38),
        );
        canvas.drawCircle(
          const Offset(50, 64),
          3,
          Paint()..color = const Color(0xFF72B783),
        );
      case DeviceKind.water:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(24, 25, 52, 61),
            const Radius.circular(12),
          ),
          Paint()..color = const Color(0xFFEDF5F4),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(30, 31, 40, 36),
            const Radius.circular(12),
          ),
          Paint()..color = const Color(0xFFD4E7E8),
        );
        canvas.drawCircle(
          const Offset(50, 49),
          8,
          Paint()..color = const Color(0xFF4397F7),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(34, 73, 32, 5),
            const Radius.circular(2.5),
          ),
          Paint()..color = const Color(0xFF16A34A),
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant DeviceProductPainter oldDelegate) {
    return oldDelegate.type != type;
  }
}

class DeviceFilledWaterDropPainter extends CustomPainter {
  const DeviceFilledWaterDropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 28);
    final drop = Path()
      ..moveTo(12, 1.5)
      ..cubicTo(8.7, 6, 4.5, 10.7, 4.5, 16.4)
      ..cubicTo(4.5, 20.542, 7.858, 23.9, 12, 23.9)
      ..cubicTo(16.142, 23.9, 19.5, 20.542, 19.5, 16.4)
      ..cubicTo(19.5, 10.7, 15.3, 6, 12, 1.5)
      ..close();
    canvas.drawPath(drop, Paint()..color = const Color(0xFF5CA27F));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant DeviceFilledWaterDropPainter oldDelegate) =>
      false;
}

class DeviceVideoControlPainter extends CustomPainter {
  const DeviceVideoControlPainter(
    this.index, {
    this.color = Colors.white,
    this.soundEnabled = true,
  });

  final int index;
  final Color color;
  final bool soundEnabled;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (index == 0) {
      canvas.drawLine(const Offset(4, 7), const Offset(11, 7), paint);
      canvas.drawLine(const Offset(15, 7), const Offset(20, 7), paint);
      canvas.drawLine(const Offset(4, 12), const Offset(7, 12), paint);
      canvas.drawLine(const Offset(11, 12), const Offset(20, 12), paint);
      canvas.drawLine(const Offset(4, 17), const Offset(13, 17), paint);
      canvas.drawLine(const Offset(17, 17), const Offset(20, 17), paint);
      canvas.drawCircle(const Offset(13, 7), 2, paint);
      canvas.drawCircle(const Offset(9, 12), 2, paint);
      canvas.drawCircle(const Offset(15, 17), 2, paint);
    } else if (index == 1) {
      final path = Path()
        ..moveTo(4, 10)
        ..lineTo(4, 14)
        ..lineTo(7, 14)
        ..lineTo(12, 18)
        ..lineTo(12, 6)
        ..lineTo(7, 10)
        ..close();
      canvas.drawPath(path, paint);
      if (soundEnabled) {
        canvas.drawPath(
          Path()
            ..moveTo(16, 9)
            ..cubicTo(18.5, 10.5, 18.5, 13.5, 16, 15)
            ..moveTo(19, 6)
            ..cubicTo(24, 10, 24, 14, 19, 18),
          paint,
        );
      } else {
        canvas.drawLine(const Offset(5, 5), const Offset(19, 19), paint);
      }
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(9, 4)
          ..lineTo(4, 4)
          ..lineTo(4, 9)
          ..moveTo(15, 4)
          ..lineTo(20, 4)
          ..lineTo(20, 9)
          ..moveTo(9, 20)
          ..lineTo(4, 20)
          ..lineTo(4, 15)
          ..moveTo(15, 20)
          ..lineTo(20, 20)
          ..lineTo(20, 15),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant DeviceVideoControlPainter oldDelegate) {
    return oldDelegate.index != index ||
        oldDelegate.color != color ||
        oldDelegate.soundEnabled != soundEnabled;
  }
}

class DeviceTinyChevronPainter extends CustomPainter {
  const DeviceTinyChevronPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.24, size.height * 0.12)
        ..lineTo(size.width * 0.74, size.height * 0.5)
        ..lineTo(size.width * 0.24, size.height * 0.88),
      Paint()
        ..color = const Color(0xD15B4D46)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class DeviceClosePainter extends CustomPainter {
  const DeviceClosePainter({this.color = const Color(0xFF98664C)});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(3, 3), const Offset(16, 16), paint);
    canvas.drawLine(const Offset(16, 3), const Offset(3, 16), paint);
  }

  @override
  bool shouldRepaint(covariant DeviceClosePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class DeviceCheckPainter extends CustomPainter {
  const DeviceCheckPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF6D9A68)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.2, size.height * 0.52)
        ..lineTo(size.width * 0.42, size.height * 0.72)
        ..lineTo(size.width * 0.8, size.height * 0.28),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 设置页编辑设备名称的铅笔图标（对应 HTML `.device-settings-name-edit`）。
class DeviceEditPencilPainter extends CustomPainter {
  const DeviceEditPencilPainter({this.color = const Color(0xFF9C705B)});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final unit = size.width / 24;
    canvas.drawPath(
      Path()
        ..moveTo(12 * unit, 20 * unit)
        ..lineTo(21 * unit, 20 * unit),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(16.5 * unit, 3.5 * unit)
        ..cubicTo(
          17.1 * unit,
          2.9 * unit,
          18.4 * unit,
          2.9 * unit,
          19.1 * unit,
          3.6 * unit,
        )
        ..cubicTo(
          19.7 * unit,
          4.3 * unit,
          19.7 * unit,
          5.6 * unit,
          19.0 * unit,
          6.3 * unit,
        )
        ..lineTo(7 * unit, 18.5 * unit)
        ..lineTo(3 * unit, 19.5 * unit)
        ..lineTo(4 * unit, 15.5 * unit)
        ..lineTo(15.5 * unit, 4.0 * unit)
        ..lineTo(16.5 * unit, 3.5 * unit),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant DeviceEditPencilPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 设置页复制设备信息的图标（对应 HTML `.device-info-copy`）。
///
/// 2026-10-28 用户口径：「复制按钮可爱一点」→「大一些，然后可爱一点」——原来是纯线稿，
/// 现在给两页纸各垫一层**浅色填充**（后页浅粉、前页奶油白），读成一枚双色小贴纸；
/// 颜色仍由调用方给（默认暖棕用于旧口径，设备设置页传珊瑚色）。
class DeviceCopyIconPainter extends CustomPainter {
  const DeviceCopyIconPainter({
    this.color = const Color(0xFFB16950),
    this.backFill = const Color(0x00FFFFFF),
    this.frontFill = const Color(0x00FFFFFF),
  });

  final Color color;

  /// 后页（左上那一页）的填充色；全透明 = 不填（保持旧线稿观感）。
  final Color backFill;

  /// 前页（右下那一页）的填充色；全透明 = 不填。
  final Color frontFill;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.45
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final unit = size.width / 24;
    final back = RRect.fromRectAndRadius(
      Rect.fromLTWH(5 * unit, 5 * unit, 11 * unit, 11 * unit),
      Radius.circular(2.4 * unit),
    );
    final front = RRect.fromRectAndRadius(
      Rect.fromLTWH(8 * unit, 8 * unit, 11 * unit, 11 * unit),
      Radius.circular(2.4 * unit),
    );
    // 后页填充 → 后页的「上 + 左」边（其余两边被前页压住，不画）→ 前页填充 → 前页描边。
    if (backFill.a > 0) {
      canvas.drawRRect(back, Paint()..color = backFill);
    }
    canvas.drawPath(
      Path()
        ..moveTo(5 * unit, 15 * unit)
        ..lineTo(5 * unit, 7 * unit)
        ..cubicTo(
          5 * unit,
          5.9 * unit,
          5.9 * unit,
          5 * unit,
          7 * unit,
          5 * unit,
        )
        ..lineTo(15 * unit, 5 * unit),
      paint,
    );
    if (frontFill.a > 0) {
      canvas.drawRRect(front, Paint()..color = frontFill);
    }
    canvas.drawRRect(front, paint);
  }

  @override
  bool shouldRepaint(covariant DeviceCopyIconPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.backFill != backFill ||
      oldDelegate.frontFill != frontFill;
}
