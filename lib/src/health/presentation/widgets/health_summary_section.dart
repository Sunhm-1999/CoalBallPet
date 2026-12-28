import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../theme/health_dashboard_tokens.dart';
import '../../../theme/pet_tokens.dart';
import '../../../theme/pet_typography.dart';
import '../../domain/health_models.dart';
import '../../domain/health_summary_models.dart';
import '../health_messages.dart';
import 'health_common.dart';

/// 健康摘要：按周期日均可比指标展示环比变化。
///
/// 数据来自独立的 `healthSummaryProvider`，不使用今日概览，也没有“今日”口径；
/// 周期由接口返回（上周 / 上月 / 去年同期），这里只把变化翻译成事实句，
/// 不做正常 / 关注 / 异常判断。
final class HealthSummarySection extends StatelessWidget {
  const HealthSummarySection({
    required this.summary,
    required this.hasError,
    required this.petName,
    required this.messages,
    required this.onRetry,
    required this.onViewDetails,
    super.key,
  });

  final HealthSummary? summary;
  final bool hasError;
  final String petName;
  final HealthMessages messages;
  final VoidCallback onRetry;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        HealthSectionTitle(
          title: messages.healthSummary,
          trailing: Semantics(
            button: true,
            excludeSemantics: true,
            label: '${messages.viewDetails}，${messages.healthSummary}',
            child: Material(
              color: PetColors.surface.withValues(alpha: 0),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onViewDetails,
                child: SizedBox(
                  height: 44,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        messages.viewDetails,
                        style: PetTypography.caption.copyWith(
                          color: PetColors.textSecondary,
                        ),
                      ),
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
        ),
        const SizedBox(height: PetSpacing.s2),
        Container(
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
          padding: const EdgeInsets.all(PetSpacing.s4),
          child: _buildBody(),
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (hasError) {
      return _SummaryError(messages: messages, onRetry: onRetry);
    }
    final summary = this.summary;
    if (summary == null) {
      return _SummaryLoading(messages: messages);
    }
    if (summary.metrics.isEmpty) {
      return _SummaryEmpty(messages: messages);
    }
    return _SummaryContent(
      summary: summary,
      petName: petName,
      messages: messages,
    );
  }
}

final class _SummaryContent extends StatelessWidget {
  const _SummaryContent({
    required this.summary,
    required this.petName,
    required this.messages,
  });

  final HealthSummary summary;
  final String petName;
  final HealthMessages messages;

  @override
  Widget build(BuildContext context) {
    final period = summary.period;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          messages.summaryIntro(petName, period),
          style: PetTypography.body.copyWith(color: PetColors.textSecondary),
        ),
        const SizedBox(height: PetSpacing.s3),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: <Widget>[
                        Text(
                          messages.summaryWindowValue(period),
                          style: PetTypography.display.copyWith(
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          messages.summaryWindowUnit(period),
                          style: PetTypography.body.copyWith(
                            color: PetColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${messages.summaryAverageLabel} · '
                    '${messages.summaryComparisonLabel(period)}',
                    style: PetTypography.caption.copyWith(
                      color: PetColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: PetSpacing.s3),
            const _SummaryOrbit(),
          ],
        ),
        const SizedBox(height: PetSpacing.s3),
        for (var i = 0; i < summary.metrics.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: PetSpacing.s1),
          _SummaryMetricRow(
            metric: summary.metrics[i],
            period: period,
            messages: messages,
          ),
        ],
        const SizedBox(height: PetSpacing.s3),
        Text(
          messages.summaryFootnote(period),
          style: PetTypography.caption.copyWith(color: PetColors.textSecondary),
        ),
      ],
    );
  }
}

final class _SummaryMetricRow extends StatelessWidget {
  const _SummaryMetricRow({
    required this.metric,
    required this.period,
    required this.messages,
  });

  final HealthSummaryMetric metric;
  final HealthSummaryPeriod period;
  final HealthMessages messages;

