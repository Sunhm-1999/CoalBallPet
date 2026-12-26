import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 添加宠物庆祝页的一次性彩屑。
///
/// 粒子只从顶部落一轮（[PetMotion.petCreationConfetti]），不会无限循环；系统开启
/// 「减弱动效」时整层不渲染，留给文案与动态形象兜底。纯装饰，不进入无障碍语义。
class PetCelebrationConfetti extends StatefulWidget {
  const PetCelebrationConfetti({this.particleCount = 38, super.key});

  final int particleCount;

  @override
  State<PetCelebrationConfetti> createState() => _PetCelebrationConfettiState();
}

class _PetCelebrationConfettiState extends State<PetCelebrationConfetti>
    with SingleTickerProviderStateMixin {
  static const List<Color> _palette = <Color>[
    PetColors.coral,
    PetColors.referenceGradientStart,
    PetColors.referenceGradientEnd,
    PetColors.coralDeep,
    PetColors.sky,
  ];

  late final AnimationController _controller;
  late final List<_ConfettiParticle> _particles;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: PetMotion.petCreationConfetti,
    );
    _particles = _buildParticles();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      return;
    }
    if (!_controller.isAnimating && _controller.value < 1) {
      _controller.forward();
    }
  }

  List<_ConfettiParticle> _buildParticles() {
    final random = math.Random(20261226);
    return List<_ConfettiParticle>.generate(widget.particleCount, (index) {
      final width = 5.0 + random.nextDouble() * 5;
      final duration = 0.5 + random.nextDouble() * 0.35;
      return _ConfettiParticle(
        x: random.nextDouble(),
        start: random.nextDouble() * (1 - duration),
        duration: duration,
        width: width,
        height: width * (0.55 + random.nextDouble() * 0.9),
        color: _palette[index % _palette.length],
        angle: random.nextDouble() * math.pi,
        spin: (random.nextDouble() - 0.5) * 1.8,
        swayPhase: random.nextDouble() * math.pi * 2,
        swayCycles: 0.8 + random.nextDouble() * 1.0,
        isCircle: random.nextDouble() < 0.28,
      );
    }, growable: false);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return CustomPaint(
                painter: _ConfettiPainter(
                  particles: _particles,
                  progress: _controller.value,
                ),
                size: Size.infinite,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ConfettiParticle {
  const _ConfettiParticle({
    required this.x,
    required this.start,
    required this.duration,
    required this.width,
    required this.height,
    required this.color,
    required this.angle,
    required this.spin,
    required this.swayPhase,
    required this.swayCycles,
    required this.isCircle,
  });

  final double x;
  final double start;
  final double duration;
  final double width;
  final double height;
  final Color color;
  final double angle;
  final double spin;
  final double swayPhase;
  final double swayCycles;
  final bool isCircle;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({required this.particles, required this.progress});

  final List<_ConfettiParticle> particles;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final particle in particles) {
      final raw = (progress - particle.start) / particle.duration;
      if (raw <= 0 || raw >= 1) continue;
      final t = raw.clamp(0.0, 1.0).toDouble();
      final y = -20 + t * (size.height + 40);
      final x =
          particle.x * size.width +
          math.sin(t * math.pi * 2 * particle.swayCycles + particle.swayPhase) *
              PetSpacing.s4;
      final fadeIn = (t / 0.12).clamp(0.0, 1.0).toDouble();
      final fadeOut = ((1 - t) / 0.18).clamp(0.0, 1.0).toDouble();
      final fade = math.min(fadeIn, fadeOut);
      paint.color = particle.color.withValues(alpha: 0.9 * fade);
      final flip =
          0.35 + 0.65 * math.cos(t * math.pi * 4 + particle.swayPhase).abs();
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(particle.angle + t * math.pi * 2 * particle.spin);
      if (particle.isCircle) {
        canvas.drawCircle(Offset.zero, particle.width / 2, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: particle.width,
              height: particle.height * flip,
            ),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.particles != particles;
  }
}
