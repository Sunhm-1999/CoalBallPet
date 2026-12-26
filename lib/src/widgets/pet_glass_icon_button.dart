import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'back_arrow.dart';
import 'pet_pressable.dart';

/// 二级页 / 工具栏顶栏那枚 **42dp 图标钮**：返回键与工具键共用同一份几何（44 触控 /
/// 42 可见 / 20 图标框），材质再按用途分家。
///
/// 为什么抽这一枚（2026-10-12）：问答页顶栏右侧的「历史记录」入口原本是**裸图标**
/// （`IconButton` + 22dp 灰色图标，无容器、无落影），与同一行左侧那枚玻璃返回键读成
/// 两种语言——截图里顶栏因此左右不对称，是「拼装感」的第一来源。
///
/// 材质只有一份出处（AGENTS §56/§58）：
/// - **工具键**（问答页历史记录等）：本控件自己画那层 42dp 白底 + 一条暖发丝描边
///   （[plate] = `true`，2026-12 扁平口径，无背景模糊 / 顶缘受光 / 落影）；
/// - **返回键**：整枚面片由 `BackArrowIcon` 自己画（2026-10 用户口径：奶白圆面 +
///   白色发丝边 + 深墨细箭头），本控件传 [plate] = `false` —— 再垫一层白底只会在
///   圆面之外露出四个方角，是死装饰兼观感 bug。
///
/// **按压反馈刻意取 [PetPressFeedback.none]**：这枚控件的前身（`ProfileBackButton`）
/// 是裸 `GestureDetector`，全 App 23 处调用都靠面片自己的质感承担按压态；本轮是
/// 美化问答页顶栏，不顺手改全局顶栏控件的交互（AGENTS §29/§52）。[PetPressable] 在这里
/// 只负责给出统一的 `Semantics(button: true)` 与触控区。
class PetGlassIconButton extends StatelessWidget {
  const PetGlassIconButton({
    required this.child,
    required this.onPressed,
    this.semanticLabel,
    this.tooltip,
    this.plate = true,
    this.contentSize = iconSize,
    super.key,
  });

  /// 图标本体：按 [contentSize] 见方铺开（图标 / 自绘 painter 都可以）。
  final Widget child;

  final VoidCallback onPressed;

  /// 无障碍标签（读屏口径）。
  final String? semanticLabel;

  /// 长按浮层提示；为 null 时不挂 `Tooltip`。
  final String? tooltip;

  /// 是否由本控件画那层 42dp 白底 + 暖发丝描边。
  ///
  /// - 工具键（形象生成页顶栏等）保持 `true`；
  /// - 返回键传 `false`：面片由 `BackArrowIcon` 整枚绘制（`ProfileBackButton` 已如此），
  ///   再垫一层白底只会在圆形面片之外露出四个方角；
  /// - 2026-10-27 用户口径（问答页「历史问答」键）：「不要白色卡片背景，按钮大一些」——
  ///   这枚也传 `false`，只留 [child] 那张贴纸本身浮在顶栏上。
  final bool plate;

  /// 内容盒边长，默认 [iconSize]（20dp，全 App 顶栏小控件的统一口径）。
  ///
  /// 只有「不要面片、图标要更大」的图标键才覆盖它（问答页历史键传 30dp）；
  /// 返回键一律用默认值，不要在这里改全局几何。
  final double contentSize;

  /// 触控区边长（44dp，= [PetSizes.touchTarget]）。
  ///
  /// 与 [visibleSize] / [iconSize] 一起构成**全 App 左上角返回键的唯一尺寸口径**
  /// （2026-10-13 用户口径「左上角的返回需要整个 app 保持统一的大小，不要有大有小」）：
  /// 触控 44 / 可见 42 / 图标框 20。任何左上角返回控件都按这三个数取几何，别再各写一份；
  /// 材质与颜色仍按各页 token（§29 只统一尺寸，不动观感）。
  ///
  /// 另一条同样重要的：**可见方块恒为 42×42**。`AppBar.leading` 给的是「宽度 =
  /// `leadingWidth`、高度 = 工具栏高度（56）」的**紧约束**，直接把 `SizedBox.square(42)`
  /// 放进去会被撑成 48×56（这正是设备设置族返回键偏大的根因）——必须像本控件这样在外层
  /// 触控区里再 `Center` 一层，让可见方块保持正方形。
  static const double touchSize = PetSizes.touchTarget;

  /// 可见按钮边长；触控区是 [touchSize]（44dp）。
  static const double visibleSize = 42;

  /// 图标绘制盒边长（20dp）：与返回箭头共用同一档尺寸
  /// （[backArrowIconBoxSize]，`back_arrow.dart`），全 App 顶栏小控件只有这一个数。
  static const double iconSize = backArrowIconBoxSize;

  @override
  Widget build(BuildContext context) {
    final content = Center(
      child: SizedBox.square(dimension: contentSize, child: child),
    );
    Widget button = SizedBox.square(
      dimension: touchSize,
      child: Center(
        // 42dp 必须由这里的 SizedBox 钉住：`PetGlassSurface` 不会自己收成图标大小
        //（内部 `Stack` 透传约束，里面的 `Center` 会撑满可用空间）。
        child: SizedBox.square(
          dimension: visibleSize,
          // 工具键档（[plate]）：白底 + 一条发丝暖描边，不做背景模糊、顶缘受光与落影
          //（用户 2026-12 扁平口径）。返回键不铺这一层——它的奶白圆面由
          // `BackArrowIcon` 整枚绘制，42dp 正好与这里的可见方块重合。
          child: plate
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    color: PetColors.surface,
                    borderRadius: BorderRadius.circular(PetRadius.glassControl),
                    border: Border.all(
                      color: PetColors.surfaceBorder,
                      width: PetFlatButtons.borderWidth,
                    ),
                  ),
                  child: content,
                )
              : content,
        ),
      ),
    );
    if (tooltip != null) {
      button = Tooltip(message: tooltip!, child: button);
    }
    return PetPressable(
      // 内容自己就是一枚成品方形控件，不需要再裁一层圆角（裁了会把方角切掉）。
      clip: false,
      borderRadius: PetRadius.glassControl,
      semanticLabel: semanticLabel,
      feedback: PetPressFeedback.none,
      onTap: onPressed,
      child: button,
    );
  }
}
