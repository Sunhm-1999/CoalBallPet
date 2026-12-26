import 'package:flutter/material.dart';

import '../theme/gradient_icon_tokens.dart';
import 'pet_gradient_glyph_plate.dart';

/// 统一「安全围栏」图标（房屋 + 护栏轮廓）。
///
/// 画布基于 21×21 设计坐标系：尖顶屋脊、两根外立柱、一根中间横梁与两根内
/// 立柱。与设备详情菜单「安全围栏」动作图标、地图右下角「安全围栏」功能按钮
/// 共用的唯一实现。颜色与描边由调用方传入，激活态（白描边）由按钮层通过
/// [color] 二次着色。
class SafetyFenceIcon extends StatelessWidget {
  const SafetyFenceIcon({
    super.key,
    this.color = const Color(0xFF4B5563),
    this.size = 21,
    this.strokeWidth = 1.8,
    this.glyphScale,
  });

  final Color color;
  final double size;
  final double strokeWidth;

  /// 渐变底板里负形图形的比例（占底板边长）；为 null 时用 0.92。
  ///
  /// 为什么默认 0.92：这是 21 单位的**描边稿**，路径四周自带约 10~15% 内边距，
  /// 按 Material 字形那档 0.72 缩会在底板上读成一小团细线。
  ///
  /// 调用点什么时候要传：与**同一排**的字形图标并排、需要视觉等大时（项圈详情
  /// 底栏四格、地图右侧四枚按钮），传 [PetGradientIcons.glyphScale] 左右的一档
  /// （本工程两处传 0.70），让这枚描边稿的墨水外接尺寸与 Material 字形（≈ 底板
  /// 的 60%）齐平；否则它会比旁边几枚明显大一圈。
  final double? glyphScale;

  @override
  Widget build(BuildContext context) {
    final glyph = CustomPaint(
      painter: SafetyFencePainter(color: color, strokeWidth: strokeWidth),
    );
    // 2026-12 图标口径（实色渐变扁平 + 单色负形图形）：够大的那几处套渐变底板 +
    // 暖白负形；行内小尺寸（默认 21dp）与压在地图/深色面上的白色态只画图形层，
    // 判定在 `PetGradientIcons.usesPlate` 里，调用点不用传开关。
    if (!PetGradientIcons.usesPlate(size, color)) {
      return SizedBox.square(dimension: size, child: glyph);
    }
    return PetGradientGlyphPlate(
      face: color,
      glyph: glyph,
      size: size,
      glyphScale: glyphScale ?? 0.92,
    );
  }
}

/// [SafetyFenceIcon] 的绘制实现：按 21×21 设计坐标线性缩放至实际画布，
/// 保证不同尺寸下屋脊、立柱与横梁的形状保持一致。
class SafetyFencePainter extends CustomPainter {
  const SafetyFencePainter({
    this.color = const Color(0xFF4B5563),
    this.strokeWidth = 1.8,
  });

  final Color color;
  final double strokeWidth;

  static const double _design = 21.0;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / _design;
    final sy = size.height / _design;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      // 左侧外立柱：y7（屋脊左底）→ 底部。
      ..moveTo(3 * sx, 20 * sy)
      ..lineTo(3 * sx, 7 * sy)
      // 屋脊：左底 → 顶点 → 右底。
      ..lineTo(11 * sx, 3 * sy)
      ..lineTo(19 * sx, 7 * sy)
      // 右侧外立柱：屋脊右底 → 底部。
      ..lineTo(19 * sx, 20 * sy)
      // 中间横梁。
      ..moveTo(3 * sx, 12 * sy)
      ..lineTo(19 * sx, 12 * sy)
      // 两根内立柱。
      ..moveTo(7 * sx, 5 * sy)
      ..lineTo(7 * sx, 20 * sy)
      ..moveTo(15 * sx, 5 * sy)
      ..lineTo(15 * sx, 20 * sy);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant SafetyFencePainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
