import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/metric_baseline.dart';
import '../../domain/services/breed_standard_resolver.dart';
import '../../domain/services/metric_period_stats.dart';
import '../providers/health_history_provider.dart';
import '../providers/health_report_providers.dart';
import '../widgets/metric_display.dart';
import 'metric_detail_overview_chrome.dart';
import 'metric_detail_overview_summary.dart';
import 'metric_detail_overview_trend.dart';

/// 指标详情：摘要 / 趋势两签（所有指标共用）。
///
/// 摘要 = 每周 / 月度 / 年度；趋势 = 最近 30 天 / 最近半年 / 最近 1 年。
/// 单位、图表类型（柱 / 线）、健康指标由 [HealthMetric] 自己决定。
class MetricDetailOverviewPage extends ConsumerStatefulWidget {
  const MetricDetailOverviewPage({
    super.key,
    required this.metric,
    required this.query,
    this.petName,
  });

  final HealthMetric metric;
  final BreedStandardQuery query;
  final String? petName;

  @override
  ConsumerState<MetricDetailOverviewPage> createState() =>
      _MetricDetailOverviewPageState();
}

enum _DetailTab { summary, trend }

class _MetricDetailOverviewPageState
    extends ConsumerState<MetricDetailOverviewPage> {
  _DetailTab _tab = _DetailTab.summary;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final HealthMetric metric = widget.metric;
    final List<DailyMetrics> records = ref.watch(healthHistoryProvider);
    final MetricPeriodStats stats = MetricPeriodStats.compute(
      records: records,
      metric: metric,
      today: DateTime.now(),
    );
    final MetricStandard? standard = _standardOf(ref);
    final String label = metric.label(l10n);
    final String unit = metric.unit(l10n);
    final String pet = (widget.petName ?? '').trim().isEmpty
        ? l10n.metricDetailPetFallback
        : widget.petName!.trim();

    // 浅色渐变页：状态栏图标必须是深色，否则白压浅绿不可读。
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: HealthReportSystemUi.onLight,
      child: Scaffold(
        backgroundColor: HealthReportColors.surface,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          // AppBar 自己会覆盖状态栏样式：透明底会被推算成「深色背景」→ 白图标。
          systemOverlayStyle: HealthReportSystemUi.onLight,
          title: Text(
            label,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: HealthReportColors.homeInk,
            ),
          ),
        ),
        body: Theme(
          data: HealthReportTheme.welcome,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: HealthReportColors.welcomeBackground,
            ),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                HealthReportSpacing.pagePadding,
                HealthReportSpacing.sm,
                HealthReportSpacing.pagePadding,
                HealthReportSpacing.xxl,
              ),
              children: <Widget>[
                MetricDetailOverviewTabs(
                  index: _tab.index,
                  onChanged: (int value) =>
                      setState(() => _tab = _DetailTab.values[value]),
                ),
                const SizedBox(height: HealthReportSpacing.lg),
                if (_tab == _DetailTab.summary)
                  ..._summary(
                    context,
                    l10n,
                    metric,
                    label,
                    unit,
                    pet,
                    stats,
                    standard,
                  )
                else
                  ..._trend(
                    context,
                    l10n,
                    metric,
                    label,
                    unit,
                    pet,
                    stats,
                    standard,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _summary(
    BuildContext context,
    AppLocalizations l10n,
    HealthMetric metric,
    String label,
    String unit,
    String pet,
    MetricPeriodStats stats,
    MetricStandard? standard,
  ) {
    return <Widget>[
      MetricOverviewSectionTitle(l10n.metricDetailWeeklyTitle),
      MetricOverviewSectionCard(
        child: MetricWeeklyBody(
          metric: metric,
          label: label,
          unit: unit,
          pet: pet,
          stats: stats,
          standard: standard,
        ),
      ),
      const SizedBox(height: HealthReportSpacing.lg),
      MetricOverviewSectionTitle(l10n.metricDetailMonthlyTitle),
      MetricOverviewSectionCard(
        child: MetricCompareBody(
          sentence: _monthSentence(l10n, metric, label, unit, pet, stats),
          currentLabel: l10n.metricDetailThisMonth,
          current: stats.thisMonthAverage,
          previousLabel: l10n.metricDetailLastMonth,
          previous: stats.lastMonthAverage,
          metric: metric,
          unit: unit,
        ),
      ),
      const SizedBox(height: HealthReportSpacing.lg),
      MetricOverviewSectionTitle(l10n.metricDetailYearlyTitle),
      MetricOverviewSectionCard(
        child: MetricCompareBody(
          sentence: _yearSentence(l10n, metric, label, unit, pet, stats),
          currentLabel: l10n.metricDetailThisYear,
          current: stats.thisYearAverage,
          previousLabel: l10n.metricDetailLastYear,
          previous: stats.lastYearAverage,
          metric: metric,
          unit: unit,
        ),
      ),
    ];
  }

  List<Widget> _trend(
    BuildContext context,
    AppLocalizations l10n,
    HealthMetric metric,
    String label,
    String unit,
    String pet,
    MetricPeriodStats stats,
    MetricStandard? standard,
  ) {
    return <Widget>[
      MetricOverviewSectionTitle(l10n.metricDetailLast30Title),
      MetricOverviewSectionCard(
        child: MetricLast30Body(
          metric: metric,
          label: label,
          unit: unit,
          pet: pet,
          stats: stats,
          standard: standard,
        ),
      ),
      const SizedBox(height: HealthReportSpacing.lg),
      MetricOverviewSectionTitle(l10n.metricDetailHalfYearTitle),
      MetricOverviewSectionCard(
        child: MetricHalfYearBody(
          metric: metric,
          label: label,
          unit: unit,
          pet: pet,
          stats: stats,
          standard: standard,
        ),
      ),
      const SizedBox(height: HealthReportSpacing.lg),
      MetricOverviewSectionTitle(l10n.metricDetailOneYearTitle),
      MetricOverviewSectionCard(
        child: MetricLastYearBody(
          metric: metric,
          label: label,
          unit: unit,
          pet: pet,
          stats: stats,
          standard: standard,
        ),
      ),
    ];
  }

  MetricStandard? _standardOf(WidgetRef ref) {
    final BreedStandardResolver? resolver = ref
        .watch(breedStandardResolverProvider)
        .value;
    final HealthMetricName? name = HealthMetricDisplay.standardNameOf(
      widget.metric,
    );
    return resolver == null || name == null
        ? null
        : resolver.resolve(widget.query).standardOf(name);
  }

  static double? _delta(double? current, double? previous) {
    if (current == null || previous == null) return null;
    return current - previous;
  }

  String _monthSentence(
    AppLocalizations l10n,
    HealthMetric metric,
    String label,
    String unit,
    String pet,
    MetricPeriodStats stats,
  ) {
    final double? delta = _delta(
      stats.thisMonthAverage,
      stats.lastMonthAverage,
    );
    if (delta == null) return l10n.metricDetailNoData;
    if (metricValuesLookSame(
      metric,
      stats.thisMonthAverage,
      stats.lastMonthAverage,
    )) {
      return l10n.metricDetailMonthSame(pet, label);
    }
    final String amount = formatMetricValue(delta.abs(), metric);
    return delta > 0
        ? l10n.metricDetailMonthUp(pet, label, amount, unit)
        : l10n.metricDetailMonthDown(pet, label, amount, unit);
  }

  String _yearSentence(
    AppLocalizations l10n,
    HealthMetric metric,
    String label,
    String unit,
    String pet,
    MetricPeriodStats stats,
  ) {
    final double? delta = _delta(stats.thisYearAverage, stats.lastYearAverage);
    if (delta == null) return l10n.metricDetailNoData;
    if (metricValuesLookSame(
      metric,
      stats.thisYearAverage,
      stats.lastYearAverage,
    )) {
      return l10n.metricDetailYearSame(pet, label);
    }
    final String amount = formatMetricValue(delta.abs(), metric);
    return delta > 0
        ? l10n.metricDetailYearUp(pet, label, amount, unit)
        : l10n.metricDetailYearDown(pet, label, amount, unit);
  }
}
