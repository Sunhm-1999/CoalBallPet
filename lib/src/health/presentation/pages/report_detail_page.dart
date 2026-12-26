import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../widgets/health_page_chrome.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/health_finding.dart';
import '../../domain/entities/health_report.dart';
import '../../domain/entities/health_report_request.dart';
import '../../domain/entities/report_analysis.dart';
import '../../domain/entities/report_insights.dart';
import '../providers/health_report_providers.dart';
import '../providers/health_trend_providers.dart';
import '../widgets/report_analysis_card.dart';
import '../widgets/report_conclusion_card.dart';
import '../widgets/report_focus_card.dart';
import '../widgets/report_overview_card.dart';
import '../widgets/report_shell.dart';
import '../widgets/report_span_chips.dart';
import 'report_events_page.dart';
import 'report_metric_page.dart';

/// 报告详情：4 张卡——结论 / 关注项 / 全貌 / 分析与建议。
///
/// 跨度切换在页头（原来藏在报告中心的设计阶段入口里）；报告内的点击一律走
/// 报告自己的二级页（分项 / 事件），不回健康页，保证用户始终在「这段时间」
/// 的语境里。
class ReportDetailPage extends ConsumerStatefulWidget {
  const ReportDetailPage({super.key, required this.request});

  final HealthReportRequest request;

  @override
  ConsumerState<ReportDetailPage> createState() => _ReportDetailPageState();
}

class _ReportDetailPageState extends ConsumerState<ReportDetailPage> {
  late HealthReportRequest _request = widget.request;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int recordedDays = ref.watch(healthRecordedDaysProvider);
    return Theme(
      data: HealthReportTheme.welcome,
      child: HealthPageScaffold(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              HealthBackHeader(title: l10n.reportTitle),
              ReportSpanChips(
                recordedDays: recordedDays,
                currentWindow: ReportWindow.fromDays(_request.dayCount),
                onSelect: _selectWindow,
              ),
              Expanded(
                child: _ReportBody(
                  request: _request,
                  report: ref.watch(healthReportProvider(_request)),
                  analysis: ref.watch(healthReportAnalysisProvider(_request)),
                  onRetry: _retry,
                  onRecord: _backToHome,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _retry() {
    ref.invalidate(healthReportProvider(_request));
    ref.invalidate(healthReportAnalysisProvider(_request));
  }

  /// 空态和建议卡共用：回到首页壳，用户从那里记今天的数据。
  void _backToHome() {
    Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
  }

  /// 换跨度：周期跟着 `periodEnd` 向前推，请求变更后 provider 自动重算。
  ///
  /// 「全部」回到第一天记录，不用记录天数倒推（数据有缺口时会漏掉最早几天）。
  void _selectWindow(ReportWindow? window) {
    final DateTime end = widget.request.periodEnd;
    if (window == null) {
      final DateTime? first = ref.read(healthFirstRecordDateProvider);
      setState(() {
        _request = _request.copyWith(
          periodStart: first != null && first.isBefore(end) ? first : end,
          periodEnd: end,
          kind: ReportKind.stage,
        );
      });
      return;
    }
    setState(() {
      _request = _request.copyWith(
        periodStart: end.subtract(Duration(days: window.days - 1)),
        periodEnd: end,
        kind: window.days >= 365 ? ReportKind.annual : ReportKind.stage,
      );
    });
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({
    required this.request,
    required this.report,
    required this.analysis,
    required this.onRetry,
    required this.onRecord,
  });

  final HealthReportRequest request;
  final AsyncValue<HealthReport> report;
  final AsyncValue<ReportAnalysis> analysis;
  final VoidCallback onRetry;
  final VoidCallback onRecord;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return report.when(
      loading: () =>
          const Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
      error: (Object error, StackTrace stack) =>
          ReportErrorState(message: l10n.reportLoadFailed, onRetry: onRetry),
      data: (HealthReport data) => analysis.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
        error: (Object error, StackTrace stack) =>
            ReportErrorState(message: l10n.reportLoadFailed, onRetry: onRetry),
        data: (ReportAnalysis insights) => insights.recordedDays == 0
            ? _EmptyNote(text: l10n.reportEmptyNoRecords, onRecord: onRecord)
            : _Sections(request: request, report: data, analysis: insights),
      ),
    );
  }
}

class _Sections extends StatelessWidget {
  const _Sections({
    required this.request,
    required this.report,
    required this.analysis,
  });

  final HealthReportRequest request;
  final HealthReport report;
  final ReportAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final ReportSpan span = ReportSpan.fromDays(request.dayCount);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        HealthReportSpacing.pagePadding,
        HealthReportSpacing.sm,
        HealthReportSpacing.pagePadding,
        HealthReportSpacing.xxl,
      ),
      children: <Widget>[
        ReportConclusionCard(
          report: report,
          analysis: analysis,
          span: span,
          devices: request.deviceCount,
        ),
        ReportFocusCard(
          analysis: analysis,
          onOpenHighlight: (ReportHighlight highlight) =>
              _openHighlight(context, highlight),
        ),
        ReportAnalysisCard(analysis: analysis),
        ReportOverviewCard(
          analysis: analysis,
          onOpenMetric: (HealthMetric metric) => _openMetric(context, metric),
          onOpenEvents: () => _openEvents(context),
        ),
      ],
    );
  }

  /// 事件类关注项进事件页（按事件码筛选），指标类进分项解读页。
  void _openHighlight(BuildContext context, ReportHighlight highlight) {
    final FindingCode? code = highlight.event?.code;
    if (code != null) {
      _openEvents(context, code: code);
      return;
    }
    final HealthMetric? metric = highlight.metric;
    if (metric != null) _openMetric(context, metric);
  }

  void _openMetric(BuildContext context, HealthMetric metric) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ReportMetricPage(request: request, metric: metric),
      ),
    );
  }

  void _openEvents(BuildContext context, {FindingCode? code}) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ReportEventsPage(request: request, code: code),
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote({required this.text, required this.onRecord});

  final String text;
  final VoidCallback onRecord;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        HealthReportSpacing.pagePadding,
        HealthReportSpacing.sm,
        HealthReportSpacing.pagePadding,
        HealthReportSpacing.xxl,
      ),
      children: <Widget>[
        ReportSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(
                LucideIcons.chartLine,
                size: 26,
                color: HealthReportColors.textSecondary,
              ),
              const SizedBox(height: HealthReportSpacing.md),
              Text(
                l10n.reportEmptyTitle,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: HealthReportColors.homeInk,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                text,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.6,
                  color: HealthReportColors.reportBody,
                ),
              ),
              const SizedBox(height: HealthReportSpacing.lg),
              ReportPrimaryButton(
                label: l10n.reportAdviceRecordCta,
                onPressed: onRecord,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
