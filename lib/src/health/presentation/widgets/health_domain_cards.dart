import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../theme/health_dashboard_tokens.dart';
import '../../../theme/pet_tokens.dart';
import '../../../theme/pet_typography.dart';
import '../../domain/health_models.dart';
import '../health_messages.dart';
import 'health_common.dart';

/// 一张领域卡：有对应设备显示数据，没有对应设备显示该设备的推荐占位。
final class HealthDomainCard extends StatefulWidget {
  const HealthDomainCard({
    required this.domain,
    required this.overview,
    required this.messages,
    required this.onAddDevice,
    super.key,
  });

  final HealthDomain domain;
  final HealthOverview overview;
  final HealthMessages messages;
  final VoidCallback onAddDevice;

  @override
  State<HealthDomainCard> createState() => _HealthDomainCardState();
}

final class _HealthDomainCardState extends State<HealthDomainCard>
    with AutomaticKeepAliveClientMixin {
  /// 卡片区一共八张，保留在树上后，顶部“查看”和摘要“查看详情”都能可靠
  /// 用 GlobalKey 把对应卡片滚进视口，不会因 Sliver 回收而丢失定位目标。
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (widget.overview.showsPromoFor(widget.domain)) {
      return _DevicePromoCard(
        domain: widget.domain,
        messages: widget.messages,
        onTap: widget.onAddDevice,
      );
    }
    return _DomainDataCard(
      domain: widget.domain,
      overview: widget.overview,
      messages: widget.messages,
    );
  }
}

final class _DomainDataCard extends StatelessWidget {
  const _DomainDataCard({
    required this.domain,
    required this.overview,
    required this.messages,
  });

  final HealthDomain domain;
  final HealthOverview overview;
  final HealthMessages messages;

