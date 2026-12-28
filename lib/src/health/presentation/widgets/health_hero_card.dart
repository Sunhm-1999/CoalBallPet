import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../theme/health_dashboard_tokens.dart';
import '../../../theme/pet_tokens.dart';
import '../../../theme/pet_typography.dart';
import '../../domain/health_goals.dart';
import '../../domain/health_models.dart';
import '../health_messages.dart';
import 'health_common.dart';

/// 健康概览主卡。
///
/// 折叠态是一条紧凑摘要；展开后在同一位置呈现花瓣 / 三环两个“镜头”。
/// 花瓣镜头延续视频的“中心主值 + 两侧入口”，三环显示今日实际值 / 目标值。
final class HealthHeroCard extends StatelessWidget {
  const HealthHeroCard({
    required this.overview,
    required this.goals,
    required this.expanded,
    required this.lens,
    required this.messages,
    required this.onExpand,
    required this.onCollapse,
    required this.onLensChanged,
    required this.onEditGoals,
    required this.onOpenDomain,
    super.key,
  });

  final HealthOverview overview;
  final HealthGoals goals;
  final bool expanded;
  final HealthHeroLens lens;
  final HealthMessages messages;
  final VoidCallback onExpand;
  final VoidCallback onCollapse;
  final ValueChanged<HealthHeroLens> onLensChanged;
  final VoidCallback onEditGoals;
  final ValueChanged<HealthDomain> onOpenDomain;

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final duration = disableMotion ? Duration.zero : PetMotion.slow;

    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) =>
            FadeTransition(opacity: animation, child: child),
        child: expanded
            ? _ExpandedHero(
                key: const ValueKey<String>('health-hero-expanded'),
                overview: overview,
                goals: goals,
                lens: lens,
                messages: messages,
                onCollapse: onCollapse,
                onLensChanged: onLensChanged,
                onEditGoals: onEditGoals,
                onOpenDomain: onOpenDomain,
              )
            : _CollapsedHero(
                key: const ValueKey<String>('health-hero-collapsed'),
                metrics: overview.today,
                messages: messages,
                onExpand: onExpand,
              ),
      ),
    );
  }
}

final class _CollapsedHero extends StatelessWidget {
  const _CollapsedHero({
    required this.metrics,
    required this.messages,
    required this.onExpand,
    super.key,
  });

