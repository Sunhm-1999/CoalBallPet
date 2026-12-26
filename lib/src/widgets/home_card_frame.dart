import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_glass_ui_kit/flutter_glass_ui_kit.dart';

import '../theme/pet_home_liquid_glass_tokens.dart';
import '../theme/pet_tokens.dart';
import 'home_frosted_glass_effect.dart';
import 'home_liquid_glass_edge.dart';
import 'home_liquid_glass_rim.dart';

/// 静态玻璃光斑的预模糊强度：只对卡片自身的光斑做静态模糊，不依赖后台
/// 实时采样。数值越低光斑越清晰（玻璃感越弱），越高越柔和（玻璃感越强）。
const _glassAuroraStaticBlurSigma = 22.0;

/// 毛球小屋卡片边缘风格（供选择，默认毛玻璃）。
enum HomeCardEdgeStyle {
  /// 普通卡片：原渐变 + 原描边 + 原阴影（毛玻璃开关关闭时的样式）。
  plain,

  /// 毛玻璃：aurora 色彩光斑 + 背景模糊 + 磨砂面 + 玻璃高光边（当前线上效果）。
  frostedGlass,

  /// 折纸层叠：右下错位纸层 + 珍珠渐变描边 + 分层阴影。
  paperStack,

  /// 贴纸：厚白边 + 错位暖阴影。
  sticker,

  /// 珍珠细边 + 极淡外柔光 + 分层阴影。
  hairlineGlow,

  /// 静态玻璃（实验版）：光斑层先做静态模糊，再叠加磨砂面，边缘由共享的
  /// [HomeLiquidGlassRim] 画（无色柔光白边：1.5dp、带一点柔化，无深色描边）；
  /// 不依赖 BackdropFilter 实时采样背景，滚动/过冲下效果恒定；代价是
  /// 卡片背后的真实背景不会被实时模糊。
  glassUiKit,
}

/// 毛球小屋卡片恒定使用毛玻璃边缘。
///
/// 2026-09-21 起去掉「毛球小屋卡片毛玻璃」开关：真机上开/关两种样式肉眼几乎
/// 无差（关闭只是把 glassUiKit 换回 plain 渐变，卡片仍是浅色暖调），留着开关
/// 只会让人以为开关坏了。卡片仍保留 `frosted` 形参——预览与测试需要对照
/// plain 样式（见 `pet_contest_home_entry_test`）。
const bool kHomeCardFrosted = true;

/// 毛球小屋首页卡片的统一外壳：负责卡片底色、边缘风格、阴影、裁剪与内容承载。
///
/// 三种卡片（宠物卡 / 运动健康卡 / 饮水进食卡）共用同一个外壳，差异通过参数
/// 表达；边缘风格枚举一次性实现，便于对比选择与后续统一调整。
class HomeCardFrame extends StatelessWidget {
  const HomeCardFrame({
    super.key,
    required this.radius,
    required this.child,
    this.style = HomeCardEdgeStyle.frostedGlass,
    this.height,
    this.gradient,
    this.auroraColors,
    this.plainBorder,
    this.baseShadows = const [],
    this.glassSurface = true,
    this.paperLayers = 1,
    this.stackFit = StackFit.loose,
    this.background,
    this.glassAuroraAlpha,
    this.glassSurfaceOpacity,
    this.rimHighlight,
    this.rimInnerEdge,
    this.rimCornerBloom,
    this.rimBorderWidth,
    this.glassRim = true,
    this.outlineColor,
    this.outlineWidth = 1,
    this.shadowOutsideOnly = false,
    this.liquidGlass,
  });

  /// 卡片圆角半径（逻辑像素）。
  final double radius;

  /// 卡片内容，绘制在边缘/表面层之上。
  final Widget child;

  /// 边缘风格。
  final HomeCardEdgeStyle style;

  /// 固定高度；不传则由内容决定（运动健康卡）。
  final double? height;

  /// 卡片底色渐变。
  ///
  /// 两处会用到它，都是「卡面自己说了算」的档：
  /// - 非玻璃风格（`plain` / `sticker` 等）：直接就是 `decoration.gradient`；
  /// - 玻璃风格的**不透明卡面**档（[glassSurfaceOpacity] 拉满）：磨砂面被一层不透明
  ///   卡面顶掉，那层卡面的底色取**这一条**（不传＝[PetColors.homeCardWhiteSurface]
  ///   纯白；「每日必做」入口卡传的是页头那条淡黄 → 薄荷）。
  ///
  /// 除这两档外（半透玻璃面）传了也不生效：卡面由磨砂玻璃自己给。宠物卡现在走的是
  /// 半透档，这里的渐变只是**口径留档**（哪天再回到不透明档时它是那个档的底色）。
  final LinearGradient? gradient;

