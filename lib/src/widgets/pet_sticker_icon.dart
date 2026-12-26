import 'package:flutter/material.dart';

/// 位图「贴纸图标」：按给定边长等比铺满。
///
/// 2026-10 之后工程里的一批图标换成了 1024×1024 的 3D 贴纸（底栏四项、返回键、
/// 小屋勋章、装扮、日期入口…）：透明底、内容已裁到边界并补成方形。它们的渲染口径
/// 与字形图标（`Icon` / `ComicIcon`）完全不同——**不能染色**、按 4x 上限解码、
/// 不承担读屏语义（语义由外层按钮的 `Semantics` / `semanticLabel` 给）。
///
/// 这一枚小控件就是那套口径的唯一落点：调用点只传素材路径与边长，别再各写一份
/// `Image.asset(...cacheWidth...)`（AGENTS §56–§58）。
class PetStickerIcon extends StatelessWidget {
  const PetStickerIcon(this.asset, {this.size = 20, super.key});

  /// 素材路径（`assets/pet_app/` 下的透明底贴纸）。
  final String asset;

  /// 显示边长（dp）：素材是正方形，按这个边长等比铺满。
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      asset,
      width: size,
      height: size,
      // 素材 192px：按 4x 上限解码（42dp 在 4x 屏上是 168px），够用又不浪费内存。
      cacheWidth: (size * 4).round(),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
  }
}
