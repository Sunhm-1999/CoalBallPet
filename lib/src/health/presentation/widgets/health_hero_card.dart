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
/// 默认呈现三环，可切换为花瓣镜头。两种镜头都直接绘制在页面背景上。
final class HealthHeroCard extends StatelessWidget {
  const HealthHeroCard({
    required this.overview,
    required this.goals,
    required this.dietGoals,
    required this.lens,
    required this.messages,
    required this.onLensChanged,
    required this.onEditGoals,
    required this.onOpenDomain,
    super.key,
  });

  final HealthOverview overview;
  final HealthGoals goals;
  final HealthDietGoals dietGoals;
  final HealthHeroLens lens;
  final HealthMessages messages;
  final ValueChanged<HealthHeroLens> onLensChanged;
  final VoidCallback onEditGoals;
  final ValueChanged<HealthDomain> onOpenDomain;

  @override
  Widget build(BuildContext context) {
    return _ExpandedHero(
      overview: overview,
      goals: goals,
      dietGoals: dietGoals,
      lens: lens,
      messages: messages,
      onLensChanged: onLensChanged,
      onEditGoals: onEditGoals,
      onOpenDomain: onOpenDomain,
    );
  }
}

final class _ExpandedHero extends StatelessWidget {
  const _ExpandedHero({
    required this.overview,
    required this.goals,
    required this.dietGoals,
    required this.lens,
    required this.messages,
    required this.onLensChanged,
    required this.onEditGoals,
    required this.onOpenDomain,
  });

  final HealthOverview overview;
  final HealthGoals goals;
  final HealthDietGoals dietGoals;
  final HealthHeroLens lens;
  final HealthMessages messages;
  final ValueChanged<HealthHeroLens> onLensChanged;
  final VoidCallback onEditGoals;
  final ValueChanged<HealthDomain> onOpenDomain;

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final legendDuration = disableMotion ? Duration.zero : PetMotion.normal;
    final controlDuration = disableMotion ? Duration.zero : PetMotion.normal;
    final sceneHeight = MediaQuery.sizeOf(context).width < 360 ? 174.0 : 190.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: sceneHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final widthLimit = constraints.maxWidth < 400 ? 170.0 : 210.0;
                final visualWidth = math.min(
                  widthLimit,
                  math.max(132.0, constraints.maxWidth - 100.0),
                );
                return Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    SizedBox(
                      width: visualWidth,
                      // 旧镜头直接撤下，新镜头各自负责入场：花瓣整组放大后补花心，
                      // 三环轨道立即出现、进度弧再从起点生长。共享淡入淡出会让两套
                      // 镜头叠影，也会把参考视频里最有辨识度的两步节奏抹平。
                      child: switch (lens) {
                        HealthHeroLens.petals => _PetalScene(
                          key: const ValueKey<String>('health-petal-scene'),
                          metrics: overview.today,
                          goals: dietGoals,
                          messages: messages,
                          animate: !disableMotion,
                        ),
                        HealthHeroLens.rings => _RingsScene(
                          key: const ValueKey<String>('health-ring-scene'),
                          metrics: overview.today,
                          goals: goals,
                          messages: messages,
                          animate: !disableMotion,
                        ),
                      },
                    ),
                    Positioned(
                      right: 0,
                      top: 10,
                      child: _HeroControls(
                        lens: lens,
                        messages: messages,
                        onLensChanged: onLensChanged,
                        onEditGoals: onEditGoals,
                        duration: controlDuration,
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
              duration: legendDuration,
              switchInCurve: HealthDashboardMotion.entryCurve,
              switchOutCurve: HealthDashboardMotion.exitCurve,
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
    );
  }
}

final class _HeroControls extends StatelessWidget {
  const _HeroControls({
    required this.lens,
    required this.messages,
    required this.onLensChanged,
    required this.onEditGoals,
    required this.duration,
  });

  final HealthHeroLens lens;
  final HealthMessages messages;
  final ValueChanged<HealthHeroLens> onLensChanged;
  final VoidCallback onEditGoals;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        HealthSoftIconButton(
          icon: lens == HealthHeroLens.petals
              ? LucideIcons.utensils
              : LucideIcons.target,
          semanticsLabel: lens == HealthHeroLens.petals
              ? messages.setDietGoals
              : messages.setGoals,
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
              size: PetIconSize.small,
              color: selected ? PetColors.text : PetColors.textTertiary,
            ),
          ),
        ),
      ),
    );
  }
}

