import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

/// 遮罩「第一帧就到位」的底部弹层；除遮罩时机外与 `showModalBottomSheet` 同语义。
///
/// 为什么需要它：Flutter 把 modal barrier 的浓度绑在弹层自身的进场动画上
/// （`ModalRoute.buildModalBarrier` 用 `animation` 驱动 `ColorTween`，再叠
/// `barrierCurve`），默认观感是「遮罩跟着面板一起从下往上淡入」。日期日历这类
/// 弹层要求遮罩**立刻**铺满，所以这里用 [ModalBottomSheetRoute] 的子类把
/// `barrierCurve` 换成瞬时曲线：`Curve.transform` 只在 t == 0 / t == 1 短路，
/// 其余 t 直接映射到 1 ⇒ 首帧之后遮罩恒为最终浓度。
///
/// 面板的滑入/滑出、拖拽关闭、点遮罩关闭、无障碍语义与 `sheetAnimationStyle`
/// 全部沿用 Flutter 原实现（只覆盖了 `barrierCurve`）。
Future<T?> showInstantScrimBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? barrierColor,
  BoxConstraints? constraints,
  bool isScrollControlled = true,
  bool useSafeArea = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool instantScrim = true,
  double barrierBlur = 0,
  AnimationStyle? sheetAnimationStyle,
  RouteSettings? routeSettings,
}) {
  assert(debugCheckHasMediaQuery(context));
  assert(debugCheckHasMaterialLocalizations(context));

  final navigator = Navigator.of(context);
  final localizations = MaterialLocalizations.of(context);
  return navigator.push<T>(
    _InstantScrimModalBottomSheetRoute<T>(
      builder: builder,
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      isScrollControlled: isScrollControlled,
      barrierLabel: localizations.scrimLabel,
      barrierOnTapHint: localizations.scrimOnTapHint(
        localizations.bottomSheetLabel,
      ),
      backgroundColor: Colors.transparent,
      constraints: constraints,
      isDismissible: isDismissible,
      modalBarrierColor: barrierColor,
      barrierBlur: barrierBlur,
      instantScrim: instantScrim,
      enableDrag: enableDrag,
      useSafeArea: useSafeArea,
      sheetAnimationStyle: sheetAnimationStyle,
      settings: routeSettings,
    ),
  );
}

/// [ModalBottomSheetRoute] + 瞬时遮罩（只覆盖 `barrierCurve`）。
class _InstantScrimModalBottomSheetRoute<T> extends ModalBottomSheetRoute<T> {
  _InstantScrimModalBottomSheetRoute({
    required super.builder,
    required super.isScrollControlled,
    super.capturedThemes,
    super.barrierLabel,
    super.barrierOnTapHint,
    super.backgroundColor,
    super.constraints,
    super.isDismissible = true,
    super.enableDrag = true,
    super.modalBarrierColor,
    super.useSafeArea = false,
    super.sheetAnimationStyle,
    super.settings,
    this.barrierBlur = 0,
    this.instantScrim = true,
  });

  /// 遮罩背后的模糊半径（0 = 不模糊）；每日必做记录弹层按原型给 5。
  final double barrierBlur;

  /// true = 遮罩第一帧就到位（既有行为）；false = 跟着面板用 240ms 淡入
  /// （每日必做记录弹层的原型是 `.24s`）。
  final bool instantScrim;

  @override
  Curve get barrierCurve =>
      instantScrim ? const _InstantCurve() : const _ScrimFadeCurve();

  @override
  Widget buildModalBarrier() {
    final barrier = super.buildModalBarrier();
    if (barrierBlur <= 0) return barrier;
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: barrierBlur, sigmaY: barrierBlur),
      child: barrier,
    );
  }
}

/// 除端点外恒为 1 —— `Curve.transform` 对 t == 0 / t == 1 直接返回 t，
/// 于是遮罩只在弹出前的第 0 帧透明（一帧 ≈ 16ms），此后不再随面板淡入。
class _InstantCurve extends Curve {
  const _InstantCurve();

  @override
  double transformInternal(double t) => 1;
}

/// 面板进场 420ms，遮罩在 0.57 处（≈240ms）淡完（原型 `.scrim` 的 `.24s`）。
class _ScrimFadeCurve extends Curve {
  const _ScrimFadeCurve();

  @override
  double transformInternal(double t) =>
      Curves.easeOut.transform((t / 0.57).clamp(0.0, 1.0));
}