  final HealthTodayMetrics metrics;
  final HealthMessages messages;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(HealthDashboardSpacing.heroRadius),
        boxShadow: HealthDashboardColors.homeCardShadowSoft,
      ),
      child: Material(
        color: HealthDashboardColors.surface,
        borderRadius: BorderRadius.circular(HealthDashboardSpacing.heroRadius),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          button: true,
          excludeSemantics: true,
          label:
              '${messages.expand}，${messages.activeMinutes} ${messages.formatDuration(metrics.activeMinutes)}，'
              '${messages.foodIntake} ${messages.formatFood(metrics.foodGrams)}${messages.gramUnit}，'
              '${messages.waterIntake} ${metrics.waterMl}${messages.milliliterUnit}',
          child: InkWell(
            onTap: onExpand,
            child: Container(
              constraints: const BoxConstraints(
                minHeight: HealthDashboardSpacing.heroCollapsedHeight,
              ),
              padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(
                  HealthDashboardSpacing.heroRadius,
                ),
                border: Border.all(
                  color: HealthDashboardColors.border.withValues(alpha: 0.72),
                ),
              ),
              child: Row(
                children: <Widget>[
                  const _MiniFlower(size: 38),
                  const SizedBox(width: 9),
                  Expanded(
                    child: _CompactMetrics(
                      metrics: metrics,
                      messages: messages,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const SizedBox(
                    width: 38,
                    height: 38,
                    child: Icon(
                      LucideIcons.scan,
                      size: 20,
                      color: PetColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _CompactMetrics extends StatelessWidget {
  const _CompactMetrics({required this.metrics, required this.messages});

  final HealthTodayMetrics metrics;
  final HealthMessages messages;

  @override
  Widget build(BuildContext context) {
    final labelStyle = PetTypography.caption.copyWith(
      color: PetColors.textSecondary,
      height: PetTextHeight.single,
    );
    final sideStyle = PetTypography.bodyLarge.copyWith(
      fontWeight: PetTextWeight.heavy,
      height: PetTextHeight.fixed,
    );
    return Row(
      children: <Widget>[
        Expanded(
          flex: 10,
          child: _CompactMetric(
            label: messages.activeMinutes,
            labelStyle: labelStyle,
            child: HealthUnitValue(
              value: messages.formatDuration(metrics.activeMinutes),
              unit: '',
              valueStyle: sideStyle,
            ),
          ),
        ),
        Expanded(
          flex: 12,
          child: _CompactMetric(
            label: messages.foodIntake,
            labelStyle: labelStyle,
            child: HealthUnitValue(
              value: messages.formatFood(metrics.foodGrams),
              unit: messages.gramUnit,
              valueStyle: PetTypography.number,
            ),
          ),
        ),
        Expanded(
          flex: 10,
          child: _CompactMetric(
            label: messages.waterIntake,
            labelStyle: labelStyle,
            child: HealthUnitValue(
              value: '${metrics.waterMl}',
              unit: messages.milliliterUnit,
              valueStyle: sideStyle,
            ),
          ),
        ),
      ],
    );
  }
}

final class _CompactMetric extends StatelessWidget {
  const _CompactMetric({
    required this.label,
    required this.labelStyle,
    required this.child,
  });

  final String label;
  final TextStyle labelStyle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: labelStyle,
        ),
        const SizedBox(height: 4),
        child,
      ],
    );
  }
}

final class _ExpandedHero extends StatelessWidget {
  const _ExpandedHero({
    required this.overview,
    required this.goals,
    required this.lens,
    required this.messages,
    required this.onCollapse,
    required this.onLensChanged,
    required this.onEditGoals,
    required this.onOpenDomain,
    super.key,
  });

  final HealthOverview overview;
  final HealthGoals goals;
  final HealthHeroLens lens;
  final HealthMessages messages;
  final VoidCallback onCollapse;
  final ValueChanged<HealthHeroLens> onLensChanged;
  final VoidCallback onEditGoals;
  final ValueChanged<HealthDomain> onOpenDomain;

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final switchDuration = disableMotion ? Duration.zero : PetMotion.normal;
    final sceneHeight = MediaQuery.sizeOf(context).width < 360 ? 174.0 : 190.0;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(HealthDashboardSpacing.heroRadius),
        border: Border.all(
          color: HealthDashboardColors.surface.withValues(alpha: 0.7),
        ),
      ),
      child: Material(
        color: HealthDashboardColors.heroSurface,
        borderRadius: BorderRadius.circular(HealthDashboardSpacing.heroRadius),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Align(
                alignment: Alignment.centerLeft,
                child: HealthSoftIconButton(
                  icon: LucideIcons.chevronUp,
                  semanticsLabel: messages.collapse,
                  onPressed: onCollapse,
                  iconColor: PetColors.textSecondary,
                ),
              ),
              SizedBox(
                height: sceneHeight,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final widthLimit = constraints.maxWidth < 400
                        ? 170.0
                        : 210.0;
                    final visualWidth = math.min(
                      widthLimit,
                      math.max(132.0, constraints.maxWidth - 100.0),
                    );
                    return Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        SizedBox(
                          width: visualWidth,
                          child: AnimatedSwitcher(
                            duration: switchDuration,
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, animation) {
                              final scale = Tween<double>(
                                begin: 0.96,
                                end: 1,
                              ).animate(animation);
                              return FadeTransition(
                                opacity: animation,
                                child: ScaleTransition(
                                  scale: scale,
                                  child: child,
                                ),
                              );
                            },
                            child: lens == HealthHeroLens.petals
                                ? _PetalScene(
                                    key: const ValueKey<String>(
                                      'health-petal-scene',
                                    ),
                                    messages: messages,
                                  )
                                : _RingsScene(
                                    key: const ValueKey<String>(
                                      'health-ring-scene',
                                    ),
                                    metrics: overview.today,
                                    goals: goals,
                                    messages: messages,
                                    animate: !disableMotion,
                                  ),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          top: 10,
                          child: _HeroControls(
                            lens: lens,
                            messages: messages,
                            onLensChanged: onLensChanged,
                            onEditGoals: onEditGoals,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 2),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 84),
                child: AnimatedSwitcher(
                  duration: switchDuration,
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.06),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: lens == HealthHeroLens.petals
                      ? _PetalLegend(
                          key: const ValueKey<String>('health-petal-legend'),
                          metrics: overview.today,
                          messages: messages,
                          onOpenDomain: onOpenDomain,
                        )
                      : _RingLegend(
                          key: const ValueKey<String>('health-ring-legend'),
                          metrics: overview.today,
                          goals: goals,
                          messages: messages,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _HeroControls extends StatelessWidget {
  const _HeroControls({
    required this.lens,
    required this.messages,
    required this.onLensChanged,
    required this.onEditGoals,
  });

  final HealthHeroLens lens;
  final HealthMessages messages;
  final ValueChanged<HealthHeroLens> onLensChanged;
  final VoidCallback onEditGoals;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : PetMotion.normal;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        HealthSoftIconButton(
          icon: LucideIcons.target,
          semanticsLabel: messages.setGoals,
          onPressed: onEditGoals,
        ),
        const SizedBox(height: 8),
        Container(
          width: 50,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: HealthDashboardColors.surface.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(
              HealthDashboardSpacing.radiusFull,
            ),
            border: Border.all(
              color: HealthDashboardColors.border.withValues(alpha: 0.48),
            ),
          ),
          child: Stack(
            alignment: Alignment.topCenter,
            children: <Widget>[
              AnimatedAlign(
                duration: duration,
                curve: Curves.easeOutCubic,
                alignment: lens == HealthHeroLens.rings
                    ? Alignment.topCenter
                    : Alignment.bottomCenter,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: HealthDashboardColors.surface,
                    shape: BoxShape.circle,
                    boxShadow: HealthDashboardColors.homeCardShadowSoft,
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _LensButton(
                    icon: LucideIcons.activity,
                    label: messages.ringsLens,
                    selected: lens == HealthHeroLens.rings,
                    onTap: () => onLensChanged(HealthHeroLens.rings),
                  ),
                  const SizedBox(height: 8),
                  _LensButton(
                    icon: LucideIcons.flower2,
                    label: messages.flowerLens,
                    selected: lens == HealthHeroLens.petals,
                    onTap: () => onLensChanged(HealthHeroLens.petals),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

final class _LensButton extends StatelessWidget {
  const _LensButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Material(
          color: PetColors.surface.withValues(alpha: 0),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: Icon(
              icon,
              size: 18,
              color: selected ? PetColors.text : PetColors.textTertiary,
            ),
          ),
        ),
      ),
    );
  }
}

final class _PetalScene extends StatelessWidget {
  const _PetalScene({required this.messages, super.key});

  final HealthMessages messages;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final width = math.min(
          constraints.maxWidth,
          math.min(250.0, height * 1.28),
        );
        return SizedBox(
          width: width,
          height: height,
          child: Semantics(
            image: true,
            label: messages.flowerLens,
            child: ExcludeSemantics(
              child: CustomPaint(
                painter: _PetalPainter(
                  feedIcon: LucideIcons.utensils,
                  waterIcon: LucideIcons.droplet,
                  sleepIcon: LucideIcons.moonStar,
                  semanticsLabel: messages.flowerLens,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

final class _PetalPainter extends CustomPainter {
  const _PetalPainter({
    required this.feedIcon,
    required this.waterIcon,
    required this.sleepIcon,
    required this.semanticsLabel,
  });

  final IconData feedIcon;
  final IconData waterIcon;
  final IconData sleepIcon;
  final String semanticsLabel;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.63);
    final radius = math.min(size.width * 0.21, size.height * 0.245);
    final topCenter = center + Offset(0, -radius * 1.5);
    final leftCenter = center + Offset(-radius * 1.28, radius * 0.42);
    final rightCenter = center + Offset(radius * 1.28, radius * 0.42);

    final shaderRect = Rect.fromCircle(center: center, radius: radius * 3.4);
    final leftPaint = _petalPaint(
      HealthDashboardColors.water,
      shaderRect,
      strong: false,
    );
    final rightPaint = _petalPaint(
      HealthDashboardColors.sleep,
      shaderRect,
      strong: false,
    );
    final topPaint = _petalPaint(
      HealthDashboardColors.feeding,
      shaderRect,
      strong: true,
    );

    canvas.drawPath(_petalPath(center, leftCenter, radius), leftPaint);
    canvas.drawPath(_petalPath(center, rightCenter, radius), rightPaint);
    canvas.drawPath(_petalPath(center, topCenter, radius), topPaint);

    canvas.drawCircle(
      center,
      radius * 0.12,
      Paint()..color = PetColors.onCoral.withValues(alpha: 0.65),
    );
    _paintIcon(
      canvas,
      waterIcon,
      center + Offset(-radius * 0.26, radius * 0.1),
      17,
      PetColors.onCoral,
    );
    _paintIcon(
      canvas,
      sleepIcon,
      center + Offset(radius * 0.26, radius * 0.1),
      17,
      PetColors.onCoral,
    );
    _paintIcon(
      canvas,
      feedIcon,
      center + Offset(0, -radius * 0.35),
      18,
      PetColors.onCoral,
    );
  }

  Paint _petalPaint(Color color, Rect shaderRect, {required bool strong}) {
    return Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          color.withValues(alpha: strong ? 0.98 : 0.75),
          color.withValues(alpha: strong ? 0.84 : 0.48),
        ],
        stops: const <double>[0.25, 1],
      ).createShader(shaderRect);
  }

  Path _petalPath(Offset tip, Offset outerCenter, double radius) {
    final distance = (tip - outerCenter).distance;
    final baseAngle = math.atan2(
      tip.dy - outerCenter.dy,
      tip.dx - outerCenter.dx,
    );
    final tangentAngle = math.acos((radius / distance).clamp(-1.0, 1.0));
    final a1 = baseAngle + tangentAngle;
    final t1 = outerCenter + Offset(math.cos(a1), math.sin(a1)) * radius;
    final rect = Rect.fromCircle(center: outerCenter, radius: radius);
    return Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(t1.dx, t1.dy)
      ..arcTo(rect, a1, math.pi * 2 - tangentAngle * 2, false)
      ..close();
  }

  @override
  bool shouldRepaint(covariant _PetalPainter oldDelegate) {
    return oldDelegate.feedIcon != feedIcon ||
        oldDelegate.waterIcon != waterIcon ||
        oldDelegate.sleepIcon != sleepIcon ||
        oldDelegate.semanticsLabel != semanticsLabel;
  }
}

final class _RingsScene extends StatelessWidget {
  const _RingsScene({
    required this.metrics,
    required this.goals,
    required this.messages,
    required this.animate,
    super.key,
  });

  final HealthTodayMetrics metrics;
  final HealthGoals goals;
  final HealthMessages messages;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final progress = TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: animate ? PetMotion.feedback : Duration.zero,
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => CustomPaint(
        painter: _RingsPainter(
          steps: metrics.steps,
          distanceKm: metrics.distanceKm,
          activeMinutes: metrics.activeMinutes,
          stepsGoal: goals.steps,
          distanceGoal: goals.distanceKm,
          activeMinutesGoal: goals.activeMinutes,
          reveal: value,
          semanticsLabel: messages.ringsLens,
        ),
        child: child,
      ),
      child: const SizedBox.expand(),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(constraints.maxWidth, constraints.maxHeight + 24);
        return Center(
          child: Semantics(
            image: true,
            label: messages.ringsLens,
            child: SizedBox(
              width: side,
              height: constraints.maxHeight,
              child: progress,
            ),
          ),
        );
      },
    );
  }
}

final class _RingsPainter extends CustomPainter {
  const _RingsPainter({
    required this.steps,
    required this.distanceKm,
    required this.activeMinutes,
    required this.stepsGoal,
    required this.distanceGoal,
    required this.activeMinutesGoal,
    required this.reveal,
    required this.semanticsLabel,
  });

  final int steps;
  final double distanceKm;
  final int activeMinutes;
  final int stepsGoal;
  final double distanceGoal;
  final int activeMinutesGoal;
  final double reveal;
  final String semanticsLabel;

  static const double _startAngle = math.pi * 0.78;
  static const double _sweepAngle = math.pi * 1.56;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.54);
    final outerRadius = math.min(size.width * 0.34, size.height * 0.39);
    const stroke = 11.0;
    const ringStep = 11.0 * 1.58;
    final rings = <_RingPaintData>[
      _RingPaintData(
        radius: outerRadius,
        color: HealthDashboardColors.move,
        progress: _ratio(steps, stepsGoal),
        icon: LucideIcons.footprints,
      ),
      _RingPaintData(
        radius: outerRadius - ringStep,
        color: HealthDashboardColors.distance,
        progress: _ratio(distanceKm, distanceGoal),
        icon: LucideIcons.route,
      ),
      _RingPaintData(
        radius: outerRadius - ringStep * 2,
        color: HealthDashboardColors.activeMinutes,
        progress: _ratio(activeMinutes, activeMinutesGoal),
        icon: LucideIcons.activity,
      ),
    ];

    final rects = <Rect>[];
    for (final ring in rings) {
      final rect = Rect.fromCircle(center: center, radius: ring.radius);
      rects.add(rect);
      canvas.drawArc(
        rect,
        _startAngle,
        _sweepAngle,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = ring.color.withValues(alpha: 0.16),
      );
    }

    for (var i = 0; i < rings.length; i++) {
      final ring = rings[i];
      final visibleProgress = (ring.progress * reveal).clamp(0.0, 1.0);
      canvas.drawArc(
        rects[i],
        _startAngle,
        _sweepAngle * visibleProgress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = ring.color,
      );
    }

    for (var i = 0; i < rings.length; i++) {
      final ring = rings[i];
      final visibleProgress = (ring.progress * reveal).clamp(0.0, 1.0);
      final angle = _startAngle + _sweepAngle * visibleProgress;
      final markerCenter =
          center + Offset(math.cos(angle), math.sin(angle)) * ring.radius;
      final markerRadius = i == 0 ? stroke * 0.88 : stroke * 0.76;
      canvas.drawCircle(
        markerCenter,
        markerRadius,
        Paint()..color = ring.color,
      );
      _paintIcon(
        canvas,
        ring.icon,
        markerCenter,
        i == 0 ? 15 : 13,
        PetColors.onCoral,
      );
    }
  }

  double _ratio(num value, num goal) {
    if (goal <= 0) return 0;
    return (value / goal).clamp(0.0, 1.0).toDouble();
  }

  @override
  bool shouldRepaint(covariant _RingsPainter oldDelegate) {
    return oldDelegate.steps != steps ||
        oldDelegate.distanceKm != distanceKm ||
        oldDelegate.activeMinutes != activeMinutes ||
        oldDelegate.stepsGoal != stepsGoal ||
        oldDelegate.distanceGoal != distanceGoal ||
        oldDelegate.activeMinutesGoal != activeMinutesGoal ||
        oldDelegate.reveal != reveal ||
        oldDelegate.semanticsLabel != semanticsLabel;
  }
}

final class _RingPaintData {
  const _RingPaintData({
    required this.radius,
    required this.color,
    required this.progress,
    required this.icon,
  });

  final double radius;
  final Color color;
  final double progress;
  final IconData icon;
}

final class _PetalLegend extends StatelessWidget {
  const _PetalLegend({
    required this.metrics,
    required this.messages,
    required this.onOpenDomain,
    super.key,
  });

  final HealthTodayMetrics metrics;
  final HealthMessages messages;
  final ValueChanged<HealthDomain> onOpenDomain;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          flex: 10,
          child: _PetalLegendColumn(
            label: messages.waterIntake,
            color: HealthDashboardColors.water,
            action: messages.view,
            actionLabel: messages.view,
            onAction: () => onOpenDomain(HealthDomain.feeding),
          ),
        ),
        Expanded(
          flex: 12,
          child: _PetalLegendColumn(
            label: messages.foodIntake,
            color: HealthDashboardColors.feeding,
            value: HealthUnitValue(
              value: messages.formatFood(metrics.foodGrams),
              unit: messages.gramUnit,
              valueStyle: PetTypography.numberLarge,
            ),
          ),
        ),
        Expanded(
          flex: 10,
          child: _PetalLegendColumn(
            label: messages.sleep,
            color: HealthDashboardColors.sleep,
            action: messages.view,
            actionLabel: messages.view,
            onAction: () => onOpenDomain(HealthDomain.sleep),
          ),
        ),
      ],
    );
  }
}

final class _PetalLegendColumn extends StatelessWidget {
  const _PetalLegendColumn({
    required this.label,
    required this.color,
    this.value,
    this.action,
    this.actionLabel,
    this.onAction,
  });

  final String label;
  final Color color;
  final Widget? value;
  final String? action;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: PetTypography.caption,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        if (value != null)
          value!
        else if (action != null)
          Semantics(
            button: true,
            excludeSemantics: true,
            label: '$label $actionLabel',
            child: Material(
              color: PetColors.surface.withValues(alpha: 0),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onAction,
                child: SizedBox(
                  height: 44,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(action!, style: PetTypography.caption),
                      const SizedBox(width: 2),
                      const Icon(
                        LucideIcons.chevronRight,
                        size: 14,
                        color: PetColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

final class _RingLegend extends StatelessWidget {
  const _RingLegend({
    required this.metrics,
    required this.goals,
    required this.messages,
    super.key,
  });

  final HealthTodayMetrics metrics;
  final HealthGoals goals;
  final HealthMessages messages;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: _RingLegendColumn(
            label: messages.steps,
            color: HealthDashboardColors.move,
            value: messages.formatInt(metrics.steps),
            target: '/ ${messages.formatInt(goals.steps)} ${messages.stepUnit}',
          ),
        ),
        Expanded(
          child: _RingLegendColumn(
            label: messages.distance,
            color: HealthDashboardColors.distance,
            value: messages.formatDistance(metrics.distanceKm),
            target:
                '/ ${messages.formatDistance(goals.distanceKm)} ${messages.kmUnit}',
          ),
        ),
        Expanded(
          child: _RingLegendColumn(
            label: messages.activeMinutes,
            color: HealthDashboardColors.activeMinutes,
            value: '${metrics.activeMinutes}',
            target: '/ ${goals.activeMinutes} ${messages.shortMinuteUnit}',
          ),
        ),
      ],
    );
  }
}

final class _RingLegendColumn extends StatelessWidget {
  const _RingLegendColumn({
    required this.label,
    required this.color,
    required this.value,
    required this.target,
  });

  final String label;
  final Color color;
  final String value;
  final String target;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: PetTypography.caption,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        HealthUnitValue(
          value: value,
          unit: '',
          valueStyle: PetTypography.number,
          alignment: Alignment.center,
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.center,
          child: Text(target, style: PetTypography.caption),
        ),
      ],
    );
  }
}

final class _MiniFlower extends StatelessWidget {
  const _MiniFlower({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final petal = size * 0.47;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            left: size * 0.27,
            top: 0,
            child: _PetalCircle(
              size: petal,
              color: HealthDashboardColors.feeding,
              strong: true,
            ),
          ),
          Positioned(
            left: 0,
            bottom: size * 0.03,
            child: _PetalCircle(
              size: petal * 0.94,
              color: HealthDashboardColors.water,
              strong: false,
            ),
          ),
          Positioned(
            right: 0,
            bottom: size * 0.03,
            child: _PetalCircle(
              size: petal * 0.94,
              color: HealthDashboardColors.sleep,
              strong: false,
            ),
          ),
        ],
      ),
    );
  }
}

final class _PetalCircle extends StatelessWidget {
  const _PetalCircle({
    required this.size,
    required this.color,
    required this.strong,
  });

  final double size;
  final Color color;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: strong ? 0.92 : 0.5),
      ),
    );
  }
}

void _paintIcon(
  Canvas canvas,
  IconData icon,
  Offset center,
  double size,
  Color color,
) {
  final painter = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        fontSize: size,
        color: color,
        height: 1,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, center - Offset(painter.width / 2, painter.height / 2));
}
