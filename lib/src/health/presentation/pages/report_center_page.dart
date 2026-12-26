import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../widgets/health_page_chrome.dart';
import '../../domain/entities/health_report.dart';
import '../../domain/entities/health_report_request.dart';
import '../../domain/entities/report_span.dart';
import '../providers/health_report_providers.dart';
import '../providers/health_trend_providers.dart';
import '../widgets/report_center_rows.dart';
import '../widgets/report_shell.dart';
import 'report_detail_page.dart';

/// 报告中心：一份按实际数据跨度自适应的报告 + 生成条件。
///
/// 不再是「设计阶段的四份样张」：没有数据就没有报告，只有「还差几天」；
/// 跨度切换在 [ReportDetailPage] 页头。数据清单入口在健康页，这里不再重复。
class ReportCenterPage extends ConsumerWidget {
  const ReportCenterPage({super.key, required this.request});

  final HealthReportRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int recordedDays = ref.watch(healthRecordedDaysProvider);
    final DateTime end = request.periodEnd;
    // 自适应周期取「第一天记录 → 今天」，不用记录天数倒推：数据有缺口时
    // 倒推会把最早几天挤出窗口。
    final DateTime? first = ref.watch(healthFirstRecordDateProvider);
    final DateTime start = first != null && first.isBefore(end) ? first : end;
    final int periodDays = end.difference(start).inDays + 1;
    final bool reportable = recordedDays >= minDaysForReport;

    final HealthReportRequest adopted = request.copyWith(
      kind: ReportKind.stage,
      periodStart: start,
      periodEnd: end,
    );
    final ReportSpan span = ReportSpan.fromDays(periodDays);
    final AsyncValue<HealthReport> report = ref.watch(
      healthReportProvider(adopted),
    );
    final ReportCoverage? coverage = report.value?.coverage;

    return Theme(
      data: HealthReportTheme.welcome,
      child: HealthPageScaffold(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              HealthBackHeader(title: l10n.reportCenterTitle),
              Expanded(
                child: report.hasError
                    ? ReportErrorState(
                        message: l10n.reportLoadFailed,
                        onRetry: () =>
                            ref.invalidate(healthReportProvider(adopted)),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(
                          HealthReportSpacing.pagePadding,
                          HealthReportSpacing.sm,
                          HealthReportSpacing.pagePadding,
                          HealthReportSpacing.xxl,
                        ),
                        children: <Widget>[
                          ReportEntryCard(
                            // 标题用报告周期：页头已经叫「报告中心」，健康页入口
                            // 已经叫「健康报告」，这里再写一遍标题就是重复。
                            title: reportable
                                ? _periodLabel(l10n, start, end, span)
                                : l10n.reportCenterEmptyTitle,
                            period: reportable
                                ? _coverageLabel(l10n, coverage, recordedDays)
                                : l10n.reportCenterNeedDays(
                                    minDaysForReport - recordedDays,
                                  ),
                            ratio:
                                coverage?.ratio ??
                                (recordedDays / minDaysForReport).clamp(
                                  0.0,
                                  1.0,
                                ),
                            actionLabel: l10n.reportCenterOpen,
                            onTap: reportable
                                ? () => Navigator.of(context).push<void>(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          ReportDetailPage(request: adopted),
                                    ),
                                  )
                                : null,
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 数据完整度：只有一句话，不再同时列「覆盖 A/B」和「累计记录 C」。
  String _coverageLabel(
    AppLocalizations l10n,
    ReportCoverage? coverage,
    int recordedDays,
  ) {
    if (coverage == null) return l10n.reportCenterAdaptive(recordedDays);
    if (coverage.coveredDays >= coverage.totalDays) {
      return l10n.reportCenterFull;
    }
    return l10n.reportCenterCoverage(coverage.coveredDays, coverage.totalDays);
  }

  /// 周期区间：短跨度写到日，长跨度写到月。
  String _periodLabel(
    AppLocalizations l10n,
    DateTime start,
    DateTime end,
    ReportSpan span,
  ) {
    if (span.isSnapshot) {
      return l10n.reportDayRange(start.month, start.day, end.month, end.day);
    }
    return l10n.reportPeriodLabel(start.year, start.month, end.year, end.month);
  }
}
