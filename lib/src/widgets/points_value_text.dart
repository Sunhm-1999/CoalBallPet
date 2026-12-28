import 'package:flutter/widgets.dart';

import '../theme/pet_tokens.dart';

import '../theme/pet_typography.dart';

/// 毛球数量数值的圆体（Baloo 2）数字与「万」字之间的额外留白（相对字号）。
///
/// Baloo 2 数字字形右侧几乎没有侧边距，紧跟 CJK 的「万」会显得贴死；
/// 仅对含「万」的毛球数量展示生效，其余文本不加。
const double pointsWanGapFactor = 0.06;

/// Baloo 2 空格字形步进 = 字号的 0.2 倍；以 0.3 倍字号渲染一个空格，
/// 实际间距 ≈ 0.3 × 0.2 = 0.06 倍数字字号（[pointsWanGapFactor]），
/// 且随 textScaler/字号等比缩放。
const double _wanSpaceSizeFactor = pointsWanGapFactor / 0.2;

/// 判断 [value] 是否为需要「万」单独字形处理的毛球数量文本：
/// 含「万」且基础样式是圆体数字字体（[PetFonts.round]）。
bool isPointsRoundValue(String value, TextStyle? style) =>
    value.contains('万') && style?.fontFamily == PetFonts.round;

/// 「万」字在圆润 CJK 字体（[PetFonts.roundUnit]）下的字重：数字字重
/// ≥800（Baloo 2 ExtraBold/Black 观感厚重）时配 Black(900)，其余配
/// Bold(700)，避免单位比数字明显偏轻或偏重。
FontWeight pointsWanWeight(TextStyle style) {
  final weight = style.fontWeight;
  if (weight == null) return PetTextWeight.heavy;
  return weight == PetTextWeight.heavy || weight == PetTextWeight.heavy
      ? PetTextWeight.heavy
      : PetTextWeight.bold;
}

/// 「万」字专用样式：字号/行高/颜色与数字一致，仅把字体换成圆润 CJK
/// 字形并按数字字重匹配 [pointsWanWeight]。
TextStyle pointsWanStyle(TextStyle style) => style.copyWith(
  fontFamily: PetFonts.roundUnit,
  fontWeight: pointsWanWeight(style),
);

/// 「万」与前面数字之间的间距（一个缩小字号的 Baloo 2 空格字形，
/// 宽度 ≈ 数字字号的 [pointsWanGapFactor]）。
TextSpan pointsWanGapSpan(TextStyle style) => TextSpan(
  text: ' ',
  style: TextStyle(
    fontSize: (style.fontSize ?? PetTextSize.body) * _wanSpaceSizeFactor,
  ),
);

/// 按圆体数字样式渲染毛球数量文本的「万」字（[PointsValueText]）与
/// 暖色逐位数字共用的小部件：无「万」或非圆体样式时完全等价普通 [Text]。
class PointsValueText extends StatelessWidget {
  const PointsValueText(
    this.value, {
    this.style,
    this.textAlign,
    this.softWrap,
    this.overflow,
    this.maxLines,
    this.textScaler,
    super.key,
  });

  final String value;
  final TextStyle? style;
  final TextAlign? textAlign;
  final bool? softWrap;
  final TextOverflow? overflow;
  final int? maxLines;
  final TextScaler? textScaler;

  @override
  Widget build(BuildContext context) {
    if (!isPointsRoundValue(value, style)) {
      return Text(
        value,
        style: style,
        textAlign: textAlign,
        softWrap: softWrap,
        overflow: overflow,
        maxLines: maxLines,
        textScaler: textScaler,
      );
    }
    final s = style!;
    final unitAt = value.indexOf('万');
    return Text.rich(
      TextSpan(
        children: [
          if (unitAt > 0) TextSpan(text: value.substring(0, unitAt)),
          pointsWanGapSpan(s),
          TextSpan(text: '万', style: pointsWanStyle(s)),
          if (unitAt + 1 < value.length)
            TextSpan(text: value.substring(unitAt + 1)),
        ],
      ),
      style: s,
      textAlign: textAlign,
      softWrap: softWrap,
      overflow: overflow,
      maxLines: maxLines,
      textScaler: textScaler,
    );
  }
}
