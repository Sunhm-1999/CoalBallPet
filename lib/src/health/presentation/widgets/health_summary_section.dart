import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../theme/health_dashboard_tokens.dart';
import '../../../theme/pet_tokens.dart';
import '../../../theme/pet_typography.dart';
import '../../domain/health_models.dart';
import '../health_messages.dart';
import 'health_common.dart';

/// 健康摘要：沿用视频里的“章节标题 + 大数字 + 三行汇总 + 轨道小插画”。
///
/// 这里只把当日实际数据翻译成事实句，没有比较判断、没有风险结论、也没有
/// 正常 / 关注 / 异常状态胶囊。右侧的“今日”只是时间标记。
final class HealthSummarySection extends StatelessWidget {
  const HealthSummarySection({
    required this.overview,
    required this.petName,
    required this.messages,
    required this.onViewDetails,
    super.key,
  });

  final HealthOverview overview;
  final String petName;
  final HealthMessages messages;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    final facts = <_SummaryFact>[
      _SummaryFact(
        domain: HealthDomain.exercise,
        text: messages.summaryActivityLine(
          overview.today.activeMinutes,
          overview.today.steps,
        ),
      ),
      _SummaryFact(
        domain: HealthDomain.feeding,
        text: messages.summaryFeedingLine(
          overview.today.foodGrams,
          overview.today.waterMl,
        ),
      ),
      _SummaryFact(
        domain: HealthDomain.sleep,
        text: messages.summarySleepLine(overview.today.sleepMinutes),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        HealthSectionTitle(
          title: messages.healthSummary,
          trailing: Semantics(
            button: true,
            excludeSemantics: true,
            label: '${messages.viewDetails}，${messages.dataSummary}',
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
                        size: 15,
                        color: PetColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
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
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                messages.summaryIntro(petName),
                style: PetTypography.body.copyWith(
                  color: PetColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: <Widget>[
                            Text(
                              '${facts.length}',
                              style: PetTypography.display.copyWith(
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              messages.dataSummaryUnit,
                              style: PetTypography.body.copyWith(
                                color: PetColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          messages.dataSummary,
                          style: PetTypography.caption.copyWith(
                            color: PetColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  const _SummaryOrbit(),
                ],
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < facts.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: 2),
                _SummaryFactRow(fact: facts[i], messages: messages),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

final class _SummaryFact {
  const _SummaryFact({required this.domain, required this.text});

  final HealthDomain domain;
  final String text;
}

final class _SummaryFactRow extends StatelessWidget {
  const _SummaryFactRow({required this.fact, required this.messages});

  final _SummaryFact fact;
  final HealthMessages messages;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 42),
      child: Row(
        children: <Widget>[
          HealthDomainBadge(domain: fact.domain, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              fact.text,
              style: PetTypography.body.copyWith(
                color: PetColors.text,
                height: PetTextHeight.title,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: PetColors.surfaceMuted,
              borderRadius: BorderRadius.circular(
                HealthDashboardSpacing.radiusFull,
              ),
            ),
            child: Text(
              messages.todayShort,
              style: PetTypography.caption.copyWith(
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
