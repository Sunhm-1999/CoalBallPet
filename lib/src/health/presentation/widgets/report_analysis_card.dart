import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/report_analysis.dart';
import 'report_analysis_copy.dart';
import 'report_shell.dart';

/// ③ 分析与建议：先结合达标率和异常给一段判断，再给 1–3 条动作。
///
/// 报告不是录入入口，所以这里不再放「去记录今天」主按钮；每条建议都能在
/// 上面找到依据，避免「注意休息」这类不可执行的句子。
class ReportAnalysisCard extends StatelessWidget {
  const ReportAnalysisCard({super.key, required this.analysis});

  final ReportAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ReportNarrative narrative = buildReportNarrative(l10n, analysis);
    return ReportCard(
      title: l10n.reportCardAnalysis,
      children: <Widget>[
        Text(
          narrative.analysis,
          style: const TextStyle(
            fontSize: 12.5,
            height: 1.7,
            color: HealthReportColors.reportBody,
          ),
        ),
        const ReportDivider(),
        Text(
          l10n.reportAdviceSection,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: HealthReportColors.homeInk,
          ),
        ),
        const SizedBox(height: HealthReportSpacing.sm),
        _AdviceList(lines: narrative.advice),
      ],
    );
  }
}

/// 编号建议列表：每条动词开头，序号用强调色。
class _AdviceList extends StatelessWidget {
  const _AdviceList({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    // 只有一条建议时不编号：单个「1.」像被截断的清单。
    final bool numbered = lines.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < lines.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: HealthReportSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (numbered)
                Text(
                  '${i + 1}. ',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: HealthReportColors.homeInk,
                  ),
                ),
              Expanded(
                child: Text(
                  lines[i],
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.6,
                    color: HealthReportColors.reportBody,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
