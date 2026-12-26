import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/daily_metrics.dart';
import '../../domain/entities/daily_metrics_series.dart';
import '../../domain/entities/health_common.dart';
import '../../domain/entities/metric_baseline.dart';
import '../../domain/entities/metric_trend.dart';
import '../../domain/services/baseline_calculator.dart';
import 'health_history_provider.dart';

/// 健康页展示的指标，按分签分组。
const List<HealthMetric> sportMetrics = <HealthMetric>[
  HealthMetric.steps,
  HealthMetric.distanceKm,
  HealthMetric.activeMinutes,
  HealthMetric.activityCalories,
  HealthMetric.gaitSymmetry,
];

const List<HealthMetric> dietMetrics = <HealthMetric>[
  HealthMetric.foodGrams,
  HealthMetric.meals,
  HealthMetric.feedingSpeed,
  HealthMetric.waterMl,
];

const List<HealthMetric> sleepMetrics = <HealthMetric>[
  HealthMetric.sleepMinutes,
  HealthMetric.nightAwakeCount,
];

const List<HealthMetric> excretionMetrics = <HealthMetric>[
  HealthMetric.litterCount,
  HealthMetric.litterDurationMinutes,
  HealthMetric.urineClumps,
  HealthMetric.stoolCount,
];

/// 体征：项圈体温 + 手动体重。
const List<HealthMetric> vitalMetrics = <HealthMetric>[
  HealthMetric.bodyTemp,
  HealthMetric.weightKg,
];

/// 摄像头：叫声 / 抓挠 / 呕吐 / 软便。
const List<HealthMetric> cameraMetrics = <HealthMetric>[
  HealthMetric.vocalizationCount,
  HealthMetric.scratchMinutes,
  HealthMetric.vomitCount,
  HealthMetric.looseStoolCount,
];

/// 全部指标（健康页之外再给数据清单与报告用）。
const List<HealthMetric> allHealthMetrics = <HealthMetric>[
  ...sportMetrics,
  ...dietMetrics,
  ...sleepMetrics,
  ...excretionMetrics,
  ...vitalMetrics,
  ...cameraMetrics,
];

/// 每个指标的累计记录天数（全量，不是 7 天窗口）。
final healthRecordedTotalsProvider = Provider<Map<HealthMetric, int>>((
  Ref ref,
) {
  final List<DailyMetrics> records = ref.watch(healthHistoryProvider);
  return <HealthMetric, int>{
    for (final HealthMetric metric in allHealthMetrics)
      metric: records
          .where((DailyMetrics record) => record.valueOf(metric) != null)
          .length,
  };
});

/// 逐指标趋势快照（健康页三签共用）。
final healthMetricTrendsProvider = Provider<List<MetricTrend>>((Ref ref) {
  final List<DailyMetrics> records = ref.watch(healthHistoryProvider);
  const BaselineCalculator calculator = BaselineCalculator();
  final DateTime today = DateTime.now();
  return <MetricTrend>[
    for (final HealthMetric metric in allHealthMetrics)
      _trendFor(calculator, records, metric, today),
  ];
});

/// 有记录的天数（报告入口卡用，避免在健康页写死结论文案）。
final healthRecordedDaysProvider = Provider<int>((Ref ref) {
  final List<DailyMetrics> records = ref.watch(healthHistoryProvider);
  return records.where((DailyMetrics record) => record.hasAnyRecord).length;
});

/// 最早一条记录的日期，用于阶段报告的周期起点；没有记录返回 null。
final healthFirstRecordDateProvider = Provider<DateTime?>((Ref ref) {
  final List<DailyMetrics> records = ref.watch(healthHistoryProvider);
  if (records.isEmpty) return null;
  final DailyMetrics first = records.reduce(
    (DailyMetrics a, DailyMetrics b) => a.date.isBefore(b.date) ? a : b,
  );
  return first.date;
});

MetricTrend _trendFor(
  BaselineCalculator calculator,
  List<DailyMetrics> records,
  HealthMetric metric,
  DateTime today,
) {
  final List<(DateTime, double?)> series = metricSeries(
    records,
    metric,
    7,
    today: today,
  );
  final List<double?> values = <double?>[
    for (final (DateTime _, double? value) in series) value,
  ];
  final BaselineStats? baseline = calculator.forMetric(
    records,
    metric,
    today: today,
  );
  final BaselineWindow window = calculator.windowFor(
    records,
    metric,
    today: today,
  );

  // 有一天数据就展示一天：只有「一天都没有」才算积累中，不能让新用户
  // 整页都是待解锁。
  final bool hasAny = values.any((double? value) => value != null);
  final DataAvailability availability = hasAny
      ? DataAvailability.available
      : DataAvailability.accumulating;

  // 最近 7 天（含今天）的日均；缺测日不补 0，只按有记录的天算。
  final double? last7 = calculator.periodAverage(
    records,
    metric,
    today.subtract(const Duration(days: 6)),
    today,
  );

  return MetricTrend(
    metric: metric,
    series: values,
    baseline: baseline,
    window: window,
    availability: availability,
    last7Average: last7,
  );
}
