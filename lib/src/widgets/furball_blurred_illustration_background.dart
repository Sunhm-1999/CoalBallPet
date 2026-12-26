import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 插画底图的模糊半径（逻辑像素）。传 0 = 底图**已自带模糊**，运行时不再挂
/// `ImageFiltered`（素材侧烘焙时用得上）。
///
/// 用户口径 2026-11-17：「回到方案E，但是方案E又太模糊了」——这条是「整页糊成一团」
/// 的直接旋钮。**20 → 8**：σ20 下整屏只剩一团灰绿雾，读不出是一张照片；σ8 时宠物、
/// 草地、云的轮廓都还能认出来，又不至于像原方案 σ16 那样把蓝天绿草糊得满屏都是。
/// 再往上调（12 / 16）会重新向「雾」退化，往下调（6 以下）细节开始抢卡片。
const double furballIllustrationBackgroundBlurSigma = 8;

/// 模糊前的底图放大系数，避免图层边缘采样到透明像素后出现浅色细边。
///
/// 只在 [FurballBlurredIllustrationBackground.blurSigma] > 0（运行时模糊）时生效。
const double furballIllustrationBackgroundOverscan = 1.12;

/// 底图相对 [FurballBlurredIllustrationBackground.baseColor] 的**不透明度**。
///
/// 1 = 底图原样铺；小于 1 时按这个比例混到兜底色上。
///
/// 用户口径 2026-11-17：「方案E又太模糊了」——**0.62 → 0.92**：0.62 那档照片只留一点
/// 温度，整页读起来是「雾」；0.92 让照片本身立住，剩下 8% 的暖白只用来压一压冷调。
/// 与 σ8 是配套的两个数：模糊决定「认不认得出」，不透明度决定「照片在不在」。
const double furballIllustrationBackgroundImageOpacity = 0.92;

/// 底图解码完成后整体淡入的时长（避免解码好的那一帧从纯色硬跳）。
const Duration furballIllustrationBackgroundFadeIn = Duration(
  milliseconds: 220,
);

/// 全屏插画背景：按父容器铺满、做高斯模糊（[blurSigma]，0 = 素材已自带模糊），
/// 再叠暖白渐变蒙层。
///
/// 各页面共用这套视觉骨架，只通过 [assetName] 更换底图。
///
/// **全 App 只有这一份背景**（AGENTS §56/§57）：同一张底图每多挂一个
/// `ImageFiltered` 就是多付一整屏离屏模糊。2026-11-17 之前主 Tab 的每一页都同时挂着
/// 三份（外壳一份、页面一份、状态栏实面一份），现在只剩页面自己那**一份**。
class FurballBlurredIllustrationBackground extends StatefulWidget {
  const FurballBlurredIllustrationBackground({
    super.key,
    required this.assetName,
    this.baseColor = PetColors.canvas,
    this.scrimTop = PetColors.circleScrimTop,
    this.scrimBottom = PetColors.circleScrimBottom,
    this.blurSigma = furballIllustrationBackgroundBlurSigma,
    this.imageOpacity = furballIllustrationBackgroundImageOpacity,
    this.paintBaseWhileLoading = true,
  });

  final String assetName;

  /// 底图解码前 / 边缘过扫之外的兜底色，同时充当 [imageOpacity] < 1 时的那层垫色。
  ///
  /// 默认跟随全 App 画布 [PetColors.canvas]；首页回退到暖白插画底时传入
  /// [PetColors.homeBackdropCanvas]（2026-10-25 口径，见 `home_backdrop.dart`）。
  final Color baseColor;

  /// 蒙层顶部 / 底部色。默认取画布同色蒙层；首页传暖白档。
  final Color scrimTop;
  final Color scrimBottom;

  /// 运行时高斯模糊半径；**0 = 素材已烘焙**，直接画图，一个图层都不多开。
  final double blurSigma;

  /// 底图不透明度（1 = 原样铺）。小于 1 时按这个比例混到 [baseColor] 上。
  final double imageOpacity;

