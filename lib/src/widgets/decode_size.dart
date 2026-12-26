// 图片解码宽度（`cacheWidth` / `decodeWidth`）口径的唯一实现（§6 P2-6、§7.4）。
//
// 两条规则：
// 1. [decodeWidthFor]：解码宽度 = 展示盒逻辑宽 × 设备像素比。仓内原先在
//    快乐时光、相册、相机 AI 报告、首页轮播各写一份同样的算术，改口径时必然
//    漏改，这里收敛为单点（AGENTS §56「只写一次」）。
// 2. [petIdleDecodeWidth]：宠物立绘素材 `home-samoyed-idle.webp` 实测只有
//    **300×300**，而 `ResizeImage` 默认 `allowUpscaling = false` —— 任何 ≥300 的
//    解码宽度拿到的位图**逐像素相同**，只是缓存 key 不同（108/256/300/320/384/
//    700/900 七档各占一份 ImageCache）。本函数把它的 ≥300 档统一压到 300，其它
//    素材原样返回（通用猫待机 480×480，按调用方给的宽度解码）。
//
// 只改「解码目标尺寸 / 缓存 key」，不改 URL、`fit`、`alignment`、布局盒与
// 宽高比（宽高比由引擎保持），因此不产生任何观感差异。

import 'package:flutter/widgets.dart';

import '../theme/pet_tokens.dart';

/// 宠物立绘素材（300×300）的统一立绘解码宽度。
const int petIdleAssetDecodeWidth = 300;

/// 解码宽度 = [logicalWidth]（展示盒逻辑宽）× 设备像素比。
///
/// [logicalWidth] 为 0 或负值时返回 1（`ResizeImage` 不接受 0 宽）。
int decodeWidthFor(BuildContext context, double logicalWidth) {
  final ratio = MediaQuery.devicePixelRatioOf(context);
  final width = (logicalWidth * ratio).round();
  return width < 1 ? 1 : width;
}

/// 固定列数网格的格宽：与 `SliverGridDelegateWithFixedCrossAxisCount` 的
/// `childCrossAxisExtent` **同一算术**
/// （`(可用宽 − 左右 padding − 列间距 ×（列数 − 1）) / 列数`）。
///
/// 网格封面按格宽推导解码宽度时，格宽必须与 `gridDelegate` 同源，否则改列数 /
/// 间距 / padding 后解码宽度会静默失配。
///
/// ⚠️ 不要改用「格子内的 `LayoutBuilder` 取约束」：格内约束会随逐帧动画变化
/// （如素材选择网格的选中态边框 1 → 1.5 是 `AnimatedContainer` 动画），
/// `ResizeImage` 的缓存 key 含宽度 ⇒ 解码宽度逐帧变化 ⇒ 同一张封面被反复解码。
/// 应把 `LayoutBuilder` 放在网格**外层**（拿到的就是网格宽度），再用本函数换算。
///
/// [horizontalPadding] 传网格自身 `padding` 的横向合计。
double gridCellWidth({
  required double availableWidth,
  required int crossAxisCount,
  required double crossAxisSpacing,
  double horizontalPadding = 0,
}) {
  final usableWidth =
      availableWidth -
      horizontalPadding -
      crossAxisSpacing * (crossAxisCount - 1);
  return usableWidth / crossAxisCount;
}

/// 宠物立绘的解码宽度：素材本身只有 300×300 时，把 ≥300 的 [requested]
/// 统一压到 [petIdleAssetDecodeWidth]（解码结果相同，省下多档缓存条目）；
/// 其它素材（含更大的立绘/网络图兜底）按 [requested] 原样返回。
int petIdleDecodeWidth(String asset, int requested) {
  if (!_isPetIdleAsset(asset)) return requested;
  return requested > petIdleAssetDecodeWidth
      ? petIdleAssetDecodeWidth
      : requested;
}

bool _isPetIdleAsset(String asset) {
  return asset == PetAssets.homeSamoyedIdle;
}