  /// 毛玻璃背后光斑色系。
  final List<Color>? auroraColors;

  /// 普通风格的描边（各卡原有白边略有差异）。
  final Border? plainBorder;

  /// 普通/毛玻璃风格的阴影，沿用各卡现状。
  final List<BoxShadow> baseShadows;

  /// 毛玻璃风格是否渲染磨砂面；插画满铺卡传 false 只留阴影与裁剪。
  final bool glassSurface;

  /// 折纸层叠的纸层数量（小卡不叠）。
  final int paperLayers;

  /// 内部 Stack 的 fit，沿用各卡现状（宠物 loose / 运动 passthrough / 饮水进食 expand）。
  final StackFit stackFit;

  /// 满铺素材（海报 / 照片 / 插画）：铺在卡片最底层，玻璃层压在它**之上**。
  ///
  /// 只给「素材满铺一整张卡」的卡传（浅色卡面的卡不传，它们的卡面就是玻璃自己）。
  /// 传了它以后这件外壳的叠放顺序与浅色卡相反：素材在底、内容居中、玻璃在最上，
  /// 两处原因见 `build` 与 [_surfaceLayers] 的注释；卡片圆角、裁剪与玻璃参数与
  /// 浅色卡完全同一套，观感是「一块玻璃压在海报上」。
  final Widget? background;

  /// 卡面极光层（卡片自己的色相）的整体不透明度；不传＝沿用全族默认的
  /// [PetColors.homeGlassAuroraAlpha]（半透，卡片色相只是一层淡染色）。
  ///
  /// 只给「卡面透亮度与全族明显不同」的卡换档：宠物卡取
  /// [PetColors.homePetCardAuroraAlpha]（0.28，**比族内更透**，页面极光底从卡面
  /// 透上来、卡片色相退成一层淡染色）。换档只影响**这一张卡**，全族默认口径不变。
  ///
  /// 传 [PetColors.homeCardWhiteAuroraAlpha]（0）＝**不透明卡面**那一档：卡面不着色，
  /// 而且这一层直接不挂（不透明面会把整层盖住，见 [_opaqueSurface]）。
  final double? glassAuroraAlpha;

  /// 磨砂面的白釉不透明度；不传＝沿用各卡现状（浅色卡面 0.22 / 满铺素材卡 0.08）。
  ///
  /// 与 [glassAuroraAlpha] 同一个用途：决定卡面自己的面有多实——调高＝卡片自己的
  /// 底色做出来（页面底透不上来），调低＝让页面底当卡面（宠物卡取
  /// [PetColors.homePetCardSurfaceOpacity] 的 0.10 就是这一档）。
  ///
  /// 传 [PetColors.homeCardWhiteSurfaceOpacity]（1）＝**不透明卡面**那一档：卡面换成
  /// 一层不透明的面（[_opaqueSurfaceLayer]），页面底与色相层都被整块盖住。面本身是
  /// 纯白还是一整条渐变，由 [gradient] 给（不传＝纯白；「每日必做」入口卡走的就是
  /// 这一档 + 页头那条渐变）。
  final double? glassSurfaceOpacity;

  /// 玻璃边的方向剖面；不传＝沿用全族默认的 [PetColors.homeGlassRimHighlight]。
  ///
  /// 只给「卡面透亮度与全族明显不同、族内那一档边缘读不出来」的卡换档（宠物卡：
  /// 高透卡面上 8% 的下缘直接不可见，详见 `pet_tokens.dart` 的「宠物卡专属边缘」一组）。
  /// 边缘本身仍是**同一份实现**（[HomeLiquidGlassRim]），这里只换它的三个剖面与线宽
  /// （AGENTS §59：差异走参数，不复制结构）。
  final Gradient? rimHighlight;

  /// 玻璃边的内缘厚度剖面；不传＝沿用 [PetColors.homeGlassRimInnerEdge]。
  final Gradient? rimInnerEdge;

