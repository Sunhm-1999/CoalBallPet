import 'package:flutter/animation.dart';

/// 「按下缩小回弹」按压反馈的动效参数。
///
/// 对应参考实现的 `--pf-scale` / `--pf-press` / `--pf-release` / `--pf-easing`，
/// [dimBrightness] 对应减少动态时的 `filter: brightness(0.92)`。
abstract final class PetPressFeedbackSpec {
  /// 按下时缩到多少倍。
  static const double scale = 0.95;

  /// 按下缩下去用多久（ease-out）。
  static const Duration pressDuration = Duration(milliseconds: 90);

  /// 松手弹回用多久。
  static const Duration releaseDuration = Duration(milliseconds: 320);

  /// 松手弹回的缓动：冲过 1 一点点再回正。
  static const Curve releaseCurve = Cubic(0.34, 1.56, 0.64, 1);

  /// 减少动态时，按下状态的整体亮度系数。
  static const double dimBrightness = 0.92;
}
