import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 宽屏（折叠屏展开 / iPad / 分屏窗口）下把页面内容**限宽并居中**；手机竖屏原样透传。
///
/// 为什么需要它：iPhone Duo（苹果首款折叠屏 iPhone）内屏实测 viewport 为
/// **951 × 669 pt**，卡片与表单若铺满整宽，会出现「一行文字横跨近千 dp、进度条拉得
/// 极长」这类观感问题。这里统一把**内容**收到 [PetLayout.contentMaxWidth] 并水平居中，
/// **背景仍由页面自己铺满**——所以接入时只包内容层，不要把这个组件套在背景外面。
///
/// 两条硬约束（改动前先读）：
/// 1. **窄屏必须逐像素不变**：可用宽度 ≤ 上限时这里直接 `return child`，连一层 widget
///    都不加，手机版式与接入前完全一致（AGENTS §29/§52：既有已验收布局不重排）。
/// 2. **不要图省事用 `Align` / `Center` / `Row` 直接包**：它们会把高度约束**放松**，
///    内容里只要有 `Expanded` / `Flexible`（本工程页面里大量存在）就会直接报
///    「RenderFlex children have non-zero flex but incoming height constraints are
///    unbounded」。所以宽屏分支用 `SizedBox` 显式把父级高度还回去。
class PetCenteredContent extends StatelessWidget {
  const PetCenteredContent({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const maxWidth = PetLayout.contentMaxWidth;
        if (constraints.maxWidth <= maxWidth) return child;
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: maxWidth,
            // 高度按父级给回（有界时才给），保证内容里的 Expanded 仍有解。
            height: constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : null,
            child: child,
          ),
        );
      },
    );
  }
}
