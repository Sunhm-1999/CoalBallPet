import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

import '../theme/pet_typography.dart';

/// 全 App 唯一的图标组件：`Icon` 的逐参兼容替代品。
///
/// 2026-12-23「清白」主题起统一为**单色线性字形**：不再铺彩色渐变底板，也不再给
/// 行内图标套渐变。调用点仍可传 `plate`，但只作为历史参数保留；所有图标的占位尺寸
/// 与语义参数不变。
///
/// ## 口径
///
/// 用户口径 2026-12：「app 内所有能见的图标，什么底栏的、分签的，都改成实色渐变扁平，
/// 图形层叫单色负形图形」。材质 token 全在 [PetGradientIcons]（色值 / 比例 / 阈值都在
/// `theme/` 里，AGENTS §51：UI 层不写死颜色与几何），本组件只负责**怎么画**：
///
/// * **够大的图标（≥ [PetGradientIcons.plateMinSize]）**：一枚实色渐变圆角底板
///   （左上亮 → 右下深，同色相）+ 一个暖白负形图形。底板是一层、图形是一层，
///   没有描边、没有高光、没有内暗、没有投影——扁平口径里的「层」只有这两层。
/// * **行内小图标**：只画图形层（同一条实色渐变），不铺底板。小方块会把文字行读成
///   一条彩色砖带，而且图形会被压到 8~10dp 读不出来（见 [PetGradientIcons.plateMinSize]）。
/// * **压在彩色面上的白色图标**：直接画纯白负形、不铺渐变（那块面本身就是底板），
///   见 [PetGradientIcons.isInverse]。
///
/// ## 与 `Icon` 的一致性
///
/// 调用点原来的 `color` / `size` / `semanticLabel` / `shadows` / `textDirection` /
/// `applyTextScaling` / `blendMode` / `fill` / `weight` / `grade` / `opticalSize` /
/// `fontWeight` 全部原样生效：`IconTheme` 解析（尺寸、颜色、opacity、四个可变轴）
/// 逐行照搬 `Icon`，颜色语义、尺寸占位、无障碍与 `Icon` **逐参数一致**。
///
/// 布局占位恒为 `size × size`（[SizedBox]），底板只在这个方框内绘制，因此 435 处
/// 调用点的行高、列宽、对齐一行不动。
///
/// 历史：2026-10-19 起本组件曾画「平涂 + 暖墨勾线」的漫画贴纸口径（墨线宽度随边长
/// 缩放的那套 token 在 2026-12 随本文件一起下线）；现在同一个入口换成了实色渐变扁平。
///
/// 字形里**没有**、必须自己描的矢量图形：走 `PetGradientGlyphPlate`（同一套底板 +
/// 单色负形，图形层换成任意自绘 `CustomPainter`），不另起第二套画法。
class ComicIcon extends StatelessWidget {
  /// 创建一个实色渐变扁平图标；参数与 [Icon] 一一对应，另外多一个底板覆盖项。
  const ComicIcon(
    this.icon, {
    super.key,
    this.size,
    this.fill,
    this.weight,
    this.grade,
    this.opticalSize,
    this.color,
    this.shadows,
    this.semanticLabel,
    this.textDirection,
    this.applyTextScaling,
    this.blendMode,
    this.fontWeight,
    this.plate,
  }) : assert(fill == null || (0.0 <= fill && fill <= 1.0)),
       assert(weight == null || (0.0 < weight)),
       assert(opticalSize == null || (0.0 < opticalSize));

  /// 要绘制的字形；为 null 时与 [Icon] 一样只占一个 `size × size` 的空位。
  final IconData? icon;

  /// 图标框边长；为 null 时取最近的 `IconTheme` 尺寸，再回落到 [kDefaultFontSize]。
  ///
  /// 这是**布局占位**：底板与图形都在这个方框里按比例绘制，不会外溢。
  final double? size;

  /// Material Symbols 的 `FILL` 轴；原样透传。
  final double? fill;

  /// Material Symbols 的 `wght` 轴；原样透传。
  final double? weight;

  /// Material Symbols 的 `GRAD` 轴；原样透传。
  final double? grade;

  /// Material Symbols 的 `opsz` 轴；原样透传。
  final double? opticalSize;

  /// 图标基色：决定**渐变底板的色相**（底色亮端 = 基色提亮、暗端 = 基色压深），
  /// 也就是这个图标唯一的颜色语义；为 null 时取最近的 `IconTheme` 颜色。
  final Color? color;

