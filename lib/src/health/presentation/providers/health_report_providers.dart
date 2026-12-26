import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/pet_baseline_local_data_source.dart';
import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/health_common.dart';
import '../../domain/entities/health_finding.dart';
import '../../domain/entities/health_report.dart';
import '../../domain/entities/health_report_request.dart';
import '../../domain/entities/metric_baseline.dart';
import '../../domain/entities/pet_baseline_catalog.dart';
import '../../domain/entities/report_analysis.dart';
import '../../domain/services/breed_standard_resolver.dart';
import '../../domain/services/finding_builder.dart';
import '../../domain/services/report_analyzer.dart';
import '../../domain/services/report_index.dart';
import '../../domain/services/report_insight_builder.dart';
import 'health_history_provider.dart';

/// 品种标准表（随包发布的只读资源）。
final petBaselineCatalogProvider = FutureProvider<PetBaselineCatalog>(
  (Ref ref) => const PetBaselineLocalDataSource().load(),
);

/// 品种标准解析器。
final breedStandardResolverProvider = FutureProvider<BreedStandardResolver>(
  (Ref ref) async =>
      BreedStandardResolver(await ref.watch(petBaselineCatalogProvider.future)),
);

/// 逐日记录的查表索引：报告要在 730 天上做逐日遍历，不能天天线性查找。
final healthReportIndexProvider = Provider<ReportIndex>(
  (Ref ref) => ReportIndex(ref.watch(healthHistoryProvider)),
);

/// 今日发现（今日页状态卡用）。
final todayFindingsProvider =
    Provider.family<List<HealthFinding>, HealthReportRequest>((
      Ref ref,
      HealthReportRequest request,
    ) {
      final List<DailyMetrics> records = ref.watch(healthHistoryProvider);
      final ReportIndex index = ReportIndex(records);
      final ReportCoverage coverage = _coverage(
        index,
        request,
        _endOf(request),
      );
      return const FindingBuilder().build(
        records: records,
        today: request.anchor,
        confidence: _confidenceOf(coverage, request.deviceCount),
      );
    });

/// 报告的分析层：达标率、持续未达标、异常事件、环比、关注项、维度、时间桶。
final healthReportAnalysisProvider =
    FutureProvider.family<ReportAnalysis, HealthReportRequest>((
      Ref ref,
      HealthReportRequest request,
    ) async {
      final BreedStandardResolver resolver = await ref.watch(
        breedStandardResolverProvider.future,
      );
      // 传全量记录：周期第一天也要能回看前 7 天基线，否则短跨度报告的
      // 前一周会被判成「基线不足」。
      final List<DailyMetrics> records = ref.watch(healthHistoryProvider);
      final BreedStandard standard = resolver.resolve(_queryOf(request));
      return const ReportAnalyzer().analyze(
        records: records,
        start: request.periodStart,
        end: _endOf(request),
        standard: standard,
      );
    });

/// 一份完整报告。
final healthReportProvider =
    FutureProvider.family<HealthReport, HealthReportRequest>((
      Ref ref,
      HealthReportRequest request,
    ) async {
      final BreedStandardResolver resolver = await ref.watch(
        breedStandardResolverProvider.future,
      );
      final List<DailyMetrics> records = ref.watch(healthHistoryProvider);
      final ReportIndex index = ref.watch(healthReportIndexProvider);
      final BreedStandard standard = resolver.resolve(_queryOf(request));
      final DateTime end = _endOf(request);
      final ReportCoverage coverage = _coverage(index, request, end);

      final List<MetricComparison> comparisons = <MetricComparison>[
        for (final HealthMetric metric in _reportedMetrics)
          _comparison(
            index: index,
            request: request,
            standard: standard,
            metric: metric,
            end: end,
          ),
      ];

      return HealthReport(
        period: ReportPeriod(
          kind: request.kind,
          start: request.periodStart,
          end: request.periodEnd,
        ),
        coverage: coverage,
        findings: const FindingBuilder().build(
          records: records,
          today: request.anchor,
          confidence: _confidenceOf(coverage, request.deviceCount),
          standard: standard,
        ),
        comparisons: comparisons,
        standard: standard,
        confidence: _confidenceOf(coverage, request.deviceCount),
        generatedAt: DateTime.now(),
      );
    });

/// 报告二级页要的单指标结果：达标率 + 基线 + 环比 + 分桶序列。
typedef ReportMetricQuery = ({
  HealthReportRequest request,
  HealthMetric metric,
});

