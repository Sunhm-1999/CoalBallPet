import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/report_analysis.dart';
import '../../domain/entities/report_insights.dart';
import '../widgets/report_copy.dart';
import 'report_shell.dart';

/// 「全貌」里的各维度行：只读，不再导航到维度页。
///
/// 维度页原先只有一句结论 + 父卡已有的行，等于多一层空点击；现在行留在
/// 「全貌」卡里，指标细节统一从维度行下面的变化行进分项解读。
class ReportDimensionsBlock extends StatelessWidget {
  const ReportDimensionsBlock({super.key, required this.analysis});

  final ReportAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < analysis.dimensions.length; i++) ...<Widget>[
          if (i > 0) const ReportDivider(),
          _DimensionRow(summary: analysis.dimensions[i]),
        ],
      ],
    );
  }
}

class _DimensionRow extends StatelessWidget {
  const _DimensionRow({required this.summary});

  final DimensionSummary summary;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool hasRate = summary.hasRate;
    final int rate = (summary.compliance * 100).round();
    // 不再同时给「达标率 + 进度条 + N 项里 M 项」三套编码：
    // 够 14 天只给达标率 + 条；不够时给「本期均值在范围内」，避免
    // 右侧「—」旁边又写「4 项里 4 项在范围内」。
    final String? detail = hasRate
        ? null
        : (summary.measuredCount == 0
              ? l10n.reportDimNoStandard
              : l10n.reportDimAvgOnTrack(
                  summary.measuredCount,
                  summary.averageOnTargetCount,
                ));

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  reportDimensionLabel(l10n, summary.dimension),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: HealthReportColors.homeInk,
                  ),
                ),
              ),
              const SizedBox(width: HealthReportSpacing.sm),
              Text(
                hasRate ? l10n.reportDimRate(rate) : l10n.reportValueNone,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: hasRate
                      ? reportRateColor(summary.compliance)
                      : HealthReportColors.homeInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          if (hasRate)
            ReportBar(
              value: summary.compliance,
              color: reportRateColor(summary.compliance),
              background: reportRateSurface(summary.compliance),
            )
          else ...<Widget>[
            const _NoRateTrack(),
            const SizedBox(height: 5),
            Text(
              detail!,
              style: const TextStyle(
                fontSize: 11,
                height: 1.4,
                color: HealthReportColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 不够 14 天时画一条空轨道：明确「还没到给达标率的时候」，不画 0%。
class _NoRateTrack extends StatelessWidget {
  const _NoRateTrack();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 5,
      decoration: BoxDecoration(
        color: HealthReportColors.homeHairline,
        borderRadius: BorderRadius.circular(HealthReportSpacing.radiusFull),
      ),
    );
  }
}
