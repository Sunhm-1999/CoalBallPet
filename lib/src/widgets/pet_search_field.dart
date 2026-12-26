import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'comic_icon.dart';

import '../theme/pet_typography.dart';

/// 全 App 统一的**搜索输入框**：白底圆角控件、前缀放大镜、有内容时给清空叉号。
///
/// 收敛自「品种选择页」那枚私有实现（2026-11-02 版式），随后被「能不能吃」页的食物搜索
/// 复用，再被「品种百科」页复用（AGENTS §56/§58：同构组件出现第二处即收敛，禁止复制）。
/// 几处的骨架完全一致，差异只有提示语、`ValueKey` 与下面这几档外观参数。
///
/// ## 几何与外观
///
/// * 高度默认 44dp（[PetSizes.touchTarget]）：与顶栏那枚玻璃返回键同高，也是最小触控尺寸；
///   二级页那条搜索栏传 [largeHeight]（46dp）取大号档；
/// * 白底 + [PetColors.surfaceBorder] 描边，聚焦时描边转 [PetColors.coral]；
/// * 前缀放大镜 20dp、清空叉号 18dp，两侧各自留出 38dp 的图标槽位（按高度同比缩放），
///   文字不会贴到图标上。
///
/// ## 为什么用 `Row` 自己拼，而不是 `InputDecoration.prefixIcon / suffixIcon`
///
/// 用户反馈 2026-10-19：「在能不能吃的搜索框里面搜索后，右边的叉号到中间了，搜索的内容
/// 不见了」——原实现把放大镜与叉号交给 `InputDecoration` 的 `prefixIcon / suffixIcon`
/// 定位：这两个槽位的宽度靠 `prefixIconConstraints / suffixIconConstraints` 的 `minWidth`
/// 撑，一旦和 `InputDecoration.constraints` 的定高、以及大号档的缩放一起参与布局，输入内容
/// 出现后**槽位与文字区的分配就会跑偏**（叉号被挤到中间、文字被盖住）。
///
/// 现在把三块拆成明文的一段 `Row`：左侧固定槽位的放大镜 → `Expanded` 里的输入框 → 右侧
/// 固定槽位的清空键。**文字区宽度＝总宽 − 两个槽位**，叉号永远在最右端，输入内容永远不会
/// 被槽位吃掉；输入框自己的描边/底色关掉（`InputBorder.none`），外观统一由外层那圈
/// [BoxDecoration] 画。
///
/// ## 字号缩放
///
/// 输入框内部固定 1.04 倍（[PetType.withFixedTextScaling]，与旧实现一致）：搜索词是
/// 瞬时输入，跟随系统大字号会被撑出控件高度；页面其余文案仍走各自策略。
///
/// ## 清空按钮
///
/// 只在有内容时出现（零输入时右侧多一枚灰叉号会被读成「这里坏了」）。点它先清空
/// [controller]，再把空串交给 [onChanged]——调用方只需要在 `onChanged` 里做「结果回到
/// 列表顶部 + `setState`」，清空和普通输入走的是同一条路径，不会漂。
class PetSearchField extends StatefulWidget {
  const PetSearchField({
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.clearSemanticLabel,
    this.fieldKey,
    this.clearKey,
    this.height = defaultHeight,
    this.trailing,
    super.key,
  });

  final TextEditingController controller;

  /// 提示语；由调用方按自己的文案目录取（组件里不出现业务文案）。
  final String hintText;

  /// 文本变化（含清空时交回的空串）。
  final ValueChanged<String> onChanged;

  /// 输入框本体的 `ValueKey`（出图用例与自动化按它定位）。
  final Key? fieldKey;

  /// 清空按钮的 `ValueKey`。
  final Key? clearKey;

  /// 清空按钮的读屏标签（按调用方的文案目录取）。
  final String clearSemanticLabel;

  /// 输入区右端的内嵌动作（可选）。
  ///
  /// 现状（2026-10-20 起）：三个调用方都没有传。「能不能吃」的拍照识别早期收在输入框右端，
  /// 后来搬成页面底部那条独立入口，用户口径：「去除能不能吃页面搜索框里面的拍照识别文案，
  /// 现在搜索框只能搜索」——搜索框内只剩搜索这件事。这里作为通用能力保留；有内容时清空叉
  /// 在它左边，两者不抢位置。
  final Widget? trailing;

