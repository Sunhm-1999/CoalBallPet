import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../widgets/health_page_chrome.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/health_report_request.dart';
import '../../domain/entities/report_analysis.dart';
import '../providers/health_report_providers.dart';
import '../widgets/metric_display.dart';
import '../widgets/metric_status_copy.dart';
import '../widgets/report_bucket_bars.dart';
import '../widgets/report_copy.dart';
import '../widgets/report_metric_sections.dart';
import '../widgets/report_shell.dart';

/// S1 报告级指标解读：值 / 参考范围 / 基线 / 分布 / 分桶趋势 / 一句结论。
///
/// 这是报告自己的二级页，**不复用健康页的 MetricDetailPage**：那个页面的语境
/// 是「今天 + 近 7 天 + 记录入口」，会把用户从「这段怎么样」拽回「今天怎么样」。
class ReportMetricPage extends ConsumerWidget {
  const ReportMetricPage({
    super.key,
    required this.request,
    required this.metric,
  });

  final HealthReportRequest request;
  final HealthMetric metric;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<MetricPeriodResult> result = ref.watch(
      reportMetricResultProvider((request: request, metric: metric)),
    );
    return Theme(
      data: HealthReportTheme.welcome,
      child: HealthPageScaffold(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              HealthBackHeader(title: metric.label(l10n)),
              Expanded(
                child: result.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                  error: (Object error, StackTrace stack) => ReportErrorState(
                    message: l10n.reportLoadFailed,
                    onRetry: () => ref.invalidate(
                      reportMetricResultProvider((
                        request: request,
                        metric: metric,
                      )),
                    ),
                  ),
                  data: (MetricPeriodResult data) =>
                      _Body(result: data, request: request),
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
  const _Body({required this.result, required this.request});

  final MetricPeriodResult result;
  final HealthReportRequest request;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final HealthMetric metric = result.metric;
    final MetricAudit? audit = result.audit;
    final ReportSpan span = ReportSpan.fromDays(request.dayCount);

    if (audit == null || audit.recordedDays == 0) {
      return ReportNote(text: l10n.reportMetricNoData);
    }
    final bool shortSample = audit.recordedDays < MetricAudit.minDaysForVerdict;
    final String? note = shortSample
        ? l10n.reportMetricComplianceShort(
            audit.recordedDays,
            MetricAudit.minDaysForVerdict,
          )
        : null;
    final double? changeRate = result.changeRate;
    final String? change =
        !shortSample && changeRate != null && changeRate.abs() >= 0.005
        ? (changeRate > 0
              ? l10n.reportChangeUp((changeRate * 100).abs().round())
              : l10n.reportChangeDown((changeRate * 100).abs().round()))
        : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        HealthReportSpacing.pagePadding,
        HealthReportSpacing.sm,
        HealthReportSpacing.pagePadding,
        HealthReportSpacing.xxl,
      ),
      children: <Widget>[
        ReportCard(
          title: reportRangeLabel(
            l10n,
            request.periodStart,
            request.periodEnd,
            span,
          ),
          trailing: metric.sourceDevice(l10n),
          children: <Widget>[
            ReportFactRow(
              label: l10n.reportCurrentLabel,
              value:
                  '${formatMetricValue(audit.average, metric)} '
                  '${metric.unit(l10n)}',
              emphasize: true,
            ),
            const SizedBox(height: 4),
            ReportFactRow(
              label: l10n.reportBaselineLabel,
              value: _baselineValue(l10n, metric),
            ),
            const SizedBox(height: 4),
            ReportFactRow(
              label: l10n.reportStandardMainLabel,
              value: result.standard == null
                  ? l10n.reportMetricNoStandard
                  : healthRangeValue(l10n, metric, (
                      min: result.standard!.min,
                      max: result.standard!.max,
                    )),
            ),
          ],
        ),
        if (result.standard != null)
          ReportDistributionCard(l10n: l10n, audit: audit, metric: metric),
        if (result.series != null)
          ReportCard(
            title: l10n.reportMetricSeriesTitle(
              reportBucketUnit(l10n, span.bucketDays),
            ),
            children: <Widget>[
              ReportValueBars(
                series: result.series!,
                bucketDays: span.bucketDays,
              ),
              if (result.standard != null) ...<Widget>[
                const SizedBox(height: HealthReportSpacing.xs),
                Text(
                  l10n.reportChangeRhythmHint,
                  style: const TextStyle(
                    fontSize: 10.5,
                    height: 1.5,
                    color: HealthReportColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        if (note != null) ReportNote(text: note),
        if (change != null)
          ReportChangeNote(
            label: l10n.reportChangeVsPrevious,
            change: change,
            color: reportDeltaColor(changeRate),
          ),
      ],
    );
  }

  String _baselineValue(AppLocalizations l10n, HealthMetric metric) {
    final double? baseline = result.baselineMedian;
    if (baseline == null) return l10n.reportValueNone;
    return '${formatMetricValue(baseline, metric)} ${metric.unit(l10n)}';
  }
}
