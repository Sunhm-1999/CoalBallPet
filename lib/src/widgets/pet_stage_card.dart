import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_animated_frame_pause.dart';
import 'viewport_visibility.dart';

/// 通用宠物舞台卡：与「毛球小屋」主页宠物卡共用同一套尺寸和铺图播放口径。
///
/// 卡体固定为 [PetSizes.homePetStageCardHeight] 高，宽度随所在内容区；[foreground]
/// 留给调用方叠放页面特有控件。身份条、入口等不属于舞台本体的内容放在卡片外组合。
class PetStageCard extends StatelessWidget {
  const PetStageCard({
    required this.animationAsset,
    required this.stillAsset,
    this.foreground,
    this.reduceMotion = false,
    super.key,
  });

  /// 当前物种对应的默认循环动画。
  final String animationAsset;

  /// [animationAsset] 的静态首帧：解码前、减少动效及离屏暂停时显示。
  final String stillAsset;

  /// 叠在舞台卡面上的页面专属控件（主页的分享来源标签、身份证入口等）。
  final Widget? foreground;

  /// 调用方已知舞台正在滚动或需要固定首帧时为 `true`。
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        key: const ValueKey('home-play-card'),
        height: PetSizes.homePetStageCardHeight,
        clipBehavior: Clip.antiAlias,
        decoration: PetCardDecoration.face(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF3F6FF), Color(0xFFF8FAFC), Color(0xFFE5F1ED)],
            stops: [0, 0.48, 1],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [_buildStageImage(context), ?foreground],
        ),
      ),
    );
  }

  /// 全幅舞台画面；减少动效、解码等待、离屏与退后台时只保留同一支素材的首帧。
  Widget _buildStageImage(BuildContext context) {
    final still = Image.asset(
      stillAsset,
      key: const ValueKey('home-play-pet-still'),
      fit: BoxFit.cover,
      alignment: Alignment.center,
      excludeFromSemantics: true,
    );
    if (reduceMotion || MediaQuery.disableAnimationsOf(context)) return still;

    final animated = Image.asset(
      animationAsset,
      key: const ValueKey('home-play-pet-animated'),
      fit: BoxFit.cover,
      alignment: Alignment.center,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (frame == null && !wasSynchronouslyLoaded) return still;
        return child;
      },
      errorBuilder: (_, _, _) => still,
    );
    return ViewportVisibility(
      margin: PetSizes.homePetCardPauseMargin,
      child: PetAnimatedFramePause(animated: animated, still: still),
    );
  }
}