  @override
  Widget build(BuildContext context) {
    final accent = healthDomainAccent(domain);
    final title = _title(domain, messages);
    final primaryLabel = _primaryLabel(domain, messages);
    final main = _mainValue(domain, overview, messages);
    final stats = _secondaryStats(domain, overview, messages);
    final lastLabel = messages.lastReportLabel(
      _lastReportedAt(domain, overview),
    );
    final semantic = <String>[
      title,
      '$primaryLabel ${main.value}${main.unit}',
      ...stats,
      if (lastLabel.isNotEmpty) lastLabel,
    ].join('，');

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: semantic,
      child: _HoverLift(
        decoration: BoxDecoration(
          color: HealthDashboardColors.surface,
          borderRadius: BorderRadius.circular(
            HealthDashboardSpacing.domainCardRadius,
          ),
          border: Border.all(
            color: HealthDashboardColors.border.withValues(alpha: 0.7),
          ),
          boxShadow: HealthDashboardColors.homeCardShadowSoft,
        ),
        child: Container(
          padding: const EdgeInsets.all(
            HealthDashboardSpacing.domainCardPadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  HealthDomainBadge(domain: domain),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PetTypography.cardTitle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: HealthUnitValue(
                  value: main.value,
                  unit: main.unit,
                  valueStyle: PetTypography.number,
                ),
              ),
              const SizedBox(height: 3),
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: HealthDashboardSpacing.domainCardVisualWidth,
                      height: HealthDashboardSpacing.domainCardVisualHeight,
                      child: Center(
                        child: _DomainVisual(
                          domain: domain,
                          overview: overview,
                          color: accent,
                        ),
                      ),
                    ),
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

final class _DomainVisual extends StatelessWidget {
  const _DomainVisual({
    required this.domain,
    required this.overview,
    required this.color,
  });

  final HealthDomain domain;
  final HealthOverview overview;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return switch (domain) {
      HealthDomain.camera => SizedBox(
        height: 52,
        width: double.infinity,
        child: CustomPaint(
          painter: _EventBarsPainter(
            values: <int>[
              overview.camera.vocalizations,
              overview.camera.scratchingMinutes,
              overview.camera.vomitingCount,
              overview.camera.softStoolCount,
            ],
            color: color,
          ),
        ),
      ),
      HealthDomain.gait => SizedBox(
        height: 52,
        width: double.infinity,
        child: CustomPaint(
          painter: _SymmetryPainter(
            percent: overview.gait.symmetryPercent,
            color: color,
          ),
        ),
      ),
      _ => _IconBlob(icon: healthDomainIcon(domain), color: color),
    };
  }
}

final class _IconBlob extends StatelessWidget {
  const _IconBlob({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 76,
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            left: 2,
            top: 2,
            child: Transform.rotate(
              angle: -0.22,
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
          Positioned(
            right: 1,
            bottom: 1,
            child: Transform.rotate(
              angle: 0.3,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.17),
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          Icon(icon, size: PetIconSize.base, color: color),
        ],
      ),
    );
  }
}

final class _EventBarsPainter extends CustomPainter {
  const _EventBarsPainter({required this.values, required this.color});

  final List<int> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxValue = values.fold<int>(0, math.max);
    final gap = size.width * 0.06;
    final barWidth = (size.width - gap * (values.length - 1)) / values.length;
    final baseline = size.height - 2;
    final maxHeight = size.height - 4;
    for (var i = 0; i < values.length; i++) {
      final ratio = maxValue <= 0 ? 0.0 : values[i] / maxValue;
      final height = maxValue <= 0
          ? 5.0
          : (maxHeight * ratio).clamp(6.0, maxHeight);
      final left = i * (barWidth + gap);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, baseline - height, barWidth, height),
        Radius.circular(barWidth * 0.32),
      );
      canvas.drawRRect(
        rect,
        Paint()..color = color.withValues(alpha: 0.28 + (0.2 * i)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EventBarsPainter oldDelegate) {
    return oldDelegate.values != values || oldDelegate.color != color;
  }
}

final class _SymmetryPainter extends CustomPainter {
  const _SymmetryPainter({required this.percent, required this.color});

  final int percent;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final trackPaint = Paint()
      ..color = color.withValues(alpha: 0.13)
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    final progressPaint = Paint()
      ..color = color
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    final half = size.width * 0.4;
    canvas.drawLine(
      center - Offset(half, 0),
      center + Offset(half, 0),
      trackPaint,
    );
    final ratio = (percent.clamp(0, 100) / 100).toDouble();
    if (ratio <= 0) return;
    canvas.drawLine(
      center - Offset(half * ratio, 0),
      center + Offset(half * ratio, 0),
      progressPaint,
    );
    canvas.drawCircle(center, 6, Paint()..color = PetColors.surface);
    canvas.drawCircle(center, 3, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SymmetryPainter oldDelegate) {
    return oldDelegate.percent != percent || oldDelegate.color != color;
  }
}

final class _DevicePromoCard extends StatelessWidget {
  const _DevicePromoCard({
    required this.domain,
    required this.messages,
    required this.onTap,
  });

  final HealthDomain domain;
  final HealthMessages messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = healthDomainAccent(domain);
    final icon = domain == HealthDomain.weight
        ? LucideIcons.bed
        : healthDomainIcon(domain);
    final title = messages.promoTitleFor(domain);
    final body = messages.promoBodyFor(domain);
    return _HoverLift(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(
          HealthDashboardSpacing.domainCardRadius,
        ),
        boxShadow: HealthDashboardColors.homeCardShadowSoft,
      ),
      child: Material(
        color: HealthDashboardColors.surface,
        borderRadius: BorderRadius.circular(
          HealthDashboardSpacing.domainCardRadius,
        ),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          button: true,
          excludeSemantics: true,
          label: '$title，$body，${messages.addDevice}',
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  HealthDashboardColors.surface,
                  accent.withValues(alpha: 0.09),
                ],
              ),
              borderRadius: BorderRadius.circular(
                HealthDashboardSpacing.domainCardRadius,
              ),
              border: Border.all(color: accent.withValues(alpha: 0.16)),
            ),
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(
                  HealthDashboardSpacing.domainCardPadding,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      height: 46,
                      child: Center(
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.13),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, size: 24, color: accent),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PetTypography.cardTitle,
                    ),
                    const SizedBox(height: 2),
                    Expanded(
                      child: Text(
                        body,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: PetTypography.caption.copyWith(
                          color: PetColors.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            messages.addDevice,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PetTypography.caption.copyWith(
                              color: HealthDashboardColors.actionText,
                              fontWeight: PetTextWeight.medium,
                            ),
                          ),
                        ),
                        const Icon(
                          LucideIcons.chevronRight,
                          size: PetIconSize.inline,
                          color: HealthDashboardColors.actionText,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 卡片悬停上浮：外层命中区域固定，内层卡片上浮并换用更大的浮起阴影。
///
/// 过渡全部交给隐式动画（等价于 CSS transition），内容不依赖动画初始化，任何
/// 时刻都直接可见。系统开启「减少动态」时照样上浮、影子加深，但不做过渡。
/// 悬停只响应能产生 hover 的指针设备；键盘焦点落在内部可聚焦控件（如推荐卡片
/// 的 InkWell）时也上浮，数据卡本身不可聚焦，不会新增焦点停靠点。
final class _HoverLift extends StatefulWidget {
  const _HoverLift({required this.decoration, required this.child});

  final BoxDecoration decoration;
  final Widget child;

  @override
  State<_HoverLift> createState() => _HoverLiftState();
}

final class _HoverLiftState extends State<_HoverLift> {
  final FocusNode _subtreeFocus = FocusNode(
    debugLabel: 'health-domain-card-hover-lift',
    canRequestFocus: false,
    skipTraversal: true,
  );

  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _subtreeFocus.addListener(_handleFocusChanged);
    FocusManager.instance.addHighlightModeListener(_handleHighlightModeChanged);
  }

  @override
  void dispose() {
    _subtreeFocus.removeListener(_handleFocusChanged);
    FocusManager.instance.removeHighlightModeListener(
      _handleHighlightModeChanged,
    );
    _subtreeFocus.dispose();
    super.dispose();
  }

  void _handleFocusChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _handleHighlightModeChanged(FocusHighlightMode mode) {
    if (!mounted || !_subtreeFocus.hasFocus) return;
    setState(() {});
  }

  void _setHovered(bool value) {
    if (_hovered == value) return;
    setState(() => _hovered = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final keyboardFocused =
        _subtreeFocus.hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final lifted = _hovered || keyboardFocused;
    return MouseRegion(
      onEnter: (_) => _setHovered(true),
      onExit: (_) => _setHovered(false),
      child: Focus(
        focusNode: _subtreeFocus,
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : PetMotion.hoverLiftDuration,
          curve: PetMotion.hoverLiftCurve,
          transform: Matrix4.translationValues(
            0,
            lifted ? -PetMotion.hoverLiftDistance : 0,
            0,
          ),
          decoration: lifted
              ? widget.decoration.copyWith(boxShadow: PetShadows.hoverLift)
              : widget.decoration,
          child: widget.child,
        ),
      ),
    );
  }
}

String _title(HealthDomain domain, HealthMessages messages) => switch (domain) {
  HealthDomain.exercise => messages.exerciseRecord,
  HealthDomain.feeding => messages.feedingRecord,
  HealthDomain.sleep => messages.sleepRecord,
  HealthDomain.weight => messages.weightManagement,
  HealthDomain.temperature => messages.temperatureManagement,
  HealthDomain.toilet => messages.toiletStatus,
  HealthDomain.camera => messages.cameraRecord,
  HealthDomain.gait => messages.gaitSigns,
};

String _primaryLabel(HealthDomain domain, HealthMessages messages) =>
    switch (domain) {
      HealthDomain.exercise => messages.distance,
      HealthDomain.feeding => messages.foodIntake,
      HealthDomain.sleep => messages.sleepDuration,
      HealthDomain.weight => messages.bodyWeight,
      HealthDomain.temperature => messages.bodyTemperature,
      HealthDomain.toilet => messages.boxUses,
      HealthDomain.camera => messages.vocalizations,
      HealthDomain.gait => messages.symmetry,
    };

({String value, String unit}) _mainValue(
  HealthDomain domain,
  HealthOverview overview,
  HealthMessages messages,
) {
  final data = switch (domain) {
    HealthDomain.exercise => (
      messages.formatDistance(overview.exercise.distanceKm),
      messages.kmUnit,
    ),
    HealthDomain.feeding => (
      messages.formatFood(overview.feeding.foodGrams),
      messages.gramUnit,
    ),
    HealthDomain.sleep => (
      messages.formatDuration(overview.sleep.durationMinutes),
      '',
    ),
    HealthDomain.weight => (
      messages.formatWeight(overview.weight.weightKg),
      messages.kgUnit,
    ),
    HealthDomain.temperature => (
      messages.formatTemperature(overview.temperature.celsius),
      messages.celsiusUnit,
    ),
    HealthDomain.toilet => ('${overview.toilet.boxUses}', messages.countUnit),
    HealthDomain.camera => (
      '${overview.camera.vocalizations}',
      messages.countUnit,
    ),
    HealthDomain.gait => (
      '${overview.gait.symmetryPercent}',
      messages.percentUnit,
    ),
  };
  return (value: data.$1, unit: data.$2);
}

List<String> _secondaryStats(
  HealthDomain domain,
  HealthOverview overview,
  HealthMessages messages,
) {
  return switch (domain) {
    HealthDomain.exercise => <String>[
      '${messages.shortSteps} ${messages.formatInt(overview.exercise.steps)}',
      '${messages.shortActive} ${messages.formatDuration(overview.exercise.activeMinutes)}',
      '${messages.shortCalories} ${messages.formatFood(overview.exercise.calories)}${messages.kcalUnit}',
    ],
    HealthDomain.feeding => <String>[
      '${messages.shortMeals} ${overview.feeding.mealCount}${messages.countUnit}',
      '${messages.shortSpeed} ${messages.formatSpeed(overview.feeding.speedGramsPerMinute)}${messages.speedUnit}',
      '${messages.waterIntake} ${overview.feeding.waterMl}${messages.milliliterUnit}',
    ],
    HealthDomain.sleep => <String>[
      '${messages.shortAwakenings} ${overview.sleep.awakenings}${messages.countUnit}',
    ],
    HealthDomain.toilet => <String>[
      '${messages.shortDwell} ${messages.formatDuration(overview.toilet.dwellMinutes)}',
      '${messages.shortUrine} ${overview.toilet.urineClumps}${messages.clumpUnit}',
      '${messages.shortBowel} ${overview.toilet.bowelMovements}${messages.countUnit}',
    ],
    HealthDomain.camera => <String>[
      '${messages.shortScratch} ${messages.formatDuration(overview.camera.scratchingMinutes)}',
      '${messages.shortVomit} ${overview.camera.vomitingCount}${messages.countUnit}',
      '${messages.shortSoftStool} ${overview.camera.softStoolCount}${messages.countUnit}',
    ],
    HealthDomain.weight ||
    HealthDomain.temperature ||
    HealthDomain.gait => const <String>[],
  };
}

DateTime? _lastReportedAt(HealthDomain domain, HealthOverview overview) =>
    switch (domain) {
      HealthDomain.exercise => overview.exercise.lastReportedAt,
      HealthDomain.feeding => overview.feeding.lastReportedAt,
      HealthDomain.sleep => overview.sleep.lastReportedAt,
      HealthDomain.weight => overview.weight.lastReportedAt,
      HealthDomain.temperature => overview.temperature.lastReportedAt,
      HealthDomain.toilet => overview.toilet.lastReportedAt,
      HealthDomain.camera => overview.camera.lastReportedAt,
      HealthDomain.gait => overview.gait.lastReportedAt,
    };
