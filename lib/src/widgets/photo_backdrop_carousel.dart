import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'home_auto_advance.dart';

/// 满铺照片背景轮播（「快乐时光」卡用）。
///
/// 只负责图片图层本身：索引节拍由 [HomeAutoAdvance] 统一驱动（4.8s、尊重
/// 「减少动态效果」、退后台/非本 Tab 不推进）；遮罩、指示点等叠加内容由
/// [overlayBuilder] 传入，随当前页一起重建。
class PhotoBackdropCarousel extends StatelessWidget {
  const PhotoBackdropCarousel({
    required this.assets,
    required this.borderRadius,
    this.overlayBuilder,
    this.imageProviderFor,
    this.alignment = Alignment.center,
    this.alignments,
    super.key,
  }) : assert(assets.length > 0, '轮播至少要有一张素材'),
       assert(
         alignments == null || alignments.length == assets.length,
         '逐张裁切基准必须与素材等长',
       );

  /// 轮播素材（逻辑顺序即播放顺序）。
  final List<String> assets;

  /// 满铺（`BoxFit.cover`）时采用的裁切基准。
  ///
  /// 卡片比素材宽时只能裁掉素材的上下两条：**顶部对齐**保住主体（宠物头部通常
  /// 贴着画面上沿），居中会把头顶削掉一半。需要保头的照片卡传
  /// [Alignment.topCenter]；其余保持居中。
  final Alignment alignment;

  /// 逐张覆盖 [alignment]；不传时整组统一用 [alignment]。
  ///
  /// 一套素材里往往只有个别几张的头顶贴着画面上沿，其余居中裁切构图正好：全局
  /// 改成顶部对齐会把其余几张的底部内容白白裁掉，所以按张给基准。
  final List<Alignment>? alignments;

  /// 素材 → 图片源；不传时按包内 asset 取（`Image.asset`）。
  ///
  /// 快乐时光卡的品种封面是磁盘文件，用 `FileImage` 传入；其它卡保持原路径。
  final ImageProvider Function(String source)? imageProviderFor;

  /// 图片自身圆角裁剪半径：放在淡入/滑动图层内部，避免异步解码后偶现
  /// 「先方后圆」一帧（flutter/flutter#59155 同类行为）。
  final double borderRadius;

  /// 叠加层（左侧/底部遮罩、指示点等）；返回的 widget 直接进入图片图层
  /// 之上的 Stack。
  final List<Widget> Function(
    BuildContext context,
    int index,
    bool reduceMotion,
  )?
  overlayBuilder;

  @override
  Widget build(BuildContext context) {
    return HomeAutoAdvance(length: assets.length, builder: _buildLayers);
  }

  /// 第 [index] 张照片实际使用的裁切基准。
  Alignment _alignmentAt(int index) {
    final overrides = alignments;
    if (overrides == null || index >= overrides.length) return alignment;
    return overrides[index];
  }

  Widget _buildLayers(BuildContext context, int index, bool reduceMotion) {
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 400);
    const curve = Cubic(0.22, 0.8, 0.22, 1);
    return LayoutBuilder(
      builder: (context, constraints) {
        // 解码宽度按卡片实际约束推导：逻辑宽 × 设备像素比 = 这张卡片真正需要
        // 的物理像素，不超采样、不放大；`ResizeImage` 默认 allowUpscaling=false。
        final decodeWidth = math.max(
          1,
          (constraints.maxWidth * MediaQuery.devicePixelRatioOf(context))
              .round(),
        );
        final overlay =
            overlayBuilder?.call(context, index, reduceMotion) ??
            const <Widget>[];
        return ExcludeSemantics(
          child: Stack(
            fit: StackFit.expand,
            children: [
              for (var i = 0; i < assets.length; i++)
                IgnorePointer(
                  ignoring: i != index,
                  child: AnimatedSlide(
                    offset: i == index ? Offset.zero : const Offset(0.012, 0),
                    duration: duration,
                    curve: curve,
                    child: AnimatedOpacity(
                      opacity: i == index ? 1 : 0,
                      duration: duration,
                      curve: curve,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(borderRadius),
                        clipBehavior: Clip.antiAlias,
                        child: imageProviderFor == null
                            ? Image.asset(
                                assets[i],
                                fit: BoxFit.cover,
                                alignment: _alignmentAt(i),
                                // 换图（如切宠物后换成另一品种封面）时保留上一帧，
                                // 避免解码间隙闪一帧空白；解码完成即无缝接上。
                                gaplessPlayback: true,
                                cacheWidth: decodeWidth,
                              )
                            : Image(
                                image: ResizeImage.resizeIfNeeded(
                                  decodeWidth,
                                  null,
                                  imageProviderFor!(assets[i]),
                                ),
                                fit: BoxFit.cover,
                                alignment: _alignmentAt(i),
                                gaplessPlayback: true,
                              ),
                      ),
                    ),
                  ),
                ),
              ...overlay,
            ],
          ),
        );
      },
    );
  }
}

/// 轮播指示点：当前页加宽高亮，与卡片圆角风格保持一致。
///
/// 默认配色是「快乐时光」卡深色文案那一档（暖棕）；压在照片上的卡（如照护入口卡）
/// 通过 [activeColor] / [inactiveColor] / [shadows] 换成暖白 + 柔影，几何形制不变
/// （AGENTS §59：参数化而不是复制一份）。
class PhotoCarouselDots extends StatelessWidget {
  const PhotoCarouselDots({
    required this.count,
    required this.index,
    required this.reduceMotion,
    this.activeColor = const Color(0xCC463A35),
    this.inactiveColor = const Color(0x59463A35),
    this.shadows = const <BoxShadow>[],
    super.key,
  });

  /// 圆点（含当前页那枚拉长的胶囊点）的高度。
  ///
  /// 单点几何的唯一出处：照护入口卡的「页码点条带」按它算高度
  /// （见 `home_care_entry_card.dart` 的 `_dotsStripHeight`），
  /// 不在这里再被别处抄一份。
  static const double height = 5;

  final int count;
  final int index;
  final bool reduceMotion;

  /// 当前页圆点色（默认暖棕）。
  final Color activeColor;

  /// 其余页圆点色（默认淡暖棕）。
  final Color inactiveColor;

  /// 圆点投影：压在照片上时给一层暖黑柔影，亮底照片上圆点也立得住。
  final List<BoxShadow> shadows;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var dotIndex = 0; dotIndex < count; dotIndex++)
          AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 240),
            margin: EdgeInsets.only(left: dotIndex == 0 ? 0 : 5),
            width: dotIndex == index ? 14 : 5,
            height: height,
            decoration: BoxDecoration(
              color: dotIndex == index ? activeColor : inactiveColor,
              borderRadius: BorderRadius.circular(3),
              boxShadow: shadows,
            ),
          ),
      ],
    );
  }
}
