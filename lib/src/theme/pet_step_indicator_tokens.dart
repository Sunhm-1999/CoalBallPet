import 'package:flutter/animation.dart';

/// 「步骤条切换」的进度线、节点几何与动效参数。
///
/// 进度线只沿水平方向做 `scaleX`，锚点在左侧；切换步骤时由隐式动画按
/// [progressDuration] 与 [progressCurve] 推进，不改变节点或内容的布局宽度。
abstract final class PetStepIndicatorStyle {
  /// 进度线推进时长。
  static const Duration progressDuration = Duration(milliseconds: 400);

  /// 进度线推进缓动：cubic-bezier(0.22, 1, 0.36, 1)。
  static const Curve progressCurve = Cubic(0.22, 1, 0.36, 1);

  /// 进度线可见高度。
  static const double trackHeight = 3;

  /// 完成 / 当前节点的圆点直径。
  static const double dotSize = 26;

  /// 当前节点背后的浅色光环直径。
  static const double activeHaloSize = 36;

  /// 键盘焦点描边层直径。
  static const double focusRingSize = 40;

  /// 未完成节点描边宽度。
  static const double borderWidth = 1.5;

  /// 键盘焦点描边宽度。
  static const double focusRingWidth = 2;
}
