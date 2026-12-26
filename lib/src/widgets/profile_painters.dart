import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

class PaymentSuccessMark extends StatelessWidget {
  const PaymentSuccessMark({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox.square(
      dimension: 66,
      child: CustomPaint(painter: PaymentSuccessPainter()),
    );
  }
}

class PaymentSuccessPainter extends CustomPainter {
  const PaymentSuccessPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    canvas.drawCircle(
      center,
      size.width * .43,
      Paint()
        ..color = const Color(0xFF5DA978)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width * .29, size.height * .51)
        ..lineTo(size.width * .43, size.height * .65)
        ..lineTo(size.width * .72, size.height * .34),
      Paint()
        ..color = const Color(0xFF4D9568)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class AddressPainter extends CustomPainter {
  const AddressPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24;
    Offset point(double x, double y) => Offset(x * scale, y * scale);
    final paint = Paint()
      ..color = const Color(0xFF4397F7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.85
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final pin = Path()
      ..moveTo(point(12, 21).dx, point(12, 21).dy)
      ..cubicTo(
        point(8, 17.3).dx,
        point(8, 17.3).dy,
        point(6, 13.5).dx,
        point(6, 13.5).dy,
        point(6, 10).dx,
        point(6, 10).dy,
      )
      ..cubicTo(
        point(6, 6.69).dx,
        point(6, 6.69).dy,
        point(8.69, 4).dx,
        point(8.69, 4).dy,
        point(12, 4).dx,
        point(12, 4).dy,
      )
      ..cubicTo(
        point(15.31, 4).dx,
        point(15.31, 4).dy,
        point(18, 6.69).dx,
        point(18, 6.69).dy,
        point(18, 10).dx,
        point(18, 10).dy,
      )
      ..cubicTo(
        point(18, 13.5).dx,
        point(18, 13.5).dy,
        point(16, 17.3).dx,
        point(16, 17.3).dy,
        point(12, 21).dx,
        point(12, 21).dy,
      );
    canvas.drawPath(pin, paint);
    canvas.drawCircle(point(12, 10), 2 * scale, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 全局统一设置按钮齿轮图标，与「我的」页右上角设置按钮保持一致。
class SettingsPainter extends CustomPainter {
  const SettingsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24;
    Offset point(double x, double y) => Offset(x * scale, y * scale);
    final paint = Paint()
      ..color = const Color(0xFF4397F7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.85 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // This follows the final profile-settings SVG path from the prototype.
    final gear = Path()..moveTo(point(19.2, 15).dx, point(19.2, 15).dy);
    gear
      ..arcToPoint(
        point(19.53, 16.82),
        radius: Radius.circular(1.65 * scale),
        clockwise: false,
      )
      ..lineTo(point(19.6, 16.89).dx, point(19.6, 16.89).dy)
      ..lineTo(point(16.89, 19.6).dx, point(16.89, 19.6).dy)
      ..lineTo(point(16.82, 19.53).dx, point(16.82, 19.53).dy)
      ..arcToPoint(
        point(14, 20.7),
        radius: Radius.circular(1.65 * scale),
        clockwise: false,
      )
      ..lineTo(point(14, 20.8).dx, point(14, 20.8).dy)
      ..lineTo(point(10, 20.8).dx, point(10, 20.8).dy)
      ..lineTo(point(10, 20.7).dx, point(10, 20.7).dy)
      ..arcToPoint(
        point(7.18, 19.53),
        radius: Radius.circular(1.65 * scale),
        clockwise: false,
      )
      ..lineTo(point(7.11, 19.6).dx, point(7.11, 19.6).dy)
      ..lineTo(point(4.4, 16.89).dx, point(4.4, 16.89).dy)
      ..lineTo(point(4.47, 16.82).dx, point(4.47, 16.82).dy)
      ..arcToPoint(
        point(3.3, 14),
        radius: Radius.circular(1.65 * scale),
        clockwise: false,
      )
      ..lineTo(point(3.2, 14).dx, point(3.2, 14).dy)
      ..lineTo(point(3.2, 10).dx, point(3.2, 10).dy)
      ..lineTo(point(3.3, 10).dx, point(3.3, 10).dy)
      ..arcToPoint(
        point(4.47, 7.18),
        radius: Radius.circular(1.65 * scale),
        clockwise: false,
      )
      ..lineTo(point(4.4, 7.11).dx, point(4.4, 7.11).dy)
      ..lineTo(point(7.11, 4.4).dx, point(7.11, 4.4).dy)
      ..lineTo(point(7.18, 4.47).dx, point(7.18, 4.47).dy)
      ..arcToPoint(
        point(10, 3.3),
        radius: Radius.circular(1.65 * scale),
        clockwise: false,
      )
      ..lineTo(point(10, 3.2).dx, point(10, 3.2).dy)
      ..lineTo(point(14, 3.2).dx, point(14, 3.2).dy)
      ..lineTo(point(14, 3.3).dx, point(14, 3.3).dy)
      ..arcToPoint(
        point(16.82, 4.47),
        radius: Radius.circular(1.65 * scale),
        clockwise: false,
      )
      ..lineTo(point(16.89, 4.4).dx, point(16.89, 4.4).dy)
      ..lineTo(point(19.6, 7.11).dx, point(19.6, 7.11).dy)
      ..lineTo(point(19.53, 7.18).dx, point(19.53, 7.18).dy)
      ..arcToPoint(
        point(20.7, 10),
        radius: Radius.circular(1.65 * scale),
        clockwise: false,
      )
      ..lineTo(point(20.8, 10).dx, point(20.8, 10).dy)
      ..lineTo(point(20.8, 14).dx, point(20.8, 14).dy)
      ..lineTo(point(20.7, 14).dx, point(20.7, 14).dy)
      ..arcToPoint(
        point(19.2, 15),
        radius: Radius.circular(1.65 * scale),
        clockwise: false,
      )
      ..close();
    canvas.drawPath(gear, paint);
    canvas.drawCircle(point(12, 12), 3.25 * scale, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class AccountChevronPainter extends CustomPainter {
  const AccountChevronPainter({
    this.color = PetColors.coralDeep,
    this.strokeWidth = 2,
  });

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final centerY = size.height / 2;
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.31, size.height * 0.23)
        ..quadraticBezierTo(
          size.width * 0.48,
          size.height * 0.39,
          size.width * 0.68,
          centerY,
        )
        ..quadraticBezierTo(
          size.width * 0.48,
          size.height * 0.61,
          size.width * 0.31,
          size.height * 0.77,
        ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant AccountChevronPainter oldDelegate) =>
      color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
}

/// 微信官方双气泡字形（24×24 网格，白色气泡 + 用底板色挖出的两只眼睛）。
///
/// 两处用法共用这一份字形：支付按钮里画白字标（默认眼孔取按钮绿），收银台的
/// 「面性」徽标里把它压在 [PetPaymentBrand.wechatBadge] 方块上（眼孔传方块色）。
class WechatPayPainter extends CustomPainter {
  const WechatPayPainter({
    this.fill = Colors.white,
    this.cutout = PetPaymentBrand.wechat,
  });

  /// 气泡填充色（默认白字标）。
  final Color fill;

  /// 眼睛挖孔色：必须等于所在底板的颜色，否则两只眼睛会露成一块异色。
  final Color cutout;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()..color = fill;
    final back = Path()
      ..moveTo(10.1, 4.2)
      ..cubicTo(6.1, 4.2, 2.9, 6.7, 2.9, 9.9)
      ..cubicTo(2.9, 11.7, 3.9, 13.4, 5.6, 14.4)
      ..relativeLineTo(-.7, 2.3)
      ..relativeLineTo(2.6, -1.3)
      ..cubicTo(8.3, 15.6, 9.2, 15.8, 10.1, 15.8)
      ..relativeLineTo(.5, 0)
      ..arcToPoint(
        const Offset(10.4, 14.4),
        radius: const Radius.circular(5.2),
        clockwise: true,
      )
      ..cubicTo(10.4, 11.1, 13.4, 8.4, 17.2, 8.2)
      ..cubicTo(16.3, 5.9, 13.5, 4.2, 10.1, 4.2)
      ..close();
    canvas.drawPath(back, paint);
    final cutoutPaint = Paint()..color = cutout;
    canvas.drawCircle(const Offset(7.7, 7.2), 1, cutoutPaint);
    canvas.drawCircle(const Offset(12.5, 7.2), 1, cutoutPaint);

    final front = Path()
      ..moveTo(21.1, 14.4)
      ..cubicTo(21.1, 11.6, 18.4, 9.3, 15.1, 9.3)
      ..cubicTo(11.8, 9.3, 9.1, 11.6, 9.1, 14.4)
      ..cubicTo(9.1, 17.2, 11.8, 19.5, 15.1, 19.5)
      ..cubicTo(15.8, 19.5, 16.5, 19.4, 17.2, 19.2)
      ..lineTo(19.4, 20.3)
      ..lineTo(18.8, 18.3)
      ..cubicTo(20.2, 17.4, 21.1, 16, 21.1, 14.4)
      ..close();
    canvas.drawPath(front, paint);
    canvas.drawCircle(const Offset(13.1, 12.1), .8, cutoutPaint);
    canvas.drawCircle(const Offset(17.1, 12.1), .8, cutoutPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant WechatPayPainter oldDelegate) =>
      fill != oldDelegate.fill || cutout != oldDelegate.cutout;
}

class AlipayPayPainter extends CustomPainter {
  const AlipayPayPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final path = Path()
      ..moveTo(19.695, 15.07)
      ..cubicTo(23.121, 16.228, 23.898, 16.29, 23.898, 16.29)
      ..lineTo(23.898, 3.846)
      ..cubicTo(23.898, 1.722, 22.193, .001, 20.088, .001)
      ..lineTo(3.914, .001)
      ..cubicTo(1.808, .001, .102, 1.722, .102, 3.846)
      ..lineTo(.102, 20.156)
      ..cubicTo(.102, 22.279, 1.808, 24.001, 3.915, 24.001)
      ..lineTo(20.088, 24.001)
      ..cubicTo(22.193, 24.001, 23.898, 22.279, 23.898, 20.156)
      ..lineTo(23.898, 19.999)
      ..cubicTo(23.898, 18.277, 17.708, 17.397, 14.583, 15.88)
      ..cubicTo(12.487, 18.482, 9.783, 20.061, 6.976, 20.061)
      ..cubicTo(2.226, 20.061, .615, 15.871, 2.864, 13.112)
      ..cubicTo(3.354, 12.51, 4.188, 11.937, 5.481, 11.615)
      ..cubicTo(7.506, 11.113, 10.728, 11.928, 13.747, 12.932)
      ..arcToPoint(
        const Offset(15.088, 9.63),
        radius: const Radius.circular(16.796),
        clockwise: false,
      )
      ..lineTo(5.781, 9.63)
      ..lineTo(5.781, 8.678)
      ..lineTo(10.58, 8.678)
      ..lineTo(10.58, 6.975)
      ..lineTo(4.77, 6.975)
      ..lineTo(4.77, 6.022)
      ..lineTo(10.58, 6.022)
      ..lineTo(10.58, 3.591)
      ..cubicTo(10.58, 3.591, 10.58, 3.182, 10.991, 3.182)
      ..lineTo(13.338, 3.182)
      ..lineTo(13.338, 6.022)
      ..lineTo(19.082, 6.022)
      ..lineTo(19.082, 6.973)
      ..lineTo(13.338, 6.973)
      ..lineTo(13.338, 8.677)
      ..lineTo(18.028, 8.677)
      ..arcToPoint(
        const Offset(16.042, 13.737),
        radius: const Radius.circular(19.453),
        clockwise: true,
      )
      ..cubicTo(17.466, 14.257, 18.744, 14.748, 19.696, 15.07)
      ..moveTo(5.886, 13.038)
      ..cubicTo(5.29, 13.098, 4.176, 13.363, 3.565, 13.907)
      ..cubicTo(1.735, 15.515, 2.83, 18.457, 6.533, 18.457)
      ..cubicTo(8.684, 18.457, 10.834, 17.069, 12.523, 14.847)
      ..cubicTo(10.12, 13.665, 8.085, 12.819, 5.886, 13.038)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// App Store 支付图标（白色 Apple logo，24×24 网格，与微信/支付宝图标同构）。
class ApplePayPainter extends CustomPainter {
  const ApplePayPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final path = Path()
      ..moveTo(18.71, 19.5)
      ..cubicTo(17.88, 20.74, 17.0, 21.95, 15.66, 21.97)
      ..cubicTo(14.32, 22.0, 13.89, 21.18, 12.37, 21.18)
      ..cubicTo(10.84, 21.18, 10.37, 21.95, 9.1, 22.0)
      ..cubicTo(7.79, 22.05, 6.8, 20.68, 5.96, 19.47)
      ..cubicTo(4.25, 17.0, 2.94, 12.45, 4.7, 9.39)
      ..cubicTo(5.57, 7.87, 7.13, 6.91, 8.82, 6.88)
      ..cubicTo(10.1, 6.86, 11.32, 7.75, 12.11, 7.75)
      ..cubicTo(12.89, 7.75, 14.37, 6.68, 15.92, 6.84)
      ..cubicTo(16.57, 6.87, 18.39, 7.1, 19.56, 8.82)
      ..cubicTo(19.47, 8.88, 17.39, 10.1, 17.41, 12.63)
      ..cubicTo(17.44, 15.65, 20.06, 16.66, 20.09, 16.67)
      ..cubicTo(20.06, 16.74, 19.67, 18.11, 18.71, 19.5)
      ..close()
      ..moveTo(13.0, 3.5)
      ..cubicTo(13.73, 2.67, 14.94, 2.04, 15.94, 2.0)
      ..cubicTo(16.07, 3.17, 15.6, 4.35, 14.9, 5.19)
      ..cubicTo(14.21, 6.04, 13.07, 6.7, 11.95, 6.61)
      ..cubicTo(11.8, 5.46, 12.26, 4.26, 13.0, 3.5)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 「面性」微信徽标：品牌绿圆角方块 + 官方双气泡字标。
///
/// 用户口径 2026-10-28：收银台「支付方式」两行改用 iconfont 的**面性**图标——一枚
/// 图标自己就是「品牌色圆角方块 + 挖空的白色字标」，不再额外垫底板，也不再用
/// 「微 / 支」两个汉字冒充图标。方块色取 [PetPaymentBrand.wechatBadge]（用户提供的
/// 图标原色）；字标直接复用 [WechatPayPainter] 的官方双气泡几何（眼孔传方块色），
/// 保证气泡字形全 App 只有一份。
class WechatBadgePainter extends CustomPainter {
  const WechatBadgePainter({this.color = PetPaymentBrand.wechatBadge});

  final Color color;

  /// 方块圆角（24 网格）：与支付宝那枚同档（196.9664 / 1024 ≈ 19.23 百分比），两枚
  /// 上下叠在支付方式列表里才不会一个圆一个方。
  static const double radius = 4.62;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 24, 24),
        const Radius.circular(radius),
      ),
      Paint()..color = color,
    );
    // 官方双气泡：眼孔用方块色挖出来，和桌面图标里的微信徽标一致。
    WechatPayPainter(cutout: color).paint(canvas, const Size.square(24));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant WechatBadgePainter oldDelegate) =>
      color != oldDelegate.color;
}

/// 「面性」支付宝徽标：用户 2026-10-28 提供的 iconfont 图标（1024 网格）。
///
/// 整枚图标就是这一条路径：蓝色圆角方块 + 挖空（反向子路径）的白色「支」，所以只
/// 需要一次填充，不垫底板、不加描边。坐标由 SVG `d` 等值换算（相对命令转绝对、
/// `A` 弧转 `arcToPoint`，仅保留两位小数），未做任何形变；填充规则与原 SVG 一致，
/// 走 Flutter 默认的 nonZero，挖空区域才留得出来。
class AlipayBadgePainter extends CustomPainter {
  const AlipayBadgePainter({this.color = PetPaymentBrand.alipayBadge});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 1024, size.height / 1024);
    final path = Path()
      ..moveTo(1024.05, 701.03)
      ..lineTo(1024.05, 196.86)
      ..arcToPoint(
        const Offset(827.14, 0),
        radius: const Radius.circular(196.97),
        largeArc: false,
        clockwise: false,
      )
      ..lineTo(196.86, 0)
      ..arcToPoint(
        const Offset(0, 196.86),
        radius: const Radius.circular(196.97),
        largeArc: false,
        clockwise: false,
      )
      ..lineTo(0, 827.14)
      ..arcToPoint(
        const Offset(196.86, 1024),
        radius: const Radius.circular(196.92),
        largeArc: false,
        clockwise: false,
      )
      ..lineTo(827.14, 1024)
      ..arcToPoint(
        const Offset(1020.98, 861.9),
        radius: const Radius.circular(197.12),
        largeArc: false,
        clockwise: false,
      )
      ..cubicTo(968.76, 839.27, 742.45, 741.58, 624.54, 685.26)
      ..cubicTo(534.84, 793.96, 440.83, 859.19, 299.21, 859.19)
      ..cubicTo(157.59, 859.19, 63.03, 771.94, 74.39, 665.14)
      ..cubicTo(81.87, 595.1, 129.95, 480.56, 338.69, 500.17)
      ..cubicTo(448.77, 510.52, 499.1, 531.05, 588.85, 560.69)
      ..cubicTo(612.04, 518.09, 631.35, 471.24, 645.99, 421.43)
      ..lineTo(248.06, 421.43)
      ..lineTo(248.06, 382)
      ..lineTo(444.98, 382)
      ..lineTo(444.98, 311.14)
      ..lineTo(204.8, 311.14)
      ..lineTo(204.8, 267.78)
      ..lineTo(444.93, 267.78)
      ..lineTo(444.93, 165.63)
      ..cubicTo(444.93, 165.63, 447.08, 149.66, 464.74, 149.66)
      ..lineTo(563.2, 149.66)
      ..lineTo(563.2, 267.78)
      ..lineTo(819.2, 267.78)
      ..lineTo(819.2, 311.19)
      ..lineTo(563.2, 311.19)
      ..lineTo(563.2, 381.95)
      ..lineTo(772.04, 381.95)
      ..arcToPoint(
        const Offset(687.21, 594.64),
        radius: const Radius.circular(805.99),
        largeArc: false,
        clockwise: true,
      )
      ..cubicTo(747.88, 616.65, 1024, 701.03, 1024, 701.03)
      ..close()
      ..moveTo(283.55, 791.6)
      ..cubicTo(133.89, 791.6, 110.23, 697.14, 118.17, 657.66)
      ..cubicTo(126, 618.34, 169.37, 567.04, 252.57, 567.04)
      ..cubicTo(348.16, 567.04, 433.82, 591.51, 536.63, 641.59)
      ..cubicTo(464.44, 735.59, 375.71, 791.6, 283.55, 791.6)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant AlipayBadgePainter oldDelegate) =>
      color != oldDelegate.color;
}