final class _PetalScene extends StatefulWidget {
  const _PetalScene({
    required this.metrics,
    required this.goals,
    required this.messages,
    required this.animate,
    super.key,
  });

  final HealthTodayMetrics metrics;
  final HealthDietGoals goals;
  final HealthMessages messages;
  final bool animate;

  @override
  State<_PetalScene> createState() => _PetalSceneState();
}

final class _PetalSceneState extends State<_PetalScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _baseScale;
  late final Animation<double> _baseOpacity;
  late final Animation<double> _coreReveal;
  late final Animation<double> _iconReveal;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: HealthDashboardMotion.petalReveal,
    );
    final entryCurve = CurvedAnimation(
      parent: _controller,
      curve: HealthDashboardMotion.entryCurve,
    );
    _baseScale = Tween<double>(
      begin: HealthDashboardMotion.petalStartScale,
      end: 1,
    ).animate(entryCurve);
    _baseOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.55, curve: HealthDashboardMotion.entryCurve),
    );
    _coreReveal = CurvedAnimation(
      parent: _controller,
      curve: const Interval(
        HealthDashboardMotion.petalCoreStart,
        1,
        curve: HealthDashboardMotion.entryCurve,
      ),
    );
    _iconReveal = CurvedAnimation(
      parent: _controller,
      curve: const Interval(
        HealthDashboardMotion.petalIconStart,
        HealthDashboardMotion.petalIconEnd,
        curve: Curves.easeOut,
      ),
    );
    if (widget.animate) {
      _controller.forward();
    } else {
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant _PetalScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate && !widget.animate) {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final waterFill = _petalFillScale(
      widget.metrics.waterMl,
      widget.goals.waterMl,
    );
    final feedingFill = _petalFillScale(
      widget.metrics.foodGrams,
      widget.goals.foodGrams,
    );
    final sleepFill = _petalFillScale(
      widget.metrics.sleepMinutes,
      widget.goals.sleepHours * 60,
    );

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
            label: widget.messages.flowerLens,
            child: ExcludeSemantics(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  return CustomPaint(
                    painter: _PetalPainter(
                      feedIcon: LucideIcons.utensils,
                      waterIcon: LucideIcons.droplet,
                      sleepIcon: LucideIcons.moonStar,
                      semanticsLabel: widget.messages.flowerLens,
                      waterFill: waterFill,
                      feedingFill: feedingFill,
                      sleepFill: sleepFill,
                      baseReveal: _baseScale.value,
                      baseOpacity: _baseOpacity.value,
                      coreReveal: _coreReveal.value,
                      iconReveal: _iconReveal.value,
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 花瓣进度比例：今日数值 / 用户设置的目标，只决定加深花瓣的视觉大小，
/// 不参与任何状态判断。
double _petalFillScale(num value, num fullValue) {
  if (value <= 0 || fullValue <= 0) return 0;
  return (value / fullValue).clamp(0.0, 1.0).toDouble();
}

final class _PetalPainter extends CustomPainter {
  const _PetalPainter({
    required this.feedIcon,
    required this.waterIcon,
    required this.sleepIcon,
    required this.semanticsLabel,
    required this.waterFill,
    required this.feedingFill,
    required this.sleepFill,
    required this.baseReveal,
    required this.baseOpacity,
    required this.coreReveal,
    required this.iconReveal,
  });

  final IconData feedIcon;
  final IconData waterIcon;
  final IconData sleepIcon;
  final String semanticsLabel;
  final double waterFill;
  final double feedingFill;
  final double sleepFill;
  final double baseReveal;
  final double baseOpacity;
  final double coreReveal;
  final double iconReveal;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.63);
    final radius = math.min(size.width * 0.21, size.height * 0.245);
    final topCenter = center + Offset(0, -radius * 1.5);
    final leftCenter = center + Offset(-radius * 1.28, radius * 0.42);
    final rightCenter = center + Offset(radius * 1.28, radius * 0.42);

    final shaderRect = Rect.fromCircle(center: center, radius: radius * 3.4);
    final petals = <_PetalPaintData>[
      _PetalPaintData(
        baseColor: HealthDashboardColors.petalWaterBase,
        fillColor: HealthDashboardColors.petalWaterFill,
        outerCenter: leftCenter,
        fill: waterFill,
      ),
      _PetalPaintData(
        baseColor: HealthDashboardColors.petalSleepBase,
        fillColor: HealthDashboardColors.petalSleepFill,
        outerCenter: rightCenter,
        fill: sleepFill,
      ),
      _PetalPaintData(
        baseColor: HealthDashboardColors.petalFeedingBase,
        fillColor: HealthDashboardColors.petalFeedingFill,
        outerCenter: topCenter,
        fill: feedingFill,
      ),
    ];

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(baseReveal);
    canvas.translate(-center.dx, -center.dy);

    // 底层：三片连续的浅色花瓣，构成固定的整体轮廓。
    for (final petal in petals) {
      canvas.drawPath(
        _petalPath(center, petal.outerCenter, radius),
        _petalBasePaint(petal.baseColor, shaderRect, baseOpacity),
      );
    }

    // 加深层：围绕共同花心按数值比例缩放，浅色底从外圈露出来。
    for (final petal in petals) {
      final overlayScale =
          HealthDashboardMotion.petalOverlayMaxScale * petal.fill * coreReveal;
      if (overlayScale <= 0) continue;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(overlayScale);
      canvas.translate(-center.dx, -center.dy);
      canvas.drawPath(
        _petalPath(center, petal.outerCenter, radius),
        _petalOverlayPaint(
          petal.fillColor,
          shaderRect,
          baseOpacity * coreReveal,
        ),
      );
      canvas.restore();
    }

    if (iconReveal > 0) {
      canvas.drawCircle(
        center,
        radius * 0.12,
        Paint()..color = PetColors.onCoral.withValues(alpha: 0.65 * iconReveal),
      );
      _paintIcon(
        canvas,
        waterIcon,
        center + Offset(-radius * 0.26, radius * 0.1),
        17,
        PetColors.onCoral.withValues(alpha: iconReveal),
      );
      _paintIcon(
        canvas,
        sleepIcon,
        center + Offset(radius * 0.26, radius * 0.1),
        17,
        PetColors.onCoral.withValues(alpha: iconReveal),
      );
      _paintIcon(
        canvas,
        feedIcon,
        center + Offset(0, -radius * 0.35),
        18,
        PetColors.onCoral.withValues(alpha: iconReveal),
      );
    }

    canvas.restore();
  }

  Paint _petalBasePaint(Color color, Rect shaderRect, double opacity) {
    return Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          color.withValues(alpha: (0.98 * opacity).clamp(0.0, 1.0)),
          color.withValues(alpha: (0.86 * opacity).clamp(0.0, 1.0)),
        ],
        stops: const <double>[0.25, 1],
      ).createShader(shaderRect);
  }

  Paint _petalOverlayPaint(Color color, Rect shaderRect, double opacity) {
    return Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          color.withValues(alpha: (0.96 * opacity).clamp(0.0, 1.0)),
          color.withValues(alpha: (0.88 * opacity).clamp(0.0, 1.0)),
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
        oldDelegate.semanticsLabel != semanticsLabel ||
        oldDelegate.waterFill != waterFill ||
        oldDelegate.feedingFill != feedingFill ||
        oldDelegate.sleepFill != sleepFill ||
        oldDelegate.baseReveal != baseReveal ||
        oldDelegate.baseOpacity != baseOpacity ||
        oldDelegate.coreReveal != coreReveal ||
        oldDelegate.iconReveal != iconReveal;
  }
}