  @override
  Widget build(BuildContext context) {
    final label = messages.summaryMetricLabel(metric.kind);
    final value = messages.summaryMetricValue(metric.kind, metric.current);
    final change = metric.changePercent;
    final isFlat = change == null || change.abs() < 0.05;
    final icon = isFlat
        ? LucideIcons.minus
        : change > 0
        ? LucideIcons.arrowUpRight
        : LucideIcons.arrowDownRight;
    final semanticLabel =
        '$label，${messages.summaryAverageLabel} $value，'
        '${messages.summaryChangeSemantics(period, change)}';

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: semanticLabel,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: <Widget>[
            HealthDomainBadge(domain: _domainFor(metric.kind), size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    label,
                    style: PetTypography.caption.copyWith(
                      color: PetColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: PetTypography.body.copyWith(
                      color: PetColors.text,
                      fontWeight: PetTextWeight.medium,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: PetSpacing.s2),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: PetSpacing.s2,
                vertical: PetSpacing.s1,
              ),
              decoration: BoxDecoration(
                color: PetColors.surfaceMuted,
                borderRadius: BorderRadius.circular(
                  HealthDashboardSpacing.radiusFull,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    icon,
                    size: PetIconSize.inline,
                    color: PetColors.textSecondary,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    messages.summaryChange(change),
                    style: PetTypography.caption.copyWith(
                      color: PetColors.textSecondary,
                      fontWeight: PetTextWeight.medium,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

HealthDomain _domainFor(HealthSummaryMetricKind kind) => switch (kind) {
  HealthSummaryMetricKind.activeMinutes ||
  HealthSummaryMetricKind.steps => HealthDomain.exercise,
  HealthSummaryMetricKind.foodGrams ||
  HealthSummaryMetricKind.waterMl => HealthDomain.feeding,
  HealthSummaryMetricKind.sleepMinutes => HealthDomain.sleep,
};

final class _SummaryLoading extends StatelessWidget {
  const _SummaryLoading({required this.messages});

  final HealthMessages messages;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: messages.summaryLoading,
      child: SizedBox(
        height: 140,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(
                width: PetSpacing.s6,
                height: PetSpacing.s6,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: HealthDashboardColors.move,
                ),
              ),
              const SizedBox(height: PetSpacing.s2),
              Text(
                messages.summaryLoading,
                style: PetTypography.caption.copyWith(
                  color: PetColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _SummaryError extends StatelessWidget {
  const _SummaryError({required this.messages, required this.onRetry});

  final HealthMessages messages;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Icon(
              LucideIcons.cloudOff,
              size: PetSpacing.s5,
              color: PetColors.textSecondary,
            ),
            const SizedBox(width: PetSpacing.s2),
            Expanded(
              child: Text(
                messages.summaryLoadFailed,
                style: PetTypography.body.copyWith(
                  color: PetColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: PetSpacing.s1),
        SizedBox(
          height: 44,
          child: TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(LucideIcons.refreshCw, size: 16),
            label: Text(messages.retry),
          ),
        ),
      ],
    );
  }
}

final class _SummaryEmpty extends StatelessWidget {
  const _SummaryEmpty({required this.messages});

  final HealthMessages messages;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: messages.summaryEmpty,
      child: Row(
        children: <Widget>[
          const Icon(
            LucideIcons.history,
            size: PetSpacing.s5,
            color: PetColors.textSecondary,
          ),
          const SizedBox(width: PetSpacing.s2),
          Expanded(
            child: Text(
              messages.summaryEmpty,
              style: PetTypography.body.copyWith(
                color: PetColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final class _SummaryOrbit extends StatelessWidget {
  const _SummaryOrbit();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 56,
      height: 56,
      child: CustomPaint(painter: _OrbitPainter()),
    );
  }
}

final class _OrbitPainter extends CustomPainter {
  const _OrbitPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const accent = HealthDashboardColors.move;
    for (var i = 0; i < 3; i++) {
      final radius = size.width * (0.18 + i * 0.12);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = accent.withValues(alpha: 0.16 + i * 0.06),
      );
    }
    for (var i = 0; i < 3; i++) {
      final angle = -0.7 + i * math.pi * 2 / 3;
      final radius = size.width * 0.36;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      canvas.drawCircle(
        point,
        i == 1 ? 6 : 4.2,
        Paint()..color = accent.withValues(alpha: 0.5 + i * 0.16),
      );
    }
    canvas.drawCircle(
      center,
      8,
      Paint()..color = accent.withValues(alpha: 0.85),
    );
    canvas.drawCircle(center, 2.6, Paint()..color = PetColors.onCoral);
  }

  @override
  bool shouldRepaint(covariant _OrbitPainter oldDelegate) => false;
}
