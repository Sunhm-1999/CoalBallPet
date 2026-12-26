import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'comic_icon.dart';

import '../theme/pet_typography.dart';

/// 地图悬浮功能按钮：图标 + 底部小号文字标签。
///
/// 用于地图右上角竖排的功能入口（安全围栏、刷新定位、运动轨迹、声光报警等），
/// [active] 为 true 时按钮的图形 / 文字切换为主题色、[pending] 为 true
/// 时整体半透明表示请求进行中。
///
/// 两档材质：
/// * 默认：44×44 圆形按钮面 + 单色图形（首页运动健康地图等既有页面）。
/// * [platedIcon]：图标本身就是按钮的可见体——一枚「实色渐变底板 + 单色负形
///   图形」的扁平图标块（与一级底栏、「我的」页菜单同一套材质），不再套第二层
///   圆面 / 描边。项圈详情页的地图 tab 走这一档。
///
/// 图标默认由 [icon]（[IconData]）提供；需要自定义绘制（如统一的「安全围栏」
/// 房屋+护栏轮廓）时改传 [iconBuilder]，由按钮层把当前图标颜色传入 builder
/// 完成着色。
class MapFeatureButton extends StatelessWidget {
  const MapFeatureButton({
    this.icon,
    this.iconBuilder,
    required this.label,
    required this.active,
    required this.pending,
    required this.activeColor,
    required this.semanticLabel,
    required this.onTap,
    this.platedIcon = false,
    super.key,
  }) : assert(icon != null || iconBuilder != null, 'icon 或 iconBuilder 至少传一个');

  final IconData? icon;
  final Widget Function(Color iconColor)? iconBuilder;
  final String label;
  final bool active;
  final bool pending;
  final Color activeColor;
  final String semanticLabel;
  final VoidCallback onTap;

  /// 是否把图标画成独立的扁平图标块（见类文档）；默认 false 保持圆形按钮面。
  final bool platedIcon;

  /// 扁平档的图标框边长。
  ///
  /// 与一级底栏的 32、设备设置页概览的 84 是同一套比例里的不同档位；地图上这排
  /// 按钮原来占 44dp 圆面，图标块取 40 让整排的视觉体量与改前持平，标签下沿不动。
  static const double _platedSize = 40;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 180),
          opacity: pending ? 0.55 : 1,
          child: platedIcon ? _buildPlated() : _buildCircle(),
        ),
      ),
    );
  }

  /// 扁平档：渐变底板图标 + 标签（不再有圆面 / 描边）。
  ///
  /// 选中（[active]）态由标签颜色与 1.08 的轻微放大表达——与一级底栏「图标恒定
  /// 原色，选中看文字」同一语言；底板色相始终是本功能的主题色，读屏语义不变。
  Widget _buildPlated() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedScale(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          scale: active ? 1.08 : 1,
          child: SizedBox.square(
            dimension: _platedSize,
            child: Center(
              child: iconBuilder != null
                  ? iconBuilder!(activeColor)
                  : ComicIcon(
                      icon,
                      size: _platedSize,
                      color: activeColor,
                      plate: true,
                    ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        _buildLabel(),
      ],
    );
  }

  /// 默认档：44dp 圆形按钮面 + 单色图形（材质与改前逐项一致）。
  Widget _buildCircle() {
    final iconColor = active
        ? PetFlatButtons.primaryInk
        : PetFlatButtons.secondaryInk;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: active ? activeColor : PetFlatButtons.secondaryFace,
            shape: BoxShape.circle,
            // 激活档是实色圆面，扁平口径不描边；未激活档留一条发丝暖描边
            // 把白圆从地图上分出来。
            border: active
                ? null
                : Border.all(
                    color: PetFlatButtons.secondaryBorder,
                    width: PetFlatButtons.borderWidth,
                  ),
          ),
          child: iconBuilder != null
              ? Center(child: iconBuilder!(iconColor))
              : ComicIcon(icon, size: 21, color: iconColor),
        ),
        const SizedBox(height: 4),
        _buildLabel(),
      ],
    );
  }

  /// 竖排按钮下方那行文案：**黑字 + 白色描边**。
  ///
  /// 用户口径 2026-10-23 反复试了几轮：「黑字 + 白描边」→「白字 + 黑描边」→
  /// 「恢复一下黑字白色描边」→「再恢复成白字黑边」→「还是黑字白描边」，最终定在
  /// **黑字 + 白描边**：底层 `stroke` 画白色描边，上层叠黑色实心字，白描边把字从
  /// 底图里"抠"出来，任何底图上都读得清。
  ///
  /// 选中态不把文字染成主题色（保持黑字口径）：按钮圆面本身会填主题色，反馈仍在。
  Widget _buildLabel() {
    const style = TextStyle(
      color: PetFlatButtons.secondaryInk,
      fontSize: PetTextSize.micro,
      height: PetTextHeight.title,
      fontWeight: PetTextWeight.heavy,
      // 同 `MapLocationBubble`：地图页可能没有 `Material` 祖先，不钉死会
      // 继承 `MaterialApp` 的兜底 `_errorTextStyle`（纯黄双下划线），
      // 标签下面漏出黄线（用户 2026-10-19 截图）。
      decoration: TextDecoration.none,
    );
    return Stack(
      alignment: Alignment.center,
      children: [
        // 白色描边层：`strokeWidth` 取 3，单边 1.5dp，10dp 字不会被描糊。
        Text(
          label,
          textScaler: TextScaler.noScaling,
          style: style.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..strokeJoin = StrokeJoin.round
              ..color = PetColors.surface,
          ),
        ),
        Text(label, textScaler: TextScaler.noScaling, style: style),
      ],
    );
  }
}
