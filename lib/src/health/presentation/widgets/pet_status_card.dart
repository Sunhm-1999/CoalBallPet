import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/health_common.dart';
import '../../domain/entities/health_finding.dart';
import '../../domain/entities/pet_state.dart';
import 'finding_copy.dart';

/// 今日状态卡：一眼看清「它今天怎么样」。
///
/// 结论来自真实数据，不是写死的文案；推不出状态时只展示具体发现，
/// 并用「可信度」说明这条结论有多硬（方案 §5）。
class PetStatusCard extends StatelessWidget {
  const PetStatusCard({
    super.key,
    required this.findings,
    required this.confidence,
    this.onOpenReport,
  });

  final List<HealthFinding> findings;
  final Confidence confidence;
  final VoidCallback? onOpenReport;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final PetState? state = deriveState(findings);
    final HealthFinding? top = findings.isEmpty ? null : findings.first;

    final String sentence = state == null
        ? (top == null ? l10n.statusInsufficient : top.code.title(l10n))
        : _stateSentence(l10n, state);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpenReport,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: HealthReportColors.homeCard,
          borderRadius: BorderRadius.circular(HealthReportSpacing.radiusLg),
          boxShadow: HealthReportColors.homeCardShadowSoft,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  l10n.statusTitle,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: HealthReportColors.textSecondary,
                  ),
                ),
                const Spacer(),
                Icon(
                  LucideIcons.shield,
                  size: 11,
                  color: HealthReportColors.textSecondary.withValues(
                    alpha: 0.8,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  l10n.reportConfidenceLabel(confidence.label(l10n)),
                  style: const TextStyle(
                    fontSize: 11,
                    color: HealthReportColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              sentence,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                fontWeight: FontWeight.w700,
                color: HealthReportColors.homeInk,
              ),
            ),
            if (top != null) ...<Widget>[
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Icon(top.level.icon, size: 13, color: top.level.color),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      top.code.title(l10n),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: top.level.color,
                      ),
                    ),
                  ),
                  if (onOpenReport != null)
                    const Icon(
                      LucideIcons.chevronRight,
                      size: 16,
                      color: HealthReportColors.textSecondary,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 八态各自的「人话」，取自《双设备状态方案》§01 的示例句。
  String _stateSentence(AppLocalizations l10n, PetState state) =>
      switch (state) {
        PetState.good => l10n.statusD1,
        PetState.calm => l10n.statusD2,
        PetState.lowActivity => l10n.statusD3,
        PetState.unwell => l10n.statusD4,
        PetState.dualDrop => l10n.statusD5,
        PetState.pain => l10n.statusD6,
        PetState.urgent => l10n.statusD7,
        PetState.nightRestless => l10n.statusD8,
      };
}