  /// 图形阴影；原样透传（只作用于图形层，不作用于底板）。
  final List<Shadow>? shadows;

  /// 无障碍标签；行为与 [Icon] 相同。
  final String? semanticLabel;

  /// 文字方向；为 null 时取 [Directionality]。
  final TextDirection? textDirection;

  /// 是否跟随系统字号缩放；为 null 时取 `IconTheme` 的口径。
  final bool? applyTextScaling;

  /// 图形层的混合模式；原样透传（底板不参与混合）。
  final BlendMode? blendMode;

  /// 图形字重；原样透传。
  final FontWeight? fontWeight;

  /// 覆盖「要不要底板」；为 null 时按 [PetGradientIcons.usesPlate] 自动判定。
  ///
  /// 只在自动判定与版式意图冲突时传（例如「一枚 24dp 图标坐在彩色药丸里，
  /// 不该再套一层底板」），正常情况下不要传。
  final bool? plate;

  @override
  Widget build(BuildContext context) {
    assert(textDirection != null || debugCheckHasDirectionality(context));
    final TextDirection resolvedDirection =
        textDirection ?? Directionality.of(context);

    final IconThemeData iconTheme = IconTheme.of(context);

    final bool resolvedApplyTextScaling =
        applyTextScaling ?? iconTheme.applyTextScaling ?? false;

    final double tentativeIconSize = size ?? iconTheme.size ?? kDefaultFontSize;
    final double iconSize = resolvedApplyTextScaling
        ? MediaQuery.textScalerOf(context).scale(tentativeIconSize)
        : tentativeIconSize;

    final IconData? data = icon;
    if (data == null) {
      return Semantics(
        label: semanticLabel,
        child: SizedBox(width: iconSize, height: iconSize),
      );
    }

    final double iconOpacity = iconTheme.opacity ?? 1.0;
    Color resolvedColor = color ?? iconTheme.color ?? PetColors.text;
    if (iconOpacity != 1.0) {
      resolvedColor = resolvedColor.withValues(
        alpha: resolvedColor.a * iconOpacity,
      );
    }

    final double? resolvedFill = fill ?? iconTheme.fill;
    final double? resolvedWeight = weight ?? iconTheme.weight;
    final double? resolvedGrade = grade ?? iconTheme.grade;
    final double? resolvedOpticalSize = opticalSize ?? iconTheme.opticalSize;
    final List<Shadow>? resolvedShadows = shadows ?? iconTheme.shadows;

    final List<FontVariation> variations = <FontVariation>[
      if (resolvedFill != null) FontVariation('FILL', resolvedFill),
      if (resolvedWeight != null) FontVariation('wght', resolvedWeight),
      if (resolvedGrade != null) FontVariation('GRAD', resolvedGrade),
      if (resolvedOpticalSize != null)
        FontVariation('opsz', resolvedOpticalSize),
    ];

    Widget glyph({
      required double fontSize,
      required Paint paint,
      List<Shadow>? glyphShadows,
    }) {
      Widget text = RichText(
        overflow: TextOverflow.visible,
        textDirection: resolvedDirection,
        text: TextSpan(
          text: String.fromCharCode(data.codePoint),
          style: TextStyle(
            inherit: false,
            fontSize: fontSize,
            fontFamily: data.fontFamily,
            package: data.fontPackage,
            fontFamilyFallback: data.fontFamilyFallback,
            fontWeight: fontWeight,
            height: PetTextHeight.fixed,
            leadingDistribution: TextLeadingDistribution.even,
            fontVariations: variations,
            foreground: paint,
            shadows: glyphShadows,
          ),
        ),
      );
      // `IconData.matchTextDirection` 的 RTL 镜像与 `Icon` 保持同一口径。
      if (data.matchTextDirection) {
        switch (resolvedDirection) {
          case TextDirection.rtl:
            text = Transform(
              transform: Matrix4.diagonal3Values(-1.0, 1.0, 1.0),
              alignment: Alignment.center,
              transformHitTests: false,
              child: text,
            );
          case TextDirection.ltr:
            break;
        }
      }
      return text;
    }

    final Widget content = glyph(
      fontSize: iconSize,
      paint: Paint()
        ..color = resolvedColor
        ..blendMode = blendMode ?? BlendMode.srcOver,
      glyphShadows: resolvedShadows,
    );

    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          width: iconSize,
          height: iconSize,
          child: Center(child: content),
        ),
      ),
    );
  }
}