final reportMetricResultProvider =
    FutureProvider.family<MetricPeriodResult, ReportMetricQuery>((
      Ref ref,
      ReportMetricQuery query,
    ) async {
      final HealthReportRequest request = query.request;
      final HealthMetric metric = query.metric;
      final BreedStandardResolver resolver = await ref.watch(
        breedStandardResolverProvider.future,
      );
      final ReportIndex index = ref.watch(healthReportIndexProvider);
      final ReportAnalysis analysis = await ref.watch(
        healthReportAnalysisProvider(request).future,
      );
      final BreedStandard standard = resolver.resolve(_queryOf(request));
      final DateTime end = _endOf(request);
      final ReportSpan span = ReportSpan.fromDays(request.dayCount);

      return MetricPeriodResult(
        metric: metric,
        audit: analysis.auditOf(metric),
        standard: standardFor(standard, metric),
        // 基线窗取报告期之前 7 天，不落在报告期内。
        baselineMedian: index.baseline(metric, request.periodStart)?.median,
        changeRate: _deltaOf(analysis.deltas, metric),
        series: buildBucketSeries(
          index: index,
          metric: metric,
          from: request.periodStart,
          to: end,
          bucketDays: span.bucketDays,
          standard: standardFor(standard, metric),
        ),
      );
    });

/// 报告里固定展示的指标。
const List<HealthMetric> _reportedMetrics = <HealthMetric>[
  HealthMetric.activeMinutes,
  HealthMetric.activityCalories,
  HealthMetric.foodGrams,
  HealthMetric.feedingSpeed,
  HealthMetric.waterMl,
  HealthMetric.sleepMinutes,
  HealthMetric.gaitSymmetry,
  HealthMetric.litterCount,
  HealthMetric.urineClumps,
  HealthMetric.steps,
  HealthMetric.bodyTemp,
  HealthMetric.weightKg,
];

BreedStandardQuery _queryOf(HealthReportRequest request) => BreedStandardQuery(
  species: request.species,
  ageStage: request.ageStage,
  breedName: request.breedName,
  weightKg: request.weightKg,
);

DateTime _endOf(HealthReportRequest request) =>
    request.periodEnd.isAfter(request.anchor)
    ? request.anchor
    : request.periodEnd;

double? _deltaOf(List<PeriodDelta> deltas, HealthMetric metric) {
  for (final PeriodDelta delta in deltas) {
    if (delta.metric == metric) return delta.changeRate;
  }
  return null;
}

/// 置信度 = f(覆盖度, 设备数)：只看设备数会让「90 天里只有 5 天数据 + 2 台
/// 设备」也显示「高」。
Confidence _confidenceOf(ReportCoverage coverage, int deviceCount) {
  final double ratio = coverage.ratio;
  if (ratio >= 0.7 && deviceCount >= 2) return Confidence.high;
  if (ratio >= 0.4) return Confidence.medium;
  return Confidence.low;
}

MetricComparison _comparison({
  required ReportIndex index,
  required HealthReportRequest request,
  required BreedStandard standard,
  required HealthMetric metric,
  required DateTime end,
}) {
  // 基线窗取报告期之前 7 天（`index.baseline` 取 day 之前 7 天）。
  final BaselineStats? baseline = index.baseline(metric, request.periodStart);
  final double? average = index.average(metric, request.periodStart, end);
  final int samples = index.recordedDays(metric, request.periodStart, end);

  final List<DataGap> gaps = <DataGap>[
    if (baseline == null || !baseline.isReady) DataGap.noBaseline,
    if (request.multiPet && metric.isIntake) DataGap.multiPet,
    if (metric.isIntake && request.weightKg == null) DataGap.missingWeight,
    if (metric == HealthMetric.sleepMinutes) DataGap.unsupportedSensor,
  ];

  // 有样本就算可用；只有一天都没有才标「积累中」。
  final DataAvailability availability = samples > 0
      ? (request.multiPet && metric.isIntake
            ? DataAvailability.estimated
            : DataAvailability.available)
      : DataAvailability.accumulating;

  return MetricComparison(
    metric: metric,
    availability: availability,
    periodAverage: average,
    baseline: baseline,
    standard: standardFor(standard, metric),
    sampleDays: samples,
    gaps: gaps,
  );
}

ReportCoverage _coverage(
  ReportIndex index,
  HealthReportRequest request,
  DateTime end,
) {
  final DateTime start = request.periodStart;
  int covered = 0;
  int estimated = 0;
  for (
    DateTime day = DateTime(start.year, start.month, start.day);
    !day.isAfter(end);
    day = day.add(const Duration(days: 1))
  ) {
    final DailyMetrics? record = index.at(day);
    if (record == null || !record.hasAnyRecord) continue;
    covered++;
    if (record.estimated) estimated++;
  }
  final int total =
      DateTime(
        end.year,
        end.month,
        end.day,
      ).difference(DateTime(start.year, start.month, start.day)).inDays +
      1;

  return ReportCoverage(
    coveredDays: covered,
    totalDays: total,
    gaps: <DataGap>[
      if (covered < total) DataGap.collarOffline,
      if (request.multiPet) DataGap.multiPet,
      if (request.weightKg == null) DataGap.missingWeight,
      if (estimated > 0) DataGap.estimatedIntake,
    ],
  );
}
