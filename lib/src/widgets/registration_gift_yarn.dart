import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'dart:async';
import 'furball_icon.dart';

class RegistrationGiftYarn extends StatefulWidget {
  const RegistrationGiftYarn({super.key});

  @override
  State<RegistrationGiftYarn> createState() => _RegistrationGiftYarnState();
}

class _RegistrationGiftYarnState extends State<RegistrationGiftYarn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  bool? _motionDisabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (_motionDisabled == disabled) return;
    _motionDisabled = disabled;
    if (disabled) {
      _controller
        ..stop()
        ..value = 0;
    } else {
      unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const yarn = SizedBox.square(
      key: ValueKey('registration-gift-yarn'),
      dimension: 66,
      child: FurballIcon(),
    );
    if (_motionDisabled ?? false) return yarn;

    return RepaintBoundary(
      child: AnimatedBuilder(
        key: const ValueKey('registration-gift-yarn-motion'),
        animation: _controller,
        child: yarn,
        builder: (context, child) {
          final firstHalf = _controller.value <= 0.5;
          final localProgress = firstHalf
              ? _controller.value * 2
              : (_controller.value - 0.5) * 2;
          final eased = Curves.easeInOut.transform(localProgress);
          final offsetY = firstHalf
              ? ui.lerpDouble(2, -5, eased)!
              : ui.lerpDouble(-5, 2, eased)!;
          final scale = firstHalf
              ? ui.lerpDouble(1, 1.025, eased)!
              : ui.lerpDouble(1.025, 1, eased)!;
          return Transform.translate(
            key: const ValueKey('registration-gift-yarn-translation'),
            offset: Offset(0, offsetY),
            child: Transform.scale(
              key: const ValueKey('registration-gift-yarn-scale'),
              scale: scale,
              child: child,
            ),
          );
        },
      ),
    );
  }
}