final class _PetalPaintData {
  const _PetalPaintData({
    required this.baseColor,
    required this.fillColor,
    required this.outerCenter,
    required this.fill,
  });

  final Color baseColor;
  final Color fillColor;
  final Offset outerCenter;
  final double fill;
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
      duration: animate ? HealthDashboardMotion.ringReveal : Duration.zero,
      curve: HealthDashboardMotion.entryCurve,
      builder: (context, value, child) => CustomPaint(
        painter: _RingsPainter(
          calories: metrics.calories,
          distanceKm: metrics.distanceKm,
          activeMinutes: metrics.activeMinutes,
          caloriesGoal: goals.calories,
          distanceGoal: goals.distanceKm,
          activeHoursGoal: goals.activeHours,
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
    required this.calories,
    required this.distanceKm,
    required this.activeMinutes,
    required this.caloriesGoal,
    required this.distanceGoal,
    required this.activeHoursGoal,
    required this.reveal,
    required this.semanticsLabel,
  });

  final double calories;
  final double distanceKm;
  final int activeMinutes;
  final int caloriesGoal;
  final double distanceGoal;
  final double activeHoursGoal;
  final double reveal;
  final String semanticsLabel;

  /// 缺口正对底部，以竖直中线左右对称；与参考图三环的开口一致。
  static const double _gapAngle = math.pi * 4 / 9;
  static const double _startAngle = math.pi / 2 + _gapAngle / 2;
  static const double _sweepAngle = math.pi * 2 - _gapAngle;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.54);
    final outerRadius = math.min(size.width * 0.34, size.height * 0.39);
    const stroke = 14.0;
    const ringStep = stroke + 4.5;
    final rings = <_RingPaintData>[
      _RingPaintData(
        radius: outerRadius,
        color: HealthDashboardColors.calories,
        ratio: _ratio(calories, caloriesGoal),
        icon: LucideIcons.flame,
        trackAlpha: 0.18,
      ),
      _RingPaintData(
        radius: outerRadius - ringStep,
        color: HealthDashboardColors.distance,
        ratio: _ratio(distanceKm, distanceGoal),
        icon: LucideIcons.route,
        trackAlpha: 0.38,
      ),
      _RingPaintData(
        radius: outerRadius - ringStep * 2,
        color: HealthDashboardColors.activeHours,
        ratio: _ratio(activeMinutes / 60, activeHoursGoal),
        icon: LucideIcons.clock,
        trackAlpha: 0.18,
      ),
    ];
    final visible = <({double base, double overlay})>[
      for (final ring in rings) _visibleProgress(ring.ratio, reveal),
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
          ..color = ring.color.withValues(alpha: ring.trackAlpha),
      );
    }

    // 进度弧的轻落影：参考图里三环是浮在底面之上的圆润色带。
    canvas.save();
    canvas.translate(0, 2);
    final shadowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = PetColors.text.withValues(alpha: 0.14)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2);
    for (var i = 0; i < rings.length; i++) {
      final visibleProgress = visible[i].base;
      if (visibleProgress <= 0) continue;
      canvas.drawArc(
        rects[i],
        _startAngle,
        _sweepAngle * visibleProgress,
        false,
        shadowPaint,
      );
    }
    canvas.restore();

    for (var i = 0; i < rings.length; i++) {
      final ring = rings[i];
      final visibleProgress = visible[i].base;
      final rect = rects[i];
      canvas.drawArc(
        rect,
        _startAngle,
        _sweepAngle * visibleProgress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              _ringHighlight(ring.color),
              ring.color,
              _ringShade(ring.color),
            ],
            stops: const <double>[0, 0.55, 1],
          ).createShader(rect),
      );
    }

    // 达标叠加：整环填满后，超出目标的部分从起点再叠一层更亮的弧段，
    // 与参考图相同：叠加层的柔和落影在底色之上，末端带圆头。
    for (var i = 0; i < rings.length; i++) {
      final ring = rings[i];
      final overlayProgress = visible[i].overlay;
      if (overlayProgress <= 0) continue;
      final rect = rects[i];
      canvas.save();
      canvas.translate(0, -1.4);
      canvas.drawArc(
        rect,
        _startAngle,
        _sweepAngle * overlayProgress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = PetColors.text.withValues(alpha: 0.2)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.6),
      );
      canvas.restore();
      final overlayColor = _ringOverlay(ring.color);
      canvas.drawArc(
        rect,
        _startAngle,
        _sweepAngle * overlayProgress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              _ringHighlight(overlayColor),
              overlayColor,
              _ringShade(overlayColor),
            ],
            stops: const <double>[0, 0.55, 1],
          ).createShader(rect),
      );
    }

    for (var i = 0; i < rings.length; i++) {
      final ring = rings[i];
      final visibleProgress = visible[i].overlay > 0
          ? visible[i].overlay
          : visible[i].base;
      final angle = _startAngle + _sweepAngle * visibleProgress;
      final markerCenter =
          center + Offset(math.cos(angle), math.sin(angle)) * ring.radius;
      _paintIcon(
        canvas,
        ring.icon,
        markerCenter,
        stroke * 0.62,
        PetColors.onCoral,
      );
    }
  }

  Color _ringHighlight(Color color) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness((hsl.lightness + 0.035).clamp(0.0, 1.0))
        .withSaturation((hsl.saturation - 0.06).clamp(0.0, 1.0))
        .toColor();
  }

  Color _ringShade(Color color) {
    final hsl = HSLColor.fromColor(color);
    return hsl.withLightness((hsl.lightness - 0.04).clamp(0.0, 1.0)).toColor();
  }

  Color _ringOverlay(Color color) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness((hsl.lightness + 0.1).clamp(0.0, 1.0))
        .withSaturation((hsl.saturation - 0.04).clamp(0.0, 1.0))
        .toColor();
  }

  /// 可见进度：未达标时只画实际比例；超过 100% 后先填满整环，
  /// 再把超出的余量作为叠加弧（例如 105 / 25 分钟只叠加 0.2 圈）。
  ({double base, double overlay}) _visibleProgress(
    double ratio,
    double reveal,
  ) {
    if (ratio <= 0) return (base: 0, overlay: 0);
    final base = math.min(ratio * reveal, 1.0);
    if (ratio <= 1) return (base: base, overlay: 0);
    final overlayRatio = ratio - ratio.floorToDouble();
    if (overlayRatio <= 0) return (base: base, overlay: 0);
    final growStart = 1 / ratio;
    final overlayReveal = growStart >= 1
        ? 1.0
        : ((reveal - growStart) / (1 - growStart)).clamp(0.0, 1.0);
    return (base: base, overlay: overlayRatio * overlayReveal);
  }

  double _ratio(num value, num goal) {
    if (goal <= 0) return 0;
    if (value <= 0) return 0;
    return value / goal;
  }

  @override
  bool shouldRepaint(covariant _RingsPainter oldDelegate) {
    return oldDelegate.calories != calories ||
        oldDelegate.distanceKm != distanceKm ||
        oldDelegate.activeMinutes != activeMinutes ||
        oldDelegate.caloriesGoal != caloriesGoal ||
        oldDelegate.distanceGoal != distanceGoal ||
        oldDelegate.activeHoursGoal != activeHoursGoal ||
        oldDelegate.reveal != reveal ||
        oldDelegate.semanticsLabel != semanticsLabel;
  }
}

final class _RingPaintData {
  const _RingPaintData({
    required this.radius,
    required this.color,
    required this.ratio,
    required this.icon,
    required this.trackAlpha,
  });

  final double radius;
  final Color color;
  final double ratio;
  final IconData icon;
  final double trackAlpha;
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
            color: HealthDashboardColors.petalWaterFill,
            action: messages.view,
            actionLabel: messages.view,
            onAction: () => onOpenDomain(HealthDomain.feeding),
          ),
        ),
        Expanded(
          flex: 12,
          child: _PetalLegendColumn(
            label: messages.foodIntake,
            color: HealthDashboardColors.petalFeedingFill,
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
            color: HealthDashboardColors.petalSleepFill,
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
                        size: PetIconSize.inline,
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
            label: messages.calories,
            color: HealthDashboardColors.calories,
            value: messages.formatFood(metrics.calories),
            target:
                '/ ${messages.formatInt(goals.calories)} ${messages.kcalUnit}',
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
            label: messages.activeHours,
            color: HealthDashboardColors.activeHours,
            value: messages.formatHours(metrics.activeMinutes),
            target:
                '/ ${messages.formatGoalHours(goals.activeHours)} ${messages.hourUnit}',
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
