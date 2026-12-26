import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/health_report.dart';
import '../../domain/entities/report_analysis.dart';
import '../widgets/finding_copy.dart';
import '../widgets/metric_display.dart';
import '../widgets/report_copy.dart';
import 'report_shell.dart';

/// ① 结论卡：封面信息 + 一句结论 + 三个数字 + 依据。
///
/// 原 C0 封面与 C1 结论合并成一张——两页里 8 行都是同一件事的元数据。
/// **全报告只有这一张卡带阴影**（DESIGN §4）；固定高度行都带 maxLines。
class ReportConclusionCard extends StatelessWidget {
  const ReportConclusionCard({
    super.key,
    required this.report,
    required this.analysis,
    required this.span,
    required this.devices,
  });

  final HealthReport report;
  final ReportAnalysis analysis;
  final ReportSpan span;
  final int devices;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ReportCoverage coverage = report.coverage;
    final bool hasRate = analysis.hasEnoughForRate;
    final int rate = (analysis.overallCompliance * 100).round();

    return ReportSurface(
      shadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  _range(l10n),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: HealthReportColors.homeInk,
                  ),
                ),
              ),
              const SizedBox(width: HealthReportSpacing.sm),
              ReportTag(
                label: l10n.reportConfidenceLabel(
                  report.confidence.label(l10n),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            l10n.reportCoverDevices(devices),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              height: 1.4,
              color: HealthReportColors.textSecondary,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            reportConclusion(l10n, analysis),
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.65,
              color: HealthReportColors.homeInk,
            ),
          ),
          const SizedBox(height: HealthReportSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ReportStat(
                value: '${analysis.ongoingProblems.length}',
                label: l10n.reportStatOutOfRange,
              ),
              ReportStat(
                value: '${analysis.events.length}',
                label: l10n.reportStatEvents,
              ),
              // 样本不足 14 天时不给百分比，避免「90% 处于区间」这种假精确。
              ReportStat(
                value: hasRate ? '$rate%' : l10n.reportValueNone,
                label: l10n.reportStatInRange,
                valueColor: hasRate
                    ? reportRateColor(analysis.overallCompliance)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: HealthReportSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.reportCoverAccuracy(
                  coverage.coveredDays,
                  coverage.totalDays,
                ),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: HealthReportColors.textSecondary,
                ),
              ),
              const SizedBox(width: HealthReportSpacing.sm),
              Expanded(
                child: Text(
                  report.standard.isFallback || report.standard.label.isEmpty
                      ? l10n.reportStandardFallback
                      : l10n.healthEvidence(
                          healthBasisText(l10n, report.standard),
                        ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    color: HealthReportColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _range(AppLocalizations l10n) =>
      reportRangeLabel(l10n, report.period.start, report.period.end, span);
}