  /// 玻璃边的四角高光晕剖面；不传＝沿用 [PetColors.homeGlassRimCornerBloom]。
  final Gradient? rimCornerBloom;

  /// 玻璃边的线宽；不传＝沿用 [HomeLiquidGlassRim.defaultBorderWidth]。
  final double? rimBorderWidth;

  /// 是否挂共享的**液态玻璃边缘**（[HomeLiquidGlassRim]）。
  ///
  /// 默认 `true`（首页所有模块卡与专属形象舞台卡都吃这一层）。传 `false` 时卡面
  /// （极光 + 磨砂白釉）照常绘制，只把边缘交给调用方自己叠——专属形象 7 个动作格
  /// 就是这一档：它们要按小卡收窄内缘厚度带 / 四角高光晕，并让选中态珊瑚描边露在
  /// 高光边**外侧**（见 `PetCardGloss` 与 `PetCardGlossStyle`）。
  final bool glassRim;

  /// 卡面最外圈的一层**轮廓线**（可选，画在所有内容与玻璃边之上）。
  ///
  /// 用途：给「白高光边」在**浅色背景**上补一条真正看得见的边界——纯白边压在
  /// 232~247 的浅底上，对比度上限只有 8~23/255（背景本来就接近白），用户真机读出来
  /// 就是「卡片顶部和背景糊在一起、一点也分不清」（2026-10-12 宠物卡反馈）。这条线取
  /// **比背景暗**的暖棕低 alpha，只负责外轮廓；白高光仍在它内侧，「玻璃边自己受光」的
  /// 观感不变。
  ///
  /// `null`（其余模块卡）＝不画，逐像素不变。
  final Color? outlineColor;

  /// 轮廓线线宽（逻辑像素）；仅 [outlineColor] 非空时生效。
  final double outlineWidth;

  /// 把 [baseShadows] 画成**只在卡外**的一圈（卡的 footprint 挖空），默认 false。
  ///
  /// 半透卡的投影照常铺在卡的形状底下时，会**从玻璃底下透上来**把卡面压暗
  /// （卡面越透越明显：高透档实测卡面被自己的影子压掉约 25/255，读出来就是
  /// 「边框和背景糊在一起」的一片灰）。高透卡必须把投影裁在卡外——这里画的仍是
  /// 同一组模糊圆角矩形，只是在同一个 layer 里画完后用 `BlendMode.clear` 把卡的
  /// footprint 挖掉，留下的是一圈贴在卡外的柔影：玻璃是「浮在自己的影子上」，
  /// 而不是「压在自己的影子上」。
  ///
  /// 不传（其余模块卡）时仍走 `BoxDecoration.boxShadow` 的原口径，逐像素不动。
  /// 投影**强度**由 [baseShadows] 原样给出，这里只换落点。
  final bool shadowOutsideOnly;

  /// 全局标准液态玻璃边框卡片材质。
  ///
  /// 非空时走 [HomeLiquidGlassEdge] 的共享边框分支：卡面保持白色，只叠加
  /// 不染色的液态玻璃边框与 1dp 中性外轮廓；`style`、既有的玻璃开关与旧 rim
  /// 参数在这条分支不再起作用。为 null 时原样走现有分支（含「清白」主题的
  /// 平卡）。标准见根目录 `DESIGN.md` 第 4 节，唯一预设是
  /// [PetHomeLiquidGlass.standard]。
  final HomeLiquidGlassMaterial? liquidGlass;