  /// 底图就绪前是否先铺一层「[baseColor] + 蒙层」的暖白底。
  ///
  /// `true`（默认、既有行为）：底色与蒙层常驻，只让底图淡入——首帧起就有不透明的
  /// 暖白底兜住，任何时候都不会露下层内容。
  ///
  /// `false`：**整层（底色 + 底图 + 蒙层）一起淡入**，就绪前完全透明，让下层的同一张
  /// 插画底透出来。用户口径 2026-11-19：「切页面的时候会从一个暖白底色切换过来……
  /// 预期是一点暖白底色都不要有，就只是蓝灰的」——项圈四个 tab 用这一档：每个 tab 页
  /// 自己铺底，淡入从透明开始，叠在宿主页那张同款底上，切 tab 不会先闪一层暖白。
  final bool paintBaseWhileLoading;

  @override
  State<FurballBlurredIllustrationBackground> createState() =>
      _FurballBlurredIllustrationBackgroundState();
}

class _FurballBlurredIllustrationBackgroundState
    extends State<FurballBlurredIllustrationBackground> {
  /// 底图是否已经解码出首帧（决定淡入进度）。
  bool _imageReady = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _precache();
  }

  @override
  void didUpdateWidget(FurballBlurredIllustrationBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assetName != widget.assetName) {
      _imageReady = false;
      _precache();
    }
  }

  /// 先在模糊层**之外**把底图解码好，再让整层淡入。
  ///
  /// 原来的淡入挂在 `ImageFiltered` 里面（`Image.asset.frameBuilder`）：那 220ms 里
  /// 模糊的输入每帧都在变，等于每次进页面把整屏高斯重做十几次，而这一层底下往往还
  /// 压着卡片玻璃的 `BackdropFilter`。改成「先解码、后整体淡入」后，模糊只算一次，
  /// 淡入期间只是把已缓存的模糊层按 alpha 合上去。
  void _precache() {
    if (_imageReady) return;
    unawaited(
      precacheImage(AssetImage(widget.assetName), context).then<void>(
        (_) {
          if (!mounted) return;
          setState(() => _imageReady = true);
        },
        // 解码失败（资源缺失 / 存储异常）就当没有底图：留兜底色 + 蒙层，不卡在半透明。
        onError: (Object error, StackTrace stackTrace) {
          if (!mounted) return;
          setState(() => _imageReady = true);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double sigma = widget.blurSigma;
    final double opacity = widget.imageOpacity;

    Widget layer = Image.asset(
      widget.assetName,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      filterQuality: FilterQuality.medium,
      // 不透明度 1 时整套混色都不挂，连一次 per-pixel 混合都省掉。
      color: opacity >= 1
          ? null
          : widget.baseColor.withValues(alpha: 1 - opacity),
      colorBlendMode: opacity >= 1 ? null : BlendMode.srcATop,
      gaplessPlayback: true,
    );

    if (sigma > 0) {
      // 运行时模糊档（旧路径）：过扫 + 裁剪 + 模糊，模糊结果单独成层，
      // 淡入只改合成 alpha、不重算高斯。
      layer = ClipRect(
        child: Transform.scale(
          scale: furballIllustrationBackgroundOverscan,
          child: RepaintBoundary(
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: layer,
            ),
          ),
        ),
      );
    }

    final Widget scrim = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [widget.scrimTop, widget.scrimBottom],
        ),
      ),
    );

    if (widget.paintBaseWhileLoading) {
      return RepaintBoundary(
        child: ColoredBox(
          color: widget.baseColor,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedOpacity(
                opacity: _imageReady ? 1 : 0,
                duration: furballIllustrationBackgroundFadeIn,
                curve: Curves.easeOut,
                child: layer,
              ),
              scrim,
            ],
          ),
        ),
      );
    }

    // `paintBaseWhileLoading == false`：底色 / 底图 / 蒙层一起淡入，就绪前这一层是
    // **完全透明**的（不再先铺暖白底），下层的同一张插画底原样透出来，视觉上不会出现
    // 「暖白 → 蓝灰」的一次跳变。
    return RepaintBoundary(
      child: AnimatedOpacity(
        opacity: _imageReady ? 1 : 0,
        duration: furballIllustrationBackgroundFadeIn,
        curve: Curves.easeOut,
        child: ColoredBox(
          color: widget.baseColor,
          child: Stack(fit: StackFit.expand, children: [layer, scrim]),
        ),
      ),
    );
  }
}