  /// 控件高度；**默认 [defaultHeight]（44dp）**，与旧实现同值。
  ///
  /// 需要更高的搜索框时传 [largeHeight]（46dp）：「能不能吃」与「品种百科」两页的搜索框
  /// 取大号档（用户口径 2026-12-03「搜索框大一些，就是高度」），更好点也更好读；图标与
  /// 图标槽位随之同比放大，见 [_PetSearchFieldState.build]。
  final double height;

  /// 默认高度（44dp）。与顶栏那枚玻璃返回键同高，也是最小触控尺寸。
  static const double defaultHeight = 44;

  /// 大号高度（46dp）：给二级页那条搜索栏用（「能不能吃」/「品种百科」）。
  static const double largeHeight = 46;

  /// 两侧图标槽位的宽度（默认档口径；大号档按高度同比放大）。
  static const double _iconSlot = 38;

  @override
  State<PetSearchField> createState() => _PetSearchFieldState();
}

class _PetSearchFieldState extends State<PetSearchField> {
  /// 输入框当前是否聚焦（只为把外圈描边换成珊瑚色，与旧实现 `focusedBorder` 同一观感）。
  bool _focused = false;

  /// 输入变化：先交给调用方，再刷一次自己——叉号的出现 / 收起只依赖 [PetSearchField.controller]
  /// 的文字，不能指望每个调用方都在 `onChanged` 里 `setState`。
  void _handleChanged(String value) {
    widget.onChanged(value);
    if (mounted) setState(() {});
  }

  void _clear() {
    widget.controller.clear();
    widget.onChanged('');
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // 清空按钮只在有内容时出现：搜索框里零输入时右侧多一枚灰叉号会读成"这里坏了"。
    final hasText = widget.controller.text.isNotEmpty;
    final height = widget.height;
    // 图标槽位与行内图标随高度同比放大（默认 44dp 档即 38 / 20 / 18，与旧实现逐像素相同）。
    final iconSlot =
        PetSearchField._iconSlot * height / PetSearchField.defaultHeight;
    final leadingIconSize = 20 * height / PetSearchField.defaultHeight;
    final trailingIconSize = 18 * height / PetSearchField.defaultHeight;
    return PetType.withFixedTextScaling(
      context: context,
      child: SizedBox(
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: PetColors.surface,
            borderRadius: BorderRadius.circular(PetRadius.control),
            border: Border.all(
              color: _focused ? PetColors.coral : PetColors.surfaceBorder,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: iconSlot,
                height: height,
                child: Center(
                  child: ComicIcon(
                    LucideIcons.search,
                    size: leadingIconSize,
                    color: PetColors.textTertiary,
                  ),
                ),
              ),
              Expanded(
                child: Focus(
                  onFocusChange: (focused) {
                    if (mounted) setState(() => _focused = focused);
                  },
                  child: TextField(
                    key: widget.fieldKey,
                    controller: widget.controller,
                    onChanged: _handleChanged,
                    textAlignVertical: TextAlignVertical.center,
                    // 描边与底色由外层那圈 `BoxDecoration` 画，输入框自己只留文字。
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: widget.hintText,
                      // 2026-11-23 用户口径（逐字）：「选中品种页面，顶部的输入框里面的
                      // 提示文案是绿色的，改为灰色」——提示语原来用的
                      // `PetColors.textTertiary`(#8C9D93) 是**灰绿**，读起来发绿；
                      // 改成中性暖灰 `textWarmMuted`(#857770)。这是全 App 共用的搜索框
                      // （品种选择 / 品种百科 / 能不能吃），三处一起统一。
                      hintStyle: const TextStyle(
                        color: PetColors.textWarmMuted,
                        fontSize: PetTextSize.body,
                      ),
                    ),
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.body,
                      height: PetTextHeight.body,
                    ),
                  ),
                ),
              ),
              if (hasText)
                Semantics(
                  button: true,
                  label: widget.clearSemanticLabel,
                  child: GestureDetector(
                    key: widget.clearKey,
                    behavior: HitTestBehavior.opaque,
                    onTap: _clear,
                    // 热区就是整个右侧槽位（≈40×高），比一枚 18dp 图标好按得多。
                    child: SizedBox(
                      width: iconSlot,
                      height: height,
                      child: Center(
                        child: ComicIcon(
                          LucideIcons.x,
                          size: trailingIconSize,
                          color: PetColors.textTertiary,
                        ),
                      ),
                    ),
                  ),
                ),
              if (widget.trailing case final trailing?) ...[
                // 内嵌动作与输入区之间留 8dp；与框右缘之间留 4dp，不贴着描边。
                const SizedBox(width: PetSpacing.s2),
                trailing,
                const SizedBox(width: PetSpacing.s1),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