  @override
  Widget build(BuildContext context) {
    // 标准液态玻璃边框卡片：只有显式传 liquidGlass 的卡片会进入这条分支，
    // 其余卡继续保持原来的「清白」平卡逻辑。
    if (liquidGlass case final glass?) return _buildLiquidGlassCard(glass);
    // 清白主题：首页所有玻璃 / 极光卡统一收成「白底 + 1dp 中性描边」的平卡，
    // 不再挂背景模糊、光斑或高光边。调用方仍按原参数表达内容，几何不变。
    if (style == HomeCardEdgeStyle.glassUiKit ||
        style == HomeCardEdgeStyle.frostedGlass) {
      return Container(
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: PetColors.surface,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: PetColors.surfaceBorder),
        ),
        child: Stack(
          fit: stackFit,
          children: [
            if (background case final art?) Positioned.fill(child: art),
            child,
          ],
        ),
      );
    }
    // 满铺素材卡（[background] 不为空）：素材在最底、玻璃整层压在**内容之上**。
    // 浅色卡面的卡里玻璃在内容之下（内容落在玻璃面上），而满铺素材卡的内容里
    // 自带一条 95% 不透明的压图蒙层（比赛卡底部压字用的深色渐变），玻璃高光边
    // 画在它下面会被整条吃掉——只有把玻璃压在最上层，卡边才有一圈完整的高光。
    //
    // 液态玻璃边缘（[_glassRimLayer]）恒为**最后一层**：无论玻璃面在内容之上还是
    // 之下，这条边都要压在内容之上才不会被满铺素材吃掉（AGENTS §56：首页所有模块
    // 的玻璃边缘共用这一份实现）。
    final contentLayers = <Widget>[
      if (background == null) ..._surfaceLayers,
      child,
      if (background != null) ..._surfaceLayers,
      ?_glassRimLayer,
      // 最外圈的轮廓线（可选）：白高光边在浅色底上读不出边界，这一层补一条
      // 比背景暗的线（见 [outlineColor]）。
      if (outlineColor case final color?)
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: color, width: outlineWidth),
              ),
            ),
          ),
        ),
    ];
    final body = Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient:
            (style == HomeCardEdgeStyle.frostedGlass ||
                style == HomeCardEdgeStyle.glassUiKit)
            ? null
            : gradient,
        border: _border,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadowOutsideOnly ? const [] : _shadows,
      ),
      child: Stack(
        fit: stackFit,
        // 无描边样式（`_border == null`：毛玻璃 / 静态玻璃 / 珍珠细边 / 折纸）
        // 下这一次矩形裁剪是**完全冗余**的：`Container` 会按 `decoration.padding`
        // 内缩子树，没有描边时 Stack 正好铺满整个盒子，而外壳的裁剪路径是按**整盒**
        // 算的圆角路径（SDK `container.dart`：ClipPath 包在 Padding 外层）——
        // 矩形裁剪区域 ⊇ 圆角裁剪区域，可见区域始终由外壳圆角决定，删掉它不改任何
        // 像素与命中测试（Stack 只在有 `Positioned` 溢出时才真的下这一次 clip）。
        // 有描边时（`plain` 传了 `plainBorder` / `sticker` 固定 2.5dp）子树被内缩了
        // 那一圈，内层矩形比外壳圆角**小**，溢出内容本会被挡在描边内 ⇒ 那里保留裁剪。
        clipBehavior: _border == null ? Clip.none : Clip.hardEdge,
        children: [
          if (background case final art?) Positioned.fill(child: art),
          ...contentLayers,
        ],
      ),
    );
    if (style == HomeCardEdgeStyle.paperStack && paperLayers > 0) {
      return Stack(
        clipBehavior: Clip.none,
        children: [for (final sheet in _paperSheets) sheet, body],
      );
    }
    // 卡外投影：与卡体**平级**（不能放进 body 内部——外壳那一次圆角裁剪会把卡外
    // 那一圈影子整圈裁掉），画在卡体之下。
    //
    // `StackFit.passthrough` 是这一层必须的：包装成 Stack 之后，父级给的约束必须
    // **原样**传给卡体，卡高与子级几何才与不套这一层时逐像素一致。默认的 `loose`
    // 会把紧约束放松（父级给了 370 的紧高、卡自己声明 286 时，卡体从 370 缩回 286
    // 并顶到 Stack 上缘），那会改动既有版式——`home_bottom_right_entry_test` 的
    // 「分享态距卡底 14dp」正是钉住这一条几何的。`passthrough` 下 Stack 的尺寸仍由
    // 卡体（和父级的最小约束）决定，与原来直接返回卡体等价。
    if (shadowOutsideOnly && _shadows.isNotEmpty) {
      return Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: OutsideShadowPainter(
                  radius: radius,
                  shadows: _shadows,
                ),
                size: Size.infinite,
              ),
            ),
          ),
          body,
        ],
      );
    }
    return body;
  }

  /// 标准液态玻璃边框卡片的统一外壳：保留原 1dp 内容内缩与各卡原有
  /// `StackFit`，卡面仍是白底平卡，只在最上层加共享的液态玻璃边框。
  Widget _buildLiquidGlassCard(HomeLiquidGlassMaterial glass) {
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Stack(
        fit: stackFit,
        children: <Widget>[
          if (background case final art?) Positioned.fill(child: art),
          Padding(
            padding: const EdgeInsets.all(PetHomeLiquidGlass.contentInset),
            child: child,
          ),
          Positioned.fill(
            child: HomeLiquidGlassEdge(radius: radius, material: glass),
          ),
        ],
      ),
    );
  }

  List<Widget> get _surfaceLayers {
    // 不透明卡面档（[PetColors.homeCardWhiteSurfaceOpacity] 拉满）：两种玻璃风格都换成
    // 一层不透明的面（见 [_opaqueSurfaceLayer]）——色相层被整块盖住，索性不挂。
    // 面本身是纯白还是渐变由调用方的 `gradient` 给，这里不插磨砂面。
    // 非玻璃风格（plain / sticker）的卡面同样来自 `gradient`，这里也不插一层
    // （否则会叠成两层卡面）。
    if (_opaqueSurface && _isGlassStyle) {
      return glassSurface ? [_opaqueSurfaceLayer] : const [];
    }
    switch (style) {
      case HomeCardEdgeStyle.frostedGlass:
        if (!glassSurface) return const [];
        // 满铺素材卡不画 aurora 光斑（不透明底色会盖住素材），也不做实时背景
        // 模糊（会把海报糊掉）：只留静态磨砂面与玻璃高光边，与 glassUiKit 同
        // 一块玻璃面。
        if (background != null) return [_glassSurfaceLayer];
        return [
          Positioned.fill(
            child: HomeFrostedGlassEffect(
              radius: radius,
              auroraColors:
                  auroraColors ??
                  const [
                    Color(0xFFDAEBFE),
                    Color(0xFFF2F8FF),
                    Color(0xFFEAF4FF),
                  ],
            ),
          ),
        ];
      case HomeCardEdgeStyle.glassUiKit:
        // 静态玻璃：光斑层先用 ImageFiltered 做静态模糊（只作用于卡片自身
        // 内容，不依赖后台实时采样），再铺磨砂面。GlassContainer 关闭
        // enableBlur，页面中不再有 BackdropFilter——Android 拉伸过冲会把
        // BackdropFilter 与背景隔离导致模糊闪丢（flutter/flutter#138940），
        // 静态效果保证玻璃恒定；代价是卡片背后背景不再实时模糊。
        // 光斑（sigma 22 静态模糊）与磨砂面内容均静态：各自 RepaintBoundary
        // 录一次即缓存，宠物动画帧不再反复重施加模糊与磨砂。
        //
        // 满铺素材卡（[background] 不为空）只铺磨砂面：光斑是不透明的底色晕染，
        // 压在满铺素材上会把素材整块盖住，而「有内容可糊」这件事素材自己就满足。
        return [if (background == null) _auroraLayer, _glassSurfaceLayer];
      case HomeCardEdgeStyle.hairlineGlow:
        return [
          Positioned.fill(child: HomeCardRim(radius: radius, glow: true)),
        ];
      case HomeCardEdgeStyle.paperStack:
        return [Positioned.fill(child: HomeCardRim(radius: radius))];
      case HomeCardEdgeStyle.plain:
      case HomeCardEdgeStyle.sticker:
        return const [];
    }
  }

  /// 卡面是否**不透明**（[glassSurfaceOpacity] 拉满）＝「不透明卡面」那一档
  /// （用户口径 2026-10-13「这2个模块底色都要白色」；2026-10-13 续七「每日必做」入口卡
  /// 改成页头同款渐变，仍是这一档，只是面本身不再是白）。
  ///
  /// 只影响卡面那一层怎么给：白釉拉满时换成 [_opaqueSurfaceLayer]，并让
  /// [_surfaceLayers] 不再挂被整块盖住的极光层；边缘、阴影、圆角与内容一概不动。
  bool get _opaqueSurface => (glassSurfaceOpacity ?? 0) >= 1;

  /// 是不是「卡面由玻璃层给」的风格（[_surfaceLayers] 里那两档）。
  bool get _isGlassStyle =>
      style == HomeCardEdgeStyle.frostedGlass ||
      style == HomeCardEdgeStyle.glassUiKit;

  /// 不透明卡面（白釉拉满那一档）：一层**不透明的面**，底色取调用方的 [gradient]，
  /// 不传（如本文件的探针与宠物卡以外的调用）＝一块平白 [PetColors.homeCardWhiteSurface]。
  ///
  /// 不复用 [_glassSurfaceLayer]：那一层是「磨砂白釉 + 左上受光的白渐变」的半透玻璃面
  /// ——白釉拉满时再叠一条受光渐变，会在浅底上压出一条上亮下暗的灰带；这一档要的是
  /// 一块平实的卡面（纯白，或调用方给的一整条渐变）。页面极光底、卡片色相与投影都
  /// 到不了它上面（投影这一档还要配合 [shadowOutsideOnly]，见该参数）。
  ///
  /// [gradient] 若给，必须是**实色**：这一档的语义是「不透明卡面」，半透渐变会让页面
  /// 底透上来，与 [glassAuroraAlpha] 归零那一组口径自相矛盾。
  Widget get _opaqueSurfaceLayer => Positioned.fill(
    child: RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: gradient == null ? PetColors.homeCardWhiteSurface : null,
          gradient: gradient,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    ),
  );

  /// 玻璃背后的色彩光斑（aurora）：给磨砂面垫一层「有内容可糊」的底色，也是卡片色相的来源。
  ///
  /// 2026-10-09 第五轮（用户口径：参考「MIDJOURNEY SREF CODE」/ 白玻璃胶囊那种质感）：
  /// 这一层改成**半透**（[PetColors.homeGlassAuroraAlpha]）——卡面因此真的透出页面底色，
  /// 卡片自己的色相退成一层淡染色，读起来是「一块贴在极光底上的磨砂玻璃」而不是一张彩色卡纸。
  Widget get _auroraLayer => Positioned.fill(
    child: RepaintBoundary(
      child: ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: _glassAuroraStaticBlurSigma,
          sigmaY: _glassAuroraStaticBlurSigma,
        ),
        child: CustomPaint(
          painter: GlassAuroraPainter(
            alpha: glassAuroraAlpha ?? PetColors.homeGlassAuroraAlpha,
            colors:
                auroraColors ??
                const [Color(0xFFDAEBFE), Color(0xFFF2F8FF), Color(0xFFEAF4FF)],
          ),
        ),
      ),
    ),
  );

  /// 静态磨砂面：磨砂白 + 上亮下暗受光。**不再画边**——2026-10-08 起首页所有玻璃
  /// 卡的边缘统一由 [_glassRimLayer]（[HomeLiquidGlassRim]）负责，这里只留玻璃面本身，
  /// 避免两处各画一条高光边（AGENTS §56/§58）。
  ///
  /// 2026-10-09（用户口径：玻璃质感参考「SOFT GLASS RECTANGLE」——贴彩色背景的磨砂玻璃）：
  /// 白釉再抬一档（0.11 → 0.16）、受光方向从「上→下」改成与边缘 / 内缘柔光同向的
  /// 「左上→右下」，卡面因此是「一层白釉罩住极光色相」的玻璃，而不是一层平涂的彩色卡纸。
  Widget get _glassSurfaceLayer => Positioned.fill(
    child: RepaintBoundary(
      child: GlassContainer(
        enableBlur: false,
        // 磨砂白弱一档，让卡片更接近浅色底（满铺素材卡不再加码，避免把海报洗白）。
        opacity: glassSurfaceOpacity ?? (background == null ? 0.22 : 0.08),
        borderRadius: BorderRadius.circular(radius),
        frostColor: Colors.white,
        // 边框交给共享的液态玻璃边缘层。
        borderWidth: 0,
        // 左上受光、右下淡出：光源方向与边缘白线、内缘柔光一致。
        backgroundGradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: background == null ? 0.12 : 0.06),
            Colors.white.withValues(alpha: 0),
          ],
        ),
        performance: GlassPerformance.medium,
        child: const SizedBox.expand(),
      ),
    ),
  );

  /// 玻璃边缘层：首页所有模块卡共用同一份边框（见 [HomeLiquidGlassRim]）。
  ///
  /// 2026-10-09 第四轮口径：边缘**不着色**，是一条打磨过的柔光白线（soft glass 参考图），
  /// 玻璃质感由「白釉 + 极光色相 + 贴边内缘柔光 + 卡外柔影」一起给，不再按卡片配色染边。
  ///
  /// 只在「玻璃风格 + 卡面是玻璃面」时挂：满铺插画卡（`glassSurface: false`，如运动
  /// 健康卡的未接入插画态）的边缘交给插画自己，不额外罩一圈玻璃边。
  Widget? get _glassRimLayer => switch (style) {
    HomeCardEdgeStyle.glassUiKit || HomeCardEdgeStyle.frostedGlass =>
      glassSurface && glassRim
          ? Positioned.fill(
              child: HomeLiquidGlassRim(
                radius: radius,
                // 三个剖面（高光边 / 内缘厚度 / 四角高光晕）与线宽都按卡可换档：
                // 不传＝全族默认口径，传了就只改**这一张卡**的观感，绘制实现不变。
                highlight: rimHighlight ?? PetColors.homeGlassRimHighlight,
                innerEdge: rimInnerEdge ?? PetColors.homeGlassRimInnerEdge,
                cornerBloom:
                    rimCornerBloom ?? PetColors.homeGlassRimCornerBloom,
                borderWidth:
                    rimBorderWidth ?? HomeLiquidGlassRim.defaultBorderWidth,
              ),
            )
          : null,
    HomeCardEdgeStyle.plain ||
    HomeCardEdgeStyle.paperStack ||
    HomeCardEdgeStyle.sticker ||
    HomeCardEdgeStyle.hairlineGlow => null,
  };

  List<Widget> get _paperSheets {
    final colors = gradient == null
        ? const [Color(0xFFDAEBFE), Color(0xFFF2F8FF), Color(0xFFEAF4FF)]
        : gradient!.colors;
    return [
      for (var i = 0; i < paperLayers; i++)
        Positioned.fill(
          child: Transform.translate(
            offset: Offset(3.0 + 3.0 * i, 4.0 + 4.0 * i),
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color.lerp(
                    colors[i % colors.length],
                    const Color(0xFF9C7A64),
                    0.12 + 0.06 * i,
                  ),
                  borderRadius: BorderRadius.circular(radius + 2),
                ),
              ),
            ),
          ),
        ),
    ];
  }

  Border? get _border => switch (style) {
    HomeCardEdgeStyle.plain => plainBorder,
    HomeCardEdgeStyle.sticker => const Border.fromBorderSide(
      BorderSide(color: Color(0xFFFFFFFF), width: 2.5),
    ),
    HomeCardEdgeStyle.frostedGlass ||
    HomeCardEdgeStyle.paperStack ||
    HomeCardEdgeStyle.hairlineGlow ||
    HomeCardEdgeStyle.glassUiKit => null,
  };

  List<BoxShadow> get _shadows => switch (style) {
    HomeCardEdgeStyle.plain ||
    HomeCardEdgeStyle.frostedGlass ||
    HomeCardEdgeStyle.glassUiKit => baseShadows,
    HomeCardEdgeStyle.paperStack => const [
      BoxShadow(
        color: Color(0x150F172A),
        offset: Offset(0, 14),
        blurRadius: 30,
      ),
      BoxShadow(color: Color(0x0E0F172A), offset: Offset(0, 5), blurRadius: 12),
      BoxShadow(color: Color(0x090F172A), offset: Offset(0, 1), blurRadius: 3),
    ],
    HomeCardEdgeStyle.sticker => const [
      BoxShadow(color: Color(0x180F172A), offset: Offset(0, 8), blurRadius: 16),
      BoxShadow(color: Color(0x0B0F172A), offset: Offset(0, 2), blurRadius: 4),
    ],
    HomeCardEdgeStyle.hairlineGlow => const [
      BoxShadow(
        color: Color(0x120F172A),
        offset: Offset(0, 12),
        blurRadius: 26,
      ),
      BoxShadow(color: Color(0x0A0F172A), offset: Offset(0, 4), blurRadius: 10),
    ],
  };
}

