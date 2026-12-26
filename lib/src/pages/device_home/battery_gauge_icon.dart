import 'package:flutter/material.dart';

import '../../theme/pet_tokens.dart';

/// 设备电量图标（旧设备卡同款）。
///
/// 26×14 的细描边电池：外框 + 右侧 2dp 电极 + 按电量比例填充（38% 透明度）。
/// 与 `BatteryGlyphIcon`（设计稿复刻的实心电池）不是同一套；设备卡、设备主页
/// 浮标统一用这个，保证「无数据 = 空电池」「有数据按比例填充」语义一致。
class BatteryGaugeIcon extends StatelessWidget {
  const BatteryGaugeIcon({
    required this.value,
    required this.color,
    this.width = 26,
    this.height = 14,
    this.backgroundColor = PetColors.surface,
    this.semanticLabel,
    super.key,
  });

  /// 0–100；超出范围自动 clamp。
  final int value;
  final Color color;
  final double width;
  final double height;

  /// 电池内部底色；放在非白底上时传所在卡片的底色。
  final Color backgroundColor;

  /// 无障碍文案；为 null 时按装饰图标处理。
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final Widget icon = SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _BatteryGaugePainter(
          value: value.clamp(0, 100),
          color: color,
          backgroundColor: backgroundColor,
        ),
      ),
    );
    final String? label = semanticLabel;
    if (label == null) return ExcludeSemantics(child: icon);
    return Semantics(label: label, image: true, child: icon);
  }
}

/// 旧设备卡电池的绘制：26×14，外框 + 右侧电极 + 按电量比例填充。
///
/// 小尺寸下不描内框，未点亮部分用底色填充，避免描边发虚；右侧保留 2dp 电极，
/// 否则会读成进度条。
class _BatteryGaugePainter extends CustomPainter {
  const _BatteryGaugePainter({
    required this.value,
    required this.color,
    required this.backgroundColor,
  });

  final int value;
  final Color color;
  final Color backgroundColor;

  @override
  void paint(Canvas canvas, Size size) {
    final double strokeWidth = size.height <= 15 ? 1.3 : 1.5;
    final double inset = strokeWidth / 2;
    // 右侧电极：2dp 宽 + 0.2dp 间隙，宽度从电池本体里让出来。
    final double capWidth = size.width >= 24 ? 2.0 : 1.6;
    const double capGap = 0.2;
    final Rect body = Rect.fromLTWH(
      inset,
      inset,
      size.width - capWidth - capGap - strokeWidth,
      size.height - strokeWidth,
    );
    final RRect outer = RRect.fromRectAndRadius(
      body,
      Radius.circular(size.height * 0.3),
    );
    canvas.drawRRect(outer, Paint()..color = backgroundColor);

    final Rect inner = body.deflate(strokeWidth);
    final double fillWidth = inner.width * value / 100;
    canvas.save();
    canvas.clipRRect(outer);
    canvas.drawRect(
      Rect.fromLTWH(inner.left, inner.top, fillWidth, inner.height),
      Paint()..color = color.withValues(alpha: 0.38),
    );
    canvas.restore();

    canvas.drawRRect(
      outer,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    // 电极画在本体描边之后，从描边外沿再留 0.2dp，避免被盖住或接缝发黑。
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          body.right + strokeWidth / 2 + capGap,
          size.height / 2 - size.height * 0.21,
          capWidth,
          size.height * 0.42,
        ),
        Radius.circular(capWidth / 2),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _BatteryGaugePainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.color != color ||
      oldDelegate.backgroundColor != backgroundColor;
}
