import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

import '../theme/pet_typography.dart';

/// 圆形**双圈水印章**：外圈粗、内圈细，中间横排一行文案，整体轻微倾斜。
///
/// 两处共用这一份形态（AGENTS §56/§57：同构第二处即收敛）：
/// * 品种百科列表卡右下角的「在养」章（用户口径 2026-10-19：「就跟盖章一样，在卡片的
///   右下方盖一个章的水印」）——默认参数就是那枚小章（64dp / 15 号 / 42% 透明）；
/// * 「能不能吃」拍照识别结果页照片白卡右下角的结论章（用户口径 2026-10-23：「我要的
///   水印是圆形的呀，跟品种百科里面的一样，然后里面是文案」）——那一处传更大的尺寸、
///   1.0 的不透明度，让三档结论色按原色压出来。
///
/// 圆章只画轮廓与文案：颜色由调用方给（品种卡是品牌珊瑚，结果页是三档结论色），
/// 不在这里预设任何语义色。
class PetCircleStamp extends StatelessWidget {
  const PetCircleStamp({
    required this.label,
    required this.color,
    this.size = _defaultSize,
    this.fontSize = _defaultFontSize,
    this.letterSpacing = _defaultLetterSpacing,
    this.opacity = _defaultOpacity,
    this.tilt = _defaultTilt,
    super.key,
  });

  /// 章里横排的那一行文案（中文两到三个字、英文一两个词）。
  final String label;

  /// 圈线与文案的颜色。
  final Color color;

  /// 章的直径（旋转前的圆形边长）。
  final double size;

  /// 文案字号；长文案再由 [FittedBox] 压到内圈里。
  final double fontSize;

  /// 文案字间距。
  final double letterSpacing;

  /// 整枚章的透明度：1.0 表示按 [color] 原色盖出来。
  final double opacity;

  /// 倾斜角（弧度）：轻微旋转才像手盖上去的章，完全水平读起来像按钮。
  final double tilt;

  /// 品种百科那枚小章的默认直径。
  static const double _defaultSize = 64;

  /// 与 64dp 章配套的字号（「在养」两个字）。
  static const double _defaultFontSize = PetTextSize.body;

  static const double _defaultLetterSpacing = 2;

  /// 水印透明度：能一眼看到，但不会压住卡片上的正文。
  static const double _defaultOpacity = 0.42;

  /// 约 -11.5°。
  static const double _defaultTilt = -0.2;

  /// 内圈相对章径的缩进比例：64dp 章时正好是 6dp。
  static const double _innerRingInsetRatio = 0.094;

  /// 圈线粗相对章径的比例：64dp 章时外圈 2dp、内圈 1dp。
  static const double _strokeRatio = 0.031;

  @override
  Widget build(BuildContext context) {
    // 文案可用宽度 = 内圈直径再去掉 4dp 余量：长英文（`Careful` / `Never`）由
    // [FittedBox] 等比缩小，保证任何语言下都不会压到圈线上，更不会撑出白卡。
    final innerWidth = size * (1 - _innerRingInsetRatio * 2) - PetSpacing.s1;
    return IgnorePointer(
      child: Transform.rotate(
        angle: tilt,
        alignment: Alignment.center,
        child: Opacity(
          opacity: opacity,
          child: SizedBox(
            width: size,
            height: size,
            child: CustomPaint(
              painter: _CircleStampPainter(
                color: color,
                diameter: size,
                strokeRatio: _strokeRatio,
                innerRingInsetRatio: _innerRingInsetRatio,
              ),
              child: Center(
                child: SizedBox(
                  width: innerWidth,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      textScaler: PetType.fixedTextScaler,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: color,
                        fontSize: fontSize,
                        height: PetTextHeight.fixed,
                        fontWeight: PetTextWeight.heavy,
                        letterSpacing: letterSpacing,
                        fontFamily: PetFonts.sans,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 圆章轮廓：外圈粗一点、内圈细一点，中间留给文案。
///
/// 线宽与内圈缩进都按章径等比缩放，所以同一份 painter 既能画 64dp 的小章，也能画
/// 结果页那枚 112dp 的大章，比例不会走形。
class _CircleStampPainter extends CustomPainter {
  const _CircleStampPainter({
    required this.color,
    required this.diameter,
    required this.strokeRatio,
    required this.innerRingInsetRatio,
  });

  final Color color;
  final double diameter;
  final double strokeRatio;
  final double innerRingInsetRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final strokeWidth = size.width * strokeRatio;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(
      center,
      size.width / 2 - strokeWidth / 2,
      paint..strokeWidth = strokeWidth,
    );
    canvas.drawCircle(
      center,
      size.width / 2 - size.width * innerRingInsetRatio,
      paint..strokeWidth = strokeWidth / 2,
    );
  }

  @override
  bool shouldRepaint(covariant _CircleStampPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.diameter != diameter ||
      oldDelegate.strokeRatio != strokeRatio ||
      oldDelegate.innerRingInsetRatio != innerRingInsetRatio;
}
