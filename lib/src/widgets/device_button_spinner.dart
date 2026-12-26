import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'dart:async';

class DeviceButtonSpinner extends StatefulWidget {
  const DeviceButtonSpinner({super.key});

  @override
  State<DeviceButtonSpinner> createState() => _DeviceButtonSpinnerState();
}

class _DeviceButtonSpinnerState extends State<DeviceButtonSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller
        ..stop()
        ..value = 0;
    } else if (!_controller.isAnimating) {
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
    return RepaintBoundary(
      child: RotationTransition(
        turns: _controller,
        child: const SizedBox.square(
          dimension: 15,
          child: CustomPaint(painter: DeviceButtonSpinnerPainter()),
        ),
      ),
    );
  }
}

class DeviceButtonSpinnerPainter extends CustomPainter {
  const DeviceButtonSpinnerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = size.shortestSide / 2 - 1;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0x75FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 1.35,
      false,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