/// 卡片圆角描边层：沿圆角画一圈白渐变细边（画在内容**之上**，因此满铺照片卡也能
/// 露出这条边）。
///
/// 页面上两处「卡片细边」共用它：
/// - [HomeCardEdgeStyle.hairlineGlow]：珍珠细边 + 极淡外柔光；
/// - [HomeCardEdgeStyle.paperStack]：珍珠细边。
///
/// 毛球小屋首页模块卡的边缘**不走这一份**：2026-10-08 起统一由
/// [HomeLiquidGlassRim] 画（无色柔光白边，见该文件）。
class HomeCardRim extends StatelessWidget {
  const HomeCardRim({
    required this.radius,
    this.glow = false,
    this.strokeWidth = 1.2,
    this.colors = pearlEdgeColors,
    this.stops = pearlEdgeStops,
    this.inset = 0.8,
    super.key,
  });

  /// 珍珠细边的默认色阶（左上亮白 → 中间极淡 → 右下暖棕）。
  static const List<Color> pearlEdgeColors = <Color>[
    Color(0x80FFFFFF),
    Color(0x2EFFFFFF),
    Color(0x66D9B79B),
  ];

  static const List<double> pearlEdgeStops = <double>[0, 0.45, 1];

  /// 卡片圆角半径（与卡片本体一致）。
  final double radius;

