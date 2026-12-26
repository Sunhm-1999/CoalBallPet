import 'package:flutter/material.dart';

import 'pet_tokens.dart';

/// 全 App 图标的材质口径：**实色渐变扁平（Solid-Gradient Flat）**。
///
/// ## 这是什么
///
/// 用户口径 2026-12：图标统一改成「实色渐变扁平」——它属于 **Flat 2.0 / 半扁平
/// （Semi-flat）** 家族里的一个子型：形状只有**一层**实色渐变（同色相、左上亮右下深），
/// 不再有描边、高光、内暗、投影这些「立体」的层；图形层叫**单色负形图形**
/// （Knockout Monochrome Glyph）：图形只有**一个颜色**，读作底板被「挖掉」的那一层
/// 负形，而不是再叠一种彩度去画细节。
///
/// 同一套语言已经在工程里落地过两处，本轮把它收成全 App 的唯一口径：
/// * 首页四枚快捷入口（`assets/pet_app/pet-quick-*.png`，`--quick-style solid`）：
///   对角实色渐变底板 + 纯白图形，图形细节一律挖空露渐变底；
/// * 主行动按钮（[PetFlatButtons.primaryFace]）：同一条品牌珊瑚渐变。
///
/// 返回键**不属于**这套渐变语言（2026-10 用户口径「app所有的返回按钮都用这个」）：
/// 它是一枚独立的奶白圆面 + 深墨细箭头，见 `widgets/back_arrow.dart`。
///
/// ## 三层怎么分工
///
/// 1. **底板（plate）**：整片实色渐变圆角方块，尺寸 = 图标框的 [plateInsetRatio] 内缩，
///    圆角 = 底板边长的 [plateRadiusRatio]；
/// 2. **图形（glyph）**：字号 = 底板边长 × [glyphScale]，只有一个颜色——
///    [knockout]（暖白），压在渐变底板上读成负形；
/// 3. **没有第三层**：不描边、不打光、不落影（扁平口径；阴影属于承载它的按钮/卡片层）。
///
/// ## 什么时候有底板
///
/// 底板是「一枚独立的图标单位」的语言（底栏、分签、入口、空态、章节头）。图标缩到
/// 行内尺寸（< [plateMinSize]）时，一枚实心小方块会把文字行读成一条彩色砖带，且
/// 图形被压到 8~10dp 读不出来——这些位置只画**图形层**：同样是一条同色相实色渐变，
/// 只是没有底板。判定规则集中在 [usesPlate]，调用点不用各自判断。
///
/// 压在彩色面（珊瑚按钮、深色卡片）上的白色图标同理：那块面**本身就是底板**，
/// 图形按 [isInverse] 直接画成纯白负形，不再套第二层底色。
abstract final class PetGradientIcons {
  /// 图形层的唯一颜色：暖白（与页面画布同族，读作「底板被挖穿」）。
  ///
  /// 取 [PetColors.surface]（`#FFFDF9`）而不是纯白：底板全是暖色相，冷白压在
  /// 暖渐变上会显出一条发青的边。
  static const Color knockout = PetColors.surface;

  /// 底板边长相对图标框的内缩比例（单边）。
  ///
  /// 图标框尺寸是调用点给定的**布局占位**，改口径不能改占位（否则 435 处调用的
  /// 行高、列宽全要重排）。底板单边内缩 4%，方块的可见体量与原先「字形墨水 ≈ 框的
  /// 80%」基本持平，相邻元素的间距观感不变。
  static const double plateInsetRatio = 0.04;

  /// 底板圆角 = 底板边长 × 这个比例（30%：读作「一枚小 App 图标」而非圆角标签）。
  static const double plateRadiusRatio = 0.30;

  /// 图形字号 = 底板边长 × 这个比例。
  ///
  /// Material 字形的墨水盒约为字号的 80%，所以图形实际占地 ≈ 底板的 58%，
  /// 与四枚快捷入口位图（图形 ≈ 底板的 59%）同一档。
  static const double glyphScale = 0.72;

  /// 自动上底板的**尺寸下限**（dp）。
  ///
  /// 低于这一档的图标几乎都坐在文字行 / 小药丸 / 圆底徽章里：底板会和外面那层底
  /// 叠成「方块套方块」，图形也被压到 8~10dp 读不出来，所以那里只画图形层。
  ///
  /// 真正「独立的一枚图标」——底栏、分签、类目块、入口徽章——由调用点显式传
  /// `plate: true`（见 `ComicIcon.plate`），不受这一档限制；24~27dp 的标签页图标
  /// 正走这条显式口径。
  static const double plateMinSize = 28.0;

