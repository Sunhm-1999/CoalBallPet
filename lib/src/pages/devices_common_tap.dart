// 设备页共享按压容器。

import 'package:flutter/material.dart';

/// 设备页共享按压容器：按压时给底色做 120ms 渐变，松开再淡出。
///
/// 颜色过渡的端点必须**同色相**（见 [DeviceTapTargetState._transitionEnds]）：
/// `Colors.transparent` 是 `0x00000000`，它的 RGB 同样是纯黑，直接拿来当过渡
/// 端点，`Color.lerp` 就会把中间帧拖成半透明灰黑——暖白面板上是一块会闪一下的
/// 灰黑方块（用户口径 2026-10-13：「点击切换后底部导航栏会闪现一下黑色的模块」）。
class DeviceTapTarget extends StatefulWidget {
  const DeviceTapTarget({
    super.key,
    required this.onTap,
    required this.semanticLabel,
    required this.child,
    this.borderRadius = 12,
    this.color = Colors.transparent,
    this.pressedColor = Colors.transparent,
    this.border,
    this.boxShadow,
    this.gradient,
  });

  final VoidCallback? onTap;
  final String semanticLabel;
  final Widget child;
  final double borderRadius;
  final Color color;
  final Color pressedColor;
  final Border? border;
  final List<BoxShadow>? boxShadow;

  /// 静止态的渐变面片（扁平主行动那一条品牌珊瑚渐变）；按压时整片换成
  /// [pressedColor] 实色，与其余设备按钮的按压口径一致。
  final Gradient? gradient;

  @override
  State<DeviceTapTarget> createState() => DeviceTapTargetState();
}

class DeviceTapTargetState extends State<DeviceTapTarget> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  /// 底色过渡的两个端点（静止态 / 按压态）。
  ///
  /// 端点是 `Colors.transparent`（`0x00000000`，RGB 也是纯黑）时，把它换成本组件
  /// 另一端那个颜色的**同色相全透明色**：静止 / 按压的**可见像素逐位不变**
  /// （透明端 alpha 仍是 0，本来就画不出东西），但 `Color.lerp` 不再经过灰黑。
  ///
  /// 用例：项圈详情底栏（`pressedColor = #FFF0E9`，静止态默认透明）——旧实现按下
  /// 与松开的中段都落在 `ARGB(128,127,120,116)`，叠在暖白栏面上就是一块闪一下的
  /// 灰黑方块；归一化后整段过渡只改 alpha，色相全程是那枚暖粉。
  ({Color rest, Color pressed}) get _transitionEnds {
    final rest = widget.color;
    final pressed = widget.pressedColor;
    return (
      rest: rest.a == 0 ? pressed.withValues(alpha: 0) : rest,
      pressed: pressed.a == 0 ? rest.withValues(alpha: 0) : pressed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ends = _transitionEnds;
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => _setPressed(true),
        onTapCancel: widget.onTap == null ? null : () => _setPressed(false),
        onTapUp: widget.onTap == null ? null : (_) => _setPressed(false),
        onTap: widget.onTap,
        child: RepaintBoundary(
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 120),
            decoration: BoxDecoration(
              gradient: _pressed ? null : widget.gradient,
              color: _pressed
                  ? ends.pressed
                  : (widget.gradient == null ? ends.rest : null),
              border: widget.border,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              boxShadow: widget.boxShadow,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
