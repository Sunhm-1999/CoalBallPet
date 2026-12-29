import 'package:flutter/material.dart';

import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';

/// 设备主页状态行里的电池组件（高度与手机顶部状态栏图标一致，见
/// [DeviceStatusMetrics.iconHeight]）。
///
/// * 实心电量色胶囊 + 白色数字 + 右侧端子，充电中时右侧加一颗黑色小闪电；
/// * 电量 ≤20% 红、21–50% 橙、≥51% 绿；未知电量显示灰色「—」；
/// * 设备离线时整组灰显。
class DeviceBatteryIndicator extends StatelessWidget {
  const DeviceBatteryIndicator({
    super.key,
    required this.percent,
    required this.charging,
    required this.online,
    required this.semanticLabel,
    this.height = DeviceStatusMetrics.iconHeight,
  });

  final int? percent;
  final bool charging;
  final bool online;
  final String semanticLabel;
  final double height;

  @override
  Widget build(BuildContext context) {
    final int? value = percent?.clamp(0, 100);
    final bool known = value != null;
    final bool showCharging = charging && online && known;
    final Color color = (!online || value == null)
        ? PetColors.batteryUnknown
        : _batteryColor(value);
    final String text = known ? '$value' : '—';

    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Container(
              width: height * DeviceStatusMetrics.batteryWidthFactor,
              height: height,
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(horizontal: height * 0.12),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(height * 0.32),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text,
                  maxLines: 1,
                  style: TextStyle(
                    color: PetColors.surface,
                    fontSize: height * 0.62,
                    fontWeight: PetTextWeight.heavy,
                    height: 1,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(width: height * 0.045),
            Container(
              width: height * 0.12,
              height: height * 0.38,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(height),
              ),
            ),
            if (showCharging) ...<Widget>[
              SizedBox(width: height * 0.30),
              SizedBox(
                width: height * 0.66 * 0.611,
                height: height * 0.66,
                child: const CustomPaint(
                  painter: _BatteryBoltPainter(PetColors.batteryBolt),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Color _batteryColor(int value) {
    if (value <= 20) return PetColors.batteryLow;
    if (value <= 50) return PetColors.batteryMedium;
    return PetColors.batteryHigh;
  }
}

class _BatteryBoltPainter extends CustomPainter {
  const _BatteryBoltPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.height / 36;
    canvas.save();
    canvas.scale(scale);
    final Path bolt = Path()
      ..moveTo(16.2, 0)
      ..lineTo(0, 21.8)
      ..lineTo(9.4, 21.8)
      ..lineTo(5.4, 34)
      ..lineTo(21, 11.8)
      ..lineTo(11.6, 11.8)
      ..close();
    final Paint fill = Paint()..color = color;
    canvas.drawPath(bolt, fill);
    canvas.drawPath(
      bolt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BatteryBoltPainter oldDelegate) =>
      oldDelegate.color != color;
}
