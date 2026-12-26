import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'maoqiu_butler_orb.dart';

class DeviceConnectionMascotVisual extends StatefulWidget {
  const DeviceConnectionMascotVisual({super.key});

  @override
  State<DeviceConnectionMascotVisual> createState() =>
      _DeviceConnectionMascotVisualState();
}

class _DeviceConnectionMascotVisualState
    extends State<DeviceConnectionMascotVisual>
    with TickerProviderStateMixin {
  late final AnimationController _primaryPulse;
  late final AnimationController _secondaryPulse;
  Timer? _secondaryDelay;
  bool? _animationsDisabled;
  bool _secondaryPulseActive = false;

  @override
  void initState() {
    super.initState();
    _primaryPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    );
    _secondaryPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (_animationsDisabled == disabled) return;
    _animationsDisabled = disabled;
    _secondaryDelay?.cancel();
    if (disabled) {
      _primaryPulse
        ..stop()
        ..value = 0;
      _secondaryPulse
        ..stop()
        ..value = 0;
      _secondaryPulseActive = false;
      return;
    }
    unawaited(_primaryPulse.repeat());
    _secondaryPulse
      ..stop()
      ..value = 0;
    _secondaryPulseActive = false;
    _secondaryDelay = Timer(const Duration(milliseconds: 700), () {
      if (!mounted || (_animationsDisabled ?? false)) return;
      setState(() => _secondaryPulseActive = true);
      unawaited(_secondaryPulse.repeat());
    });
  }

  @override
  void dispose() {
    _secondaryDelay?.cancel();
    _primaryPulse.dispose();
    _secondaryPulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disabled = _animationsDisabled ?? false;
    return RepaintBoundary(
      child: SizedBox(
        width: 118,
        height: 118,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: Listenable.merge([_primaryPulse, _secondaryPulse]),
                builder: (context, child) => CustomPaint(
                  key: const ValueKey('new-user-device-connecting-rings'),
                  painter: _ConnectionPulsePainter(
                    primaryProgress: _primaryPulse.value,
                    secondaryProgress: _secondaryPulseActive
                        ? _secondaryPulse.value
                        : null,
                    reducedMotion: disabled,
                  ),
                ),
              ),
            ),
            const MaoqiuButlerOrb(
              size: 108,
              animationKeyPrefix: 'new-user-device-connecting-orb',
            ),
          ],
        ),
      ),
    );
  }
}

class _ConnectionPulsePainter extends CustomPainter {
  const _ConnectionPulsePainter({
    required this.primaryProgress,
    required this.secondaryProgress,
    required this.reducedMotion,
  });

  final double primaryProgress;
  final double? secondaryProgress;
  final bool reducedMotion;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    if (reducedMotion) {
      final paint = Paint()
        ..color = const Color(0x4D4397F7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawCircle(center, 74, paint);
      canvas.drawCircle(center, 89, paint);
      return;
    }

    _drawPulse(canvas, center, 74, primaryProgress);
    final secondary = secondaryProgress;
    if (secondary != null) {
      _drawPulse(canvas, center, 89, secondary);
    }
  }

  void _drawPulse(
    Canvas canvas,
    Offset center,
    double baseRadius,
    double progress,
  ) {
    final eased = Curves.easeOut.transform(progress.clamp(0.0, 1.0));
    final scale = ui.lerpDouble(0.7, 1.2, eased)!;
    final opacity = ui.lerpDouble(0.55, 0, eased)!;
    canvas.drawCircle(
      center,
      baseRadius * scale,
      Paint()
        ..color = const Color(0xFF4397F7).withValues(alpha: 0.3 * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * scale,
    );
  }

  @override
  bool shouldRepaint(covariant _ConnectionPulsePainter oldDelegate) =>
      oldDelegate.primaryProgress != primaryProgress ||
      oldDelegate.secondaryProgress != secondaryProgress ||
      oldDelegate.reducedMotion != reducedMotion;
}
