import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 全 App 的**玻璃面**（用户口径 2026-10-08 第二轮：App 整体风格参考参考图的浅色
/// 极光底 + 半透明玻璃面 + 大圆角胶囊）。
///
/// 2026-12-23「清白」主题起统一降级为不透明白面 + 1dp 中性描边，不再执行背景
/// 模糊与顶缘受光；构造参数保留兼容旧调用。
///
/// 一层四件事，全工程只此一份实现（AGENTS §56/§58）：
/// 1. **背景磨砂** `BackdropFilter`：背后的极光底与滚动内容被高斯模糊，玻璃面才
///    「透而不穿」（底衬是平的浅色时模糊看不出东西，所以这一层要配 `blurSigma` 用，
///    并靠下面的偏高不透明度兜住安卓过冲时可能采不到背景的情况）；
/// 2. **半透明底** [fill]：默认 [PetColors.glassSurfaceFill]（0.85 白），小控件传
///    [PetColors.glassSurfaceFillSoft]（0.77 白）；
/// 3. **发丝白边** [PetColors.glassSurfaceRim]：在浅色页底上勾出玻璃的轮廓，
///    没有它就只是一块发光的面；
/// 4. **顶缘受光短线** [PetColors.glassSurfaceGlint]：贴住上边 1dp，给玻璃面一层
///    受光的「湿边」（与首页卡片、贴底导航条原来的高光同手法）。
///
/// 落影由调用方通过 [shadows] 传：玻璃面在不同位置的投影语言不同
/// （贴底栏用向上/向下的暖影，浮动控件用 [PetColors.glassSurfaceShadow] 冷影），
/// 本组件不替调用方决定。
///
/// **尺寸由调用方给**：本组件自己不收成内容大小——内部 `Stack` 会把约束透传给子级，
/// 子级里常见的 `Center` 会撑满可用空间，因此固定尺寸的控件要自己套一层
/// `SizedBox.square(dimension: …)`（导航条那种天生铺满约束的反而不用）。
class PetGlassSurface extends StatelessWidget {
  const PetGlassSurface({
    required this.borderRadius,
    this.fill = PetColors.glassSurfaceFill,
    this.blurSigma = defaultBlurSigma,
    this.rimWidth = defaultRimWidth,
    this.showTopGlint = true,
    this.shadows = const [],
    this.child,
    this.clipChild = true,
    super.key,
  });

  /// 整条栏（导航条 / 输入条）的默认模糊强度（逻辑像素）。
  static const double defaultBlurSigma = 0;

  /// 小控件（圆形 / 胶囊按钮）的默认模糊强度：面积小，模糊给低一档，
  /// 免得整枚控件糊成一团。
  static const double controlBlurSigma = 0;

  /// 发丝白边宽度（逻辑像素，token 级固定值）。
  static const double defaultRimWidth = 1;

  /// 顶缘受光短线的高度（逻辑像素）。
  static const double glintHeight = 1;

  /// 顶缘受光短线两端的内缩量占圆角半径的比例（与导航条原来的高光同口径）。
  static const double glintInsetRatio = 0.55;

  /// 外框圆角（逻辑像素）。贴底栏这类只需要圆上面两只角的场景直接传
  /// `BorderRadius.vertical(top: Radius.circular(18))`。
  final BorderRadius borderRadius;

  /// 半透明底色。
  final Color fill;

  /// 背景高斯模糊强度（逻辑像素）。
  ///
  /// **传 0 = 静态玻璃**：不做实时背景采样，只有「半透明底 + 发丝白边 + 顶缘受光」。
  /// 铺在**静态极光底**上的卡片面/面板用这一档（与 `taskSkinGlassTrack` 同一条口径：
  /// 底衬本来就是平的浅色，实时模糊没有内容可糊，白付一次离屏渲染）；一屏有五六张
  /// 卡时这一点尤其重要，否则每张卡各挂一枚 `BackdropFilter`。
  /// 压在**滚动内容**上的玻璃（底部导航条、浮动小控件）仍要真模糊，传默认值。
  final double blurSigma;

  /// 发丝白边宽度；0 表示不画。
  final double rimWidth;

  /// 是否画顶缘受光短线。
  final bool showTopGlint;

  /// 落影，由调用方给（本组件不定义投影语言）。
  final List<BoxShadow> shadows;

  final Widget? child;

  /// 是否把 [child] 裁进圆角。默认裁切；需要让子级动效或选中态越出表面的
  /// 场景（例如底部导航的选中图标）传 false，底色与描边仍按圆角绘制。
  final bool clipChild;

  @override
  Widget build(BuildContext context) {
    // 清白主题：统一成不透明白面 + 1dp 中性描边。`blurSigma` / `showTopGlint`
    // 仍保留在参数里兼容旧调用，但不再产生磨砂或高光层。
    final content = DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        border: rimWidth > 0
            ? Border.all(color: PetColors.glassSurfaceRim, width: rimWidth)
            : null,
        borderRadius: borderRadius,
      ),
      child: child,
    );
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: borderRadius, boxShadow: shadows),
      child: clipChild
          ? ClipRRect(borderRadius: borderRadius, child: content)
          : content,
    );
  }
}
