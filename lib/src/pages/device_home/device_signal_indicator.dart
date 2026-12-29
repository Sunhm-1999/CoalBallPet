import 'package:flutter/material.dart';

import '../../theme/pet_tokens.dart';
import 'device_runtime_status.dart';

/// 设备主页状态行里的信号图标（Wi-Fi / 4G）。
///
/// 按确认的参考稿方案 A 自绘：
/// * Wi-Fi：两道弧 + 圆点 + 左下小闪电，共 3 档；
/// * 4G：左上「4G」字样 + 四根递增圆角柱，共 4 档。
///
/// 在线时已点亮部分用品牌蓝、未点亮档位用浅灰轨道；离线或 0 档整组灰显。
/// 图标高度与手机顶部状态栏图标一致，见 [DeviceStatusMetrics.iconHeight]。
class DeviceSignalIndicator extends StatelessWidget {
  const DeviceSignalIndicator({
    super.key,
    required this.networkType,
    required this.level,
    required this.online,
    required this.semanticLabel,
    this.height = DeviceStatusMetrics.iconHeight,
  });

  final DeviceNetworkType networkType;
  final int level;
  final bool online;
  final String semanticLabel;
  final double height;

  @override
  Widget build(BuildContext context) {
    final bool cellular = networkType == DeviceNetworkType.cellular4g;
    final double width = height * (cellular ? 92 / 62 : 62 / 48);
    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          width: width,
          height: height,
          child: CustomPaint(
            painter: cellular
                ? _CellularSignalPainter(
                    level: level,
                    online: online,
                    activeColor: PetColors.deviceSignalOnline,
                    trackColor: PetColors.deviceSignalTrack,
                    offlineColor: PetColors.deviceSignalOffline,
                  )
                : _WifiSignalPainter(
                    level: level,
                    online: online,
                    activeColor: PetColors.deviceSignalOnline,
                    trackColor: PetColors.deviceSignalTrack,
                    offlineColor: PetColors.deviceSignalOffline,
                  ),
          ),
        ),
      ),
    );
  }
}

Color _partColor({
  required int partLevel,
  required int level,
  required bool online,
  required Color activeColor,
  required Color trackColor,
  required Color offlineColor,
}) {
  if (!online || level <= 0) return offlineColor;
  return level >= partLevel ? activeColor : trackColor;
}

class _WifiSignalPainter extends CustomPainter {
  const _WifiSignalPainter({
    required this.level,
    required this.online,
    required this.activeColor,
    required this.trackColor,
    required this.offlineColor,
  });

  final int level;
  final bool online;
  final Color activeColor;
  final Color trackColor;
  final Color offlineColor;

  Color _color(int partLevel) => _partColor(
    partLevel: partLevel,
    level: level,
    online: online,
    activeColor: activeColor,
    trackColor: trackColor,
    offlineColor: offlineColor,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.height / 48;
    canvas.save();
    canvas.scale(scale);

    void drawArc(
      Offset from,
      Offset to,
      double radius,
      double strokeWidth,
      Color color,
    ) {
      final Path path = Path()
        ..moveTo(from.dx, from.dy)
        ..arcToPoint(to, radius: Radius.circular(radius), clockwise: true);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
    }

    // 外弧（第 3 档）与内弧（第 2 档）。
    drawArc(
      const Offset(5, 10.8),
      const Offset(54, 10.8),
      48.8,
      8.5,
      _color(3),
    );
    drawArc(const Offset(17, 23), const Offset(44, 23), 30, 7.8, _color(2));

    // 圆点（第 1 档）。
    canvas.drawCircle(const Offset(31, 39.4), 5.6, Paint()..color = _color(1));

    // 左下小闪电（在线时与信号同色；离线 / 0 档整组灰显）。
    final bool muted = !online || level <= 0;
    final Color boltColor = muted ? offlineColor : activeColor;
    final Path bolt = Path()
      ..moveTo(10.8, 28.4)
      ..lineTo(3.2, 39.2)
      ..lineTo(7.8, 39.2)
      ..lineTo(5.4, 45.2)
      ..lineTo(13.4, 34.2)
      ..lineTo(8.9, 34.2)
      ..close();
    canvas.drawPath(bolt, Paint()..color = boltColor);
    canvas.drawPath(
      bolt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = boltColor,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WifiSignalPainter oldDelegate) =>
      oldDelegate.level != level ||
      oldDelegate.online != online ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.offlineColor != offlineColor;
}

class _CellularSignalPainter extends CustomPainter {
  const _CellularSignalPainter({
    required this.level,
    required this.online,
    required this.activeColor,
    required this.trackColor,
    required this.offlineColor,
  });

  final int level;
  final bool online;
  final Color activeColor;
  final Color trackColor;
  final Color offlineColor;

  static const List<Rect> _bars = <Rect>[
    Rect.fromLTWH(30, 44, 8, 14),
    Rect.fromLTWH(47, 34, 8, 24),
    Rect.fromLTWH(64, 23, 8, 35),
    Rect.fromLTWH(81, 12, 8, 46),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.height / 62;
    canvas.save();
    canvas.scale(scale);

    final bool muted = !online || level <= 0;
    final Color labelColor = muted ? offlineColor : activeColor;
    final TextPainter label = TextPainter(
      text: TextSpan(
        text: '4G',
        style: TextStyle(
          color: labelColor,
          fontSize: 30,
          fontWeight: FontWeight.w800,
          letterSpacing: -1.2,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final double baseline = label.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    label.paint(canvas, Offset(0, 29 - baseline));

    for (int i = 0; i < _bars.length; i += 1) {
      final Color color = _partColor(
        partLevel: i + 1,
        level: level,
        online: online,
        activeColor: activeColor,
        trackColor: trackColor,
        offlineColor: offlineColor,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(_bars[i], const Radius.circular(4)),
        Paint()..color = color,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CellularSignalPainter oldDelegate) =>
      oldDelegate.level != level ||
      oldDelegate.online != online ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.offlineColor != offlineColor;
}
