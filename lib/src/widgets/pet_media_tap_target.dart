import 'package:flutter/material.dart';

/// 播放器控件里的一枚**方形图标触控位**（返回 / 播放 / 暂停 / 静音 / 全屏共用）。
///
/// 全 App 的播放器控制条都是同一套骨架：44dp 方形热区 + 读屏「按钮」语义 + 图标居中；
/// 材质（玻璃片、贴纸图标、是否压暗底）由调用方给的 [child] 决定，点按**不加**按压
/// 动画（各处此前也没有，§60 行为不变）。
///
/// 2026-11-17「每日精彩」播放页重排控制条时按 §58 收敛：此前云回看播放器
/// （`devices_message_detail_widgets.dart` 的 `_CloudControlButton`）、卡回看播放器
/// （`camera_card_review_page.dart` 的 `_VideoControl`）、快乐时光全屏
/// （`happy_time_media_widgets.dart` 的 `_FullscreenButton`）各写了一份同构实现。
class PetMediaTapTarget extends StatelessWidget {
  const PetMediaTapTarget({
    super.key,
    required this.semanticsLabel,
    required this.child,
    this.onTap,
    this.dimension = 44,
  });

  /// 读屏标签（播放 / 暂停 / 静音 / 退出全屏……）。
  final String semanticsLabel;

  /// 图标本体；只负责画面，不承担触控与语义。
  final Widget child;

  final VoidCallback? onTap;

  /// 热区边长（默认 44dp，够到最小触控口径）。
  final double dimension;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: dimension,
          child: Center(child: child),
        ),
      ),
    );
  }
}
