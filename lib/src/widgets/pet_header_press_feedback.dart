import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 顶栏控件的**按压反馈**（毛球小屋顶栏宠物切换区 / 顶栏「+」珊瑚胶囊、
/// 设备页顶栏「添加设备」）。
///
/// 为什么单独一份（AGENTS §56/§58）：这套反馈原先只写在 `home_header.dart` 的
/// 私有 `_HeaderTap` 里，2026-10-14 设备页顶栏的「+」按用户口径与毛球小屋顶栏
/// 那枚对齐时出现了第二个使用方，故按 §58 收敛到一处——缩放 0.985 + 下沉 4%
/// （`PetMotion.instant`）的取值口径只有这一份实现。
///
/// 职责边界：只负责交互与语义，不画材质、不管几何——外框尺寸、圆角、内容都由
/// 调用方给。语义树与收敛前逐项一致（`Semantics(button: true, label: …)` 包
/// `GestureDetector`），故调换实现不影响无障碍行为（§60）。
class PetHeaderPressFeedback extends StatefulWidget {
  const PetHeaderPressFeedback({
    required this.child,
    required this.onTap,
    required this.semanticLabel,
    this.selected,
    super.key,
  });

  final Widget child;
  final VoidCallback onTap;
  final String semanticLabel;

  /// 读屏的选中态；`null` = 不是可选中控件（保持既有按钮语义不变）。
  final bool? selected;

  @override
  State<PetHeaderPressFeedback> createState() => _PetHeaderPressFeedbackState();
}

class _PetHeaderPressFeedbackState extends State<PetHeaderPressFeedback> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          duration: PetMotion.instant,
          scale: _pressed ? 0.985 : 1,
          child: AnimatedSlide(
            duration: PetMotion.instant,
            offset: _pressed ? const Offset(0, 0.04) : Offset.zero,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
