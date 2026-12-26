import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_report_tokens.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/health_common.dart';
import '../../domain/entities/metric_trend.dart';
import '../../domain/entities/metric_baseline.dart';
import '../../domain/services/breed_standard_resolver.dart';
import '../../domain/services/goal_resolver.dart';
import '../providers/health_report_providers.dart';
import '../widgets/metric_display.dart' as display;
import 'metric_detail_page.dart';
import '../providers/health_trend_providers.dart';
import '../widgets/daily_goal_sheet.dart';
import '../widgets/locked_metric_card.dart';
import '../widgets/trend_metric_card.dart';
import '../../../pages/device_add_flow_page.dart';
import '../../../home/home_models.dart';
import 'health_dimension_tabs.dart';
import '../widgets/health_source_entry.dart';
import '../widgets/weight_record_sheet.dart';
import '../providers/health_pet_provider.dart';
import '../widgets/health_record_sheet.dart';

/// 健康页数据区：运动 / 饮食 / 睡眠三个分签。
///
/// 本页只回答「变了没有、变了多少」：7 天趋势 + 个体基线带 + 异常点标红 +
/// 周对周对比。结论与「需关注」只在报告里出现（评审会七·6）。
class HealthDataSection extends ConsumerStatefulWidget {
  const HealthDataSection({super.key});

  @override
  ConsumerState<HealthDataSection> createState() => _HealthDataSectionState();
}

class _HealthDataSectionState extends ConsumerState<HealthDataSection> {
  int _tab = 0;

  List<HealthMetric> get _metrics => switch (_tab) {
    1 => dietMetrics,
    2 => sleepMetrics,
    3 => excretionMetrics,
    4 => vitalMetrics,
    5 => cameraMetrics,
    _ => sportMetrics,
  };

  /// 有手动录入入口的指标才给「+」，其余（步态、如厕、摄像头、体温）只做展示。
  /// 体重是用户自己量的，走单独的小弹层写入当天记录。
  bool _canRecord(HealthMetric metric) =>
      metric.isActivity ||
      metric.isIntake ||
      metric.isSleep ||
      metric == HealthMetric.waterMl ||
      metric == HealthMetric.weightKg;

  MetricStandard? _standardOf(BreedStandard? standard, HealthMetric metric) {
    if (standard == null) return null;
    final HealthMetricName? name = display.HealthMetricDisplay.standardNameOf(
      metric,
    );
    if (name == null) return null;
    return standard.standardOf(name);
  }

  BreedStandardQuery _queryOf(HomePet? profile) {
    final fields = healthQueryOf(profile);
    return BreedStandardQuery(
      species: fields.species,
      ageStage: HealthAgeStage.fromAgeYears(fields.ageYears),
      breedName: fields.breedName,
      weightKg: fields.weightKg,
    );
  }

  /// 分项详情：报告给结论，这里给依据。
  void _openDetail(MetricTrend trend, HomePet? profile) {
    final BreedStandardQuery query = _queryOf(profile);
    final HealthMetric metric = trend.metric;
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MetricDetailPage(
          metric: metric,
          query: query,
          petName: profile?.name,
        ),
      ),
    );
  }

  /// 记录入口放二级页面右上角「+」，一级页面只做展示（评审会七·7）。
  void _openRecord(HealthMetric metric) {
    if (metric == HealthMetric.weightKg) {
      unawaited(showWeightRecordSheet(context));
      return;
    }
    unawaited(showHealthRecordSheet(context, metric: metric));
  }

  /// 如厕 / 体征 / 摄像头的数据来源与真实入口；其余分签不出现。
  Widget? _sourceEntry(AppLocalizations l10n) {
    void openAddDevice() {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => const DeviceAddFlowPage()),
      );
    }

    return switch (_tab) {
      3 => HealthSourceEntry(
        icon: LucideIcons.brushCleaning,
        text: l10n.healthSourceLitter,
        actionLabel: l10n.deviceHomeAddDevice,
        onAction: openAddDevice,
      ),
      4 => HealthSourceEntry(
        icon: LucideIcons.weight,
        text: l10n.healthSourceVitals,
        actionLabel: l10n.metricDetailRecord,
        onAction: () => unawaited(showWeightRecordSheet(context)),
      ),
      5 => HealthSourceEntry(
        icon: LucideIcons.video,
        text: l10n.healthSourceCamera,
        actionLabel: l10n.deviceHomeAddDevice,
        onAction: openAddDevice,
      ),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<MetricTrend> trends = ref.watch(healthMetricTrendsProvider);
    final HomePet? profile = ref.watch(healthPetProvider);
    final BreedStandardResolver? resolver = ref
        .watch(breedStandardResolverProvider)
        .value;
    final BreedStandard? standard = resolver?.resolve(_queryOf(profile));
    final List<HealthMetric> metrics = _metrics;

    // 有一天就展示一天；只有完全没数据才进「待解锁」。
    final List<MetricTrend> ready = <MetricTrend>[
      for (final MetricTrend trend in trends)
        if (metrics.contains(trend.metric) && trend.hasData) trend,
    ];
    final List<MetricTrend> locked = <MetricTrend>[
      for (final MetricTrend trend in trends)
        if (metrics.contains(trend.metric) && !trend.hasData) trend,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        HealthDimensionTabs(
          labels: <String>[
            l10n.healthTrendTabSport,
            l10n.healthTrendTabDiet,
            l10n.healthTrendTabSleep,
            l10n.healthTrendTabExcretion,
            l10n.healthTrendTabVitals,
            l10n.healthTrendTabCamera,
          ],
          index: _tab,
          onChanged: (int value) => setState(() => _tab = value),
        ),
        const SizedBox(height: 12),
        if (_sourceEntry(l10n) case final Widget entry) entry,
        for (final MetricTrend trend in ready) ...<Widget>[
          TrendMetricCard(
            trend: trend,
            standard: _standardOf(standard, trend.metric),
            petName: profile?.name,
            onTap: () => _openDetail(trend, profile),
          ),
          const SizedBox(height: 10),
        ],
        if (metrics.any(goalMetrics.contains))
          _GoalEntry(
            onTap: standard == null
                ? null
                : () => showDailyGoalSheet(
                    context,
                    metrics: goalMetrics,
                    standard: standard,
                  ),
          ),
        if (locked.isNotEmpty) ...<Widget>[
          const SizedBox(height: 2),
          Text(
            l10n.healthTrendLockedGroup,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: HealthReportColors.homeInk,
            ),
          ),
          const SizedBox(height: 8),
          for (final MetricTrend trend in locked) ...<Widget>[
            LockedMetricCard(
              trend: trend,
              onTap: _canRecord(trend.metric)
                  ? () => _openRecord(trend.metric)
                  : null,
              actionLabel: _canRecord(trend.metric)
                  ? l10n.metricDetailRecord
                  : null,
            ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}

/// 分签底部的「健康目标」入口：一次改完 6 项。
class _GoalEntry extends StatelessWidget {
  const _GoalEntry({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(top: 6, bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: HealthReportColors.homeCard,
          borderRadius: BorderRadius.circular(HealthReportSpacing.radiusLg),
          border: Border.all(color: HealthReportColors.homeHairline),
        ),
        child: Row(
          children: <Widget>[
            const Icon(
              LucideIcons.flag,
              size: 16,
              color: HealthReportColors.homeInk,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.dailyGoalEntry,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: HealthReportColors.homeInk,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.dailyGoalEntrySub,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: HealthReportColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              LucideIcons.chevronRight,
              size: 18,
              color: HealthReportColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
