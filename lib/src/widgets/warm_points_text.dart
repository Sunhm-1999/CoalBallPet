import 'package:flutter/widgets.dart';

import '../theme/pet_tokens.dart';
import 'points_value_text.dart';

const List<Color> warmPointsDigitColors = <Color>[
  Color(0xFFFA5E45),
  Color(0xFFF58A4B),
  Color(0xFFE5A72F),
  Color(0xFFED718D),
];

const Color warmPointsSeparatorColor = Color(0xFFC5886A);

List<InlineSpan> warmPointsTextSpans(String value) {
  var digitIndex = 0;
  return value.runes
      .map((rune) {
        final character = String.fromCharCode(rune);
        final isDigit = rune >= 0x30 && rune <= 0x39;
        final color = isDigit
            ? warmPointsDigitColors[digitIndex++ % warmPointsDigitColors.length]
            : warmPointsSeparatorColor;
        return TextSpan(
          text: character,
          style: TextStyle(color: color),
        );
      })
      .toList(growable: false);
}

/// 暖色逐位数字的「万」字处理：仅当 [value] 含「万」且 [style] 为圆体数字
/// 样式（[PetFonts.round]）时，把「万」拆成独立字形（圆润 CJK 字体
/// [PetFonts.roundUnit]，颜色仍是分隔符色），并在数字与「万」之间留出
/// 一点间距；其余情况与 [warmPointsTextSpans] 完全一致（如正文句子里
/// 以非圆体样式混排的暖色数字）。
List<InlineSpan> warmPointsValueSpans(String value, TextStyle? style) {
  if (!isPointsRoundValue(value, style)) return warmPointsTextSpans(value);
  final s = style!;
  final unitAt = value.indexOf('万');
  return [
    ...warmPointsTextSpans(value.substring(0, unitAt)),
    pointsWanGapSpan(s),
    TextSpan(
      text: '万',
      style: pointsWanStyle(s).copyWith(color: warmPointsSeparatorColor),
    ),
    if (unitAt + 1 < value.length)
      ...warmPointsTextSpans(value.substring(unitAt + 1)),
  ];
}

class WarmPointsText extends StatelessWidget {
  const WarmPointsText(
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
    return Text.rich(
      TextSpan(children: warmPointsValueSpans(value, style)),
      style: style,
      textAlign: textAlign,
      softWrap: softWrap,
      overflow: overflow,
      maxLines: maxLines,
      textScaler: textScaler,
    );
  }
}
