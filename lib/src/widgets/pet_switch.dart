// 全 App 通用开关：HyperOS 风格 MiuixSwitch。
//
// 2026-12-25 全 App 迁移到 Miuix / HyperOS 风格：开关原先是自绘的 3D 轨道，
// 现在直接使用 `flutter_miuix` 的 [MiuixSwitch]（49×28 轨道，带滑动和按压弹簧）。
// 大号档通过等比放大保留原来的可见尺寸（60×36），占位尺寸与布局不变。

import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

class PetSwitch extends StatelessWidget {
  const PetSwitch({
    required this.value,
    this.onChanged,
    this.enabled = true,
    this.large = false,
    super.key,
  });

  final bool value;

  /// 为空 = 只读展示（不响应点击，但语义仍可读）。
  final ValueChanged<bool>? onChanged;

  /// 是否可操作；为 false 时交给 MiuixSwitch 的 disabled 配色。
  final bool enabled;

  /// 大号档：仅用于「智能喂食」总开关这类需要更醒目的页面级开关。
  ///
  /// MiuixSwitch 固定轨道 49×28；大号时按 60 / 49 等比放大到与旧档相同的可见
  /// 宽度，外层仍占 60×36，不影响既有布局。
  final bool large;

  static const double _largeWidth = 60;
  static const double _largeHeight = 36;
  static const double _largeScale =
      _largeWidth / MiuixSwitchDefaults.trackWidth;

  @override
  Widget build(BuildContext context) {
    final canTap = enabled && onChanged != null;
    final control = MiuixSwitch(
      value: value,
      enabled: enabled,
      onChanged: canTap ? (next) => onChanged!(next) : null,
    );
    if (!large) return control;
    return SizedBox(
      width: _largeWidth,
      height: _largeHeight,
      child: Center(
        child: Transform.scale(scale: _largeScale, child: control),
      ),
    );
  }
}
