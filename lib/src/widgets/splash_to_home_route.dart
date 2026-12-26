import 'package:flutter/material.dart';

class SplashToHomeRoute extends PageRouteBuilder<void> {
  SplashToHomeRoute({required Widget page, required bool animate})
    : super(
        transitionDuration: animate
            ? const Duration(milliseconds: 720)
            : Duration.zero,
        reverseTransitionDuration: animate
            ? const Duration(milliseconds: 420)
            : Duration.zero,
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: _buildTransition,
        opaque: true,
      );

  static Widget _buildTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // 转场只用到屏幕高度：按 size 单个 aspect 订阅，键盘弹出/安全区变化等
    // 无关的 MediaQuery 变化不再触发转场重建（取值与 MediaQuery.of().size.height 一致）。
    final height = MediaQuery.sizeOf(context).height;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, child) {
            final fade = _window(
              animation.value,
              start: 0.08,
              end: 0.56,
              curve: Curves.easeOutCubic,
            );
            final scale =
                1 -
                (0.035 *
                    (1 -
                        _window(
                          animation.value,
                          start: 0,
                          end: 0.76,
                          curve: Curves.easeOutCubic,
                        )));
            final upward =
                1 -
                _window(
                  animation.value,
                  start: 0,
                  end: 0.72,
                  curve: Curves.easeOutCubic,
                );
            return Opacity(
              opacity: fade,
              child: Transform.translate(
                offset: Offset(0, upward * height * 0.024),
                child: Transform.scale(scale: scale, child: child),
              ),
            );
          },
        ),
      ],
    );
  }

  static double _window(
    double value, {
    required double start,
    required double end,
    required Curve curve,
  }) {
    final progress = ((value - start) / (end - start)).clamp(0.0, 1.0);
    return curve.transform(progress).clamp(0.0, 1.0);
  }
}