  /// 是否叠加极淡外柔光（会员卡/高端卡常用的受光描边）。
  final bool glow;

  /// 描边线宽。
  final double strokeWidth;

  /// 描边色阶（与 [stops] 一一对应）。
  final List<Color> colors;

  /// 描边色阶位置。
  final List<double> stops;

  /// 描边往内缩的量：`strokeWidth / 2` 时整条线都在卡内。
  final double inset;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: CardRimPainter(
          radius: radius,
          glow: glow,
          strokeWidth: strokeWidth,
          colors: colors,
          stops: stops,
          inset: inset,
        ),
      ),
    );
  }
}

/// 圆角描边画笔：[HomeCardRim] 与卡片的边缘风格共用一份绘制实现。
class CardRimPainter extends CustomPainter {
  const CardRimPainter({
    required this.radius,
    required this.glow,
    this.strokeWidth = 1.2,
    this.colors = HomeCardRim.pearlEdgeColors,
    this.stops = HomeCardRim.pearlEdgeStops,
    this.inset = 0.8,
  });

  final double radius;
  final bool glow;
  final double strokeWidth;
  final List<Color> colors;
  final List<double> stops;
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    if (glow) {
      final glowPaint = Paint()
        ..color = const Color(0x1FFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
      canvas.drawRRect(outer.deflate(4), glowPaint);
    }
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
        stops: stops,
      ).createShader(Offset.zero & size);
    canvas.drawRRect(outer.deflate(inset), rimPaint);
  }

  @override
  bool shouldRepaint(covariant CardRimPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.glow != glow ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.inset != inset ||
      !listEquals(oldDelegate.colors, colors) ||
      !listEquals(oldDelegate.stops, stops);
}