  /// 自动上底板的**亮度上限**：比这更浅的颜色只画图形层。
  ///
  /// 浅色底板配暖白负形会糊成一片（例如 `#FFE4D6` 这类水洗色只有 0.84 亮度、
  /// 与负形对比不到 1.4:1）；这类图标本来就是「浅色细图形压在浅色面上」的语义，
  /// 改成渐变图形即可，不强行加底板。
  static const double plateMaxLuminance = 0.62;

  /// 反色（压在彩色面上的白色图标）的亮度下限：超过它按「纯白负形」画，不走渐变。
  static const double inverseMinLuminance = 0.85;

  /// 透明到一定程度（禁用态）的图标不上底板：半透明的小方块读作「一块脏印子」。
  static const double plateMinAlpha = 0.55;

  /// 底板渐变的起点方向（受光来自左上，与全 App 主行动面片同向）。
  static const Alignment gradientBegin = Alignment.topLeft;

  /// 底板渐变的终点方向。
  static const Alignment gradientEnd = Alignment.bottomRight;

  /// 渐变亮端：底板基色朝白抬多少（同色相，不换色）。
  static const double gradientLighten = 0.20;

  /// 渐变暗端：底板基色朝黑压多少。
  static const double gradientDarken = 0.12;

  /// 只画图形层（没有底板）时，渐变两端各让多少。
  ///
  /// 比底板那两档更收：行内图标本来就只有 12~20dp，底色若按底板那档提亮 20%，
  /// 深色字形（如正文墨 `#2F2926`）的左上角会明显发灰、读成「糊了一下」。
  /// 收成 ±10% 后仍是同一条「左上亮 → 右下深」，只是层次轻到不影响字面。
  static const double glyphGradientShift = 0.10;

  /// 底板边长（图标框边长 × 内缩）。
  static double plateSize(double iconSize) =>
      iconSize * (1 - plateInsetRatio * 2);

  /// 底板圆角（见 [plateRadiusRatio]）。
  static double plateRadius(double iconSize) =>
      plateSize(iconSize) * plateRadiusRatio;

  /// 图形字号（见 [glyphScale]）。
  static double glyphSize(double iconSize) => plateSize(iconSize) * glyphScale;

  /// 底板渐变的亮端色（保留基色 alpha）。
  static Color gradientLightStop(Color base) => Color.lerp(
    base,
    const Color(0xFFFFFFFF),
    gradientLighten,
  )!.withValues(alpha: base.a);

  /// 底板渐变的暗端色（保留基色 alpha）。
  static Color gradientDeepStop(Color base) => Color.lerp(
    base,
    const Color(0xFF000000),
    gradientDarken,
  )!.withValues(alpha: base.a);

  /// 某个基色对应的实色渐变（左上亮 → 右下深）。
  ///
  /// 只有**一层**：没有中间高光点、没有多段 stop（扁平口径）。
  static LinearGradient gradient(Color base) => LinearGradient(
    begin: gradientBegin,
    end: gradientEnd,
    colors: <Color>[gradientLightStop(base), gradientDeepStop(base)],
  );

  /// 行内小图标（无底板）用的那条渐变：同向、同色相，两端只让
  /// [glyphGradientShift]。
  static LinearGradient glyphGradient(Color base) => LinearGradient(
    begin: gradientBegin,
    end: gradientEnd,
    colors: <Color>[
      Color.lerp(
        base,
        const Color(0xFFFFFFFF),
        glyphGradientShift,
      )!.withValues(alpha: base.a),
      Color.lerp(
        base,
        const Color(0xFF000000),
        glyphGradientShift,
      )!.withValues(alpha: base.a),
    ],
  );

  /// 是不是「压在彩色面上的白色图标」：这类图标只画纯白负形，不铺渐变。
  static bool isInverse(Color color) =>
      color.computeLuminance() >= inverseMinLuminance;

  /// 这个尺寸 + 这个颜色该不该上底板（自动判定，调用点不用管）。
  ///
  /// 三条同时满足才上：够大（[plateMinSize]）、够深（[plateMaxLuminance]）、
  /// 够实（[plateMinAlpha]）。
  ///
  /// 2026-12-23「清白」主题起停用渐变底板，所有入口都只画单色字形。
  static bool usesPlate(double iconSize, Color color) => false;
}
