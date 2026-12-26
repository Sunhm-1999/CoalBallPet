import 'package:flutter/material.dart';

import 'pet_illustration_background.dart';

/// 全 App 的页面底：**草坪插画 + 高斯模糊 + 暖白蒙层**。
///
/// 2026-10-26 用户口径（逐字）：「我的资产、我的相册页面，页面背景都有问题，不是图片➕
/// 模糊的页面背景，改好后检查其他页面，统一成图片➕模糊效果的那种统一的页面背景」——
/// 此前 2026-10-23 那轮曾把全 App 底统一成平涂薄荷白，之后首页 / 设备 / 福利中心 /
/// 我的 / 专属形象 / 签到等页陆续单独回退；本轮把**这一个共享底组件**整体改回插画模糊，
/// 一处生效、其余 40 余处页面底自动跟随，不再逐页各铺一份。
///
/// 底图、模糊半径与蒙层结构见 [PetIllustrationBackground]（内部复用
/// `FurballBlurredIllustrationBackground`，AGENTS §56/§57：同一套背景只有一份实现）。
///
/// 历史脉络（保留供追溯）：2026-10-08 纯绘制极光底；2026-10-15 草坪插画 + σ16
/// 高斯模糊 + 暖白蒙层；2026-10-23 统一薄荷白平涂；2026-10-26 按用户口径回到插画模糊；
/// 2026-11-17 试过「暖砂预模糊」后按用户口径还原回运行时模糊。
class PetAppBackground extends StatelessWidget {
  const PetAppBackground({super.key, this.paintBaseWhileLoading = true});

  /// 底图就绪前是否先铺暖白底；`false` 时整层一起淡入，就绪前完全透明
  /// （见 [FurballBlurredIllustrationBackground.paintBaseWhileLoading]）。
  final bool paintBaseWhileLoading;

  @override
  Widget build(BuildContext context) {
    return PetIllustrationBackground(
      paintBaseWhileLoading: paintBaseWhileLoading,
    );
  }
}