/// 卡外投影画笔：与 `BoxDecoration.boxShadow` **同一组** [BoxShadow]，但卡的
/// footprint 被挖空（见 [HomeCardFrame.shadowOutsideOnly]）。
///
/// 画法与 `BoxDecoration` 的投影一致（同样的 `toPaint()`：色 + 圆角 + 同一个
/// `BlurStyle.normal` + `shadow.blurSigma`，先按 `spreadRadius` 外扩、再按 `offset`
/// 平移），唯一的差别是整组影先画进一个 `saveLayer`，再用 `BlendMode.clear` 把卡的
/// 圆角矩形挖掉——于是玻璃底下不再有自己的影，只剩贴在卡外的一圈。
class OutsideShadowPainter extends CustomPainter {
  const OutsideShadowPainter({required this.radius, required this.shadows});

  /// 卡片圆角半径（与卡体一致，挖空区域按它取形状）。
  final double radius;

  /// 卡外柔影，与 `HomeCardFrame.baseShadows` 同一组。
  final List<BoxShadow> shadows;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || shadows.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    // layer 要盖住整圈影：模糊的可见外扩约 3σ（σ = blurSigma），再加上位移与扩散。
    var extent = 0.0;
    for (final shadow in shadows) {
      extent = math.max(
        extent,
        shadow.blurSigma * 3 + shadow.offset.distance + shadow.spreadRadius,
      );
    }

    canvas.saveLayer(rect.inflate(extent + 2), Paint());
    for (final shadow in shadows) {
      canvas.drawRRect(
        rrect.shift(shadow.offset).inflate(shadow.spreadRadius),
        shadow.toPaint(),
      );
    }
    // 挖空卡的 footprint：只留卡外那一圈影。
    canvas.drawRRect(rrect, Paint()..blendMode = BlendMode.clear);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant OutsideShadowPainter oldDelegate) =>
      oldDelegate.radius != radius || !listEquals(oldDelegate.shadows, shadows);
}
