import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_search_field.dart';

/// 二级页里那条**吸顶搜索栏**：透明底、定高、左右与页面内容同一份留白。
///
/// > **当前状态：没有使用方（保留待用）**。用户口径 2026-12-03（「品种百科和能不能吃的页面
/// > 顶部的搜索栏跟着页面可以一起滑动，不要固定」）之后，「能不能吃」与「品种百科」两处都把它
/// > 换成了普通 `SliverPadding + SliverToBoxAdapter`（留白口径与原吸顶栏逐像素相同，只是不再
/// > `pinned`）。本文件当初正是为这两页收敛出来的（见下），将来若要恢复吸顶行为，直接换回来即可。
/// > 之所以留着而不删：它是另一轮刚收敛的产物，且删掉不会带来任何收益。
///
/// 用法——它本身就是个 sliver，直接放进 `CustomScrollView.slivers` 的第一位：
///
/// ```dart
/// slivers: [
///   PetStickySearchBar(child: PetSearchField(...)),
///   ...
/// ]
/// ```
///
/// 两处在用（**2026-12-03 起改为普通 sliver，见上**）：「能不能吃」与「品种百科」。收敛成一份
/// 是因为两页要求**逐像素一样**（用户口径 2026-10-16：「宠物百科里面的搜索框要和能不能吃的
/// 一样」），AGENTS §56：同构组件第二处即收敛。
///
/// ## 为什么整条透明（三次试错的结论）
///
/// 这条栏的底换过三版，每一版都被读成"一块卡片"，用户三轮反馈指向同一件事：
///
/// 1. 页面底色实色（`PetColors.canvas`）→「怎么有个粉红色的卡片在后面」；
/// 2. 半透明白釉（`PetColors.glassSurfaceFillSoft`）→「还是有一行白色的卡片」；
/// 3. 暖白 + 上实下透渐变 + `BackdropFilter` 模糊 →「搜索框下面又有其他颜色的背景卡片了」。
///
/// 共同点是**只要给它铺底，它自己就成一块看得见的色块**。所以整条透明：滚上来的卡片从
/// 搜索框后面滑过，靠搜索框自己那个白底圆角框遮住它所在的那一块——它是"浮在内容之上的
/// 一枚输入框"，而不是"一条带底色的栏"。副作用是滚动时能看到卡片从它两侧穿过，这正是
/// 浮层式搜索框的常见形态。
///
/// ## 高度
///
/// [height] = 大号搜索框（[PetSearchField.largeHeight]，46dp）+ 上下各 [PetSpacing.s3] 的呼吸；
/// 左右留白取 [PetSizes.pageGutter]，与下方卡片同一份，左边缘一条线齐平。
class PetStickySearchBar extends StatelessWidget {
  const PetStickySearchBar({required this.child, super.key});

  /// 栏里的内容（搜索框本体；高度应与 [height] 里的搜索框档一致）。
  final Widget child;

  /// 吸顶栏高度。
  static const double height = PetSearchField.largeHeight + PetSpacing.s3 * 2;

  @override
  Widget build(BuildContext context) {
    return SliverPersistentHeader(
      pinned: true,
      delegate: _StickySearchBarDelegate(height: height, child: child),
    );
  }
}

/// 定高 delegate：`pinned` 要求 `minExtent == maxExtent`，所以这里只给留白、不画底。
class _StickySearchBarDelegate extends SliverPersistentHeaderDelegate {
  const _StickySearchBarDelegate({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PetSizes.pageGutter,
          vertical: PetSpacing.s3,
        ),
        child: child,
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _StickySearchBarDelegate oldDelegate) =>
      oldDelegate.child != child || oldDelegate.height != height;
}
