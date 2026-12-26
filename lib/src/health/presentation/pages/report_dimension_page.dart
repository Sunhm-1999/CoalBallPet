import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../widgets/health_page_chrome.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/health_report_request.dart';
import '../../domain/entities/report_analysis.dart';
import '../../domain/entities/report_insights.dart';
import '../providers/health_report_providers.dart';
import '../widgets/metric_display.dart';
import '../widgets/report_copy.dart';
import '../widgets/report_shell.dart';
import 'report_metric_page.dart';

/// S2 维度页：这一维所有指标的报告结果 + 一句维度结论。
/// 维度页当前**不再从报告详情页导航**（父卡已有同样的行，多一层空点击）；
/// 保留文件是为了后续「按维度筛选事件」复用，不要再恢复入口。
class ReportDimensionPage extends ConsumerWidget {
  const ReportDimensionPage({
    super.key,
    required this.request,
    required this.dimension,
  });

  final HealthReportRequest request;
  final HealthDimension dimension;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<ReportAnalysis> analysis = ref.watch(
      healthReportAnalysisProvider(request),
    );
    return Theme(
      data: HealthReportTheme.welcome,
      child: HealthPageScaffold(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              HealthBackHeader(title: l10n.reportDimensionPageTitle),
              Expanded(
                child: analysis.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                  error: (Object error, StackTrace stack) => ReportErrorState(
                    message: l10n.reportLoadFailed,
                    onRetry: () =>
                        ref.invalidate(healthReportAnalysisProvider(request)),
                  ),
                  data: (ReportAnalysis data) => _Body(
                    request: request,
                    summary: data.dimensionOf(dimension),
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

class _Body extends StatelessWidget {
  const _Body({required this.request, required this.summary});

  final HealthReportRequest request;
  final DimensionSummary? summary;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final DimensionSummary? data = summary;
    if (data == null || data.audits.isEmpty) {
      return _Scroller(
        children: <Widget>[
          ReportSurface(child: Text(l10n.reportDimNoStandard)),
        ],
      );
    }

    final String name = reportDimensionLabel(l10n, data.dimension);
    final String conclusion = data.hasRate
        ? l10n.reportDimensionConclusion(
            name,
            data.measuredCount,
            data.onTrackCount,
          )
        : l10n.reportDimensionNoRate(MetricAudit.minDaysForVerdict);

    return _Scroller(
      children: <Widget>[
        ReportSurface(
          child: Text(
            conclusion,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.65,
              color: HealthReportColors.homeInk,
            ),
          ),
        ),
        ReportCard(
          title: name,
          children: <Widget>[
            for (int i = 0; i < data.audits.length; i++) ...<Widget>[
              if (i > 0) const ReportDivider(),
              ReportTapRow(
                onTap: () => _openMetric(context, data.audits[i].metric),
                child: _AuditRow(audit: data.audits[i]),
              ),
            ],
          ],
        ),
      ],
    );
  }

  void _openMetric(BuildContext context, HealthMetric metric) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ReportMetricPage(request: request, metric: metric),
      ),
    );
  }
}

class _AuditRow extends StatelessWidget {
  const _AuditRow({required this.audit});

  final MetricAudit audit;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final HealthMetric metric = audit.metric;
    final int rate = (audit.complianceRate * 100).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Icon(metric.icon, size: 14, color: metric.color),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  metric.label(l10n),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: HealthReportColors.homeInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${l10n.reportDimRate(rate)}，'
                  '${l10n.reportCurrentLabel} '
                  '${formatMetricValue(audit.average, metric)} '
                  '${metric.unit(l10n)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: HealthReportColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Scroller extends StatelessWidget {
  const _Scroller({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        HealthReportSpacing.pagePadding,
        HealthReportSpacing.sm,
        HealthReportSpacing.pagePadding,
        HealthReportSpacing.xxl,
      ),
      children: children,
    );
  }
}
