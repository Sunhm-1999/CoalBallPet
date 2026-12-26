import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'furball_icon.dart';

class RegistrationYarnFlight extends StatelessWidget {
  const RegistrationYarnFlight({required this.safeTop, super.key});

  final double safeTop;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final start = Offset(140, constraints.maxHeight / 2 - 137);
            final end = Offset(constraints.maxWidth - 72, safeTop + 29);
            final control = Offset(
              (start.dx + end.dx) / 2,
              math.min(start.dy, end.dy) - 76,
            );
            return TweenAnimationBuilder<double>(
              key: const ValueKey('registration-yarn-flight'),
              tween: Tween(begin: 0, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 560),
              curve: const Cubic(0.22, 0.78, 0.2, 1),
              builder: (context, value, child) {
                final inverse = 1 - value;
                final position = Offset(
                  inverse * inverse * start.dx +
                      2 * inverse * value * control.dx +
                      value * value * end.dx,
                  inverse * inverse * start.dy +
                      2 * inverse * value * control.dy +
                      value * value * end.dy,
                );
                final opacity = value < 0.12
                    ? value / 0.12
                    : ((1 - value) / 0.14).clamp(0.0, 1.0);
                return Align(
                  alignment: Alignment.topLeft,
                  child: Transform.translate(
                    offset: Offset(position.dx - 36, position.dy - 36),
                    child: Opacity(
                      opacity: opacity,
                      child: Transform.scale(
                        scale: ui.lerpDouble(0.84, 0.14, value)!,
                        child: child,
                      ),
                    ),
                  ),
                );
              },
              child: const SizedBox.square(
                dimension: 72,
                child: RegistrationYarnCluster(),
              ),
            );
          },
        ),
      ),
    );
  }
}

class RegistrationYarnCluster extends StatelessWidget {
  const RegistrationYarnCluster({super.key});

  @override
  Widget build(BuildContext context) {
    const offsets = <Offset>[
      Offset(24, 24),
      Offset(7, 14),
      Offset(40, 12),
      Offset(0, 31),
      Offset(48, 29),
      Offset(13, 45),
      Offset(37, 46),
      Offset(23, 2),
      Offset(25, 29),
    ];
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var index = 0; index < offsets.length; index++)
          Positioned(
            left: offsets[index].dx,
            top: offsets[index].dy,
            child: SizedBox.square(
              dimension: index == 0 ? 26 : 22,
              child: const FurballIcon(),
            ),
          ),
      ],
    );
  }
}
