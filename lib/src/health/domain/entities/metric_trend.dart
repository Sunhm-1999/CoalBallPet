/// 健康页单个指标的趋势快照。
///
/// 一次把「日序列 + 个体基线 + 最近 7 天日均」算完，界面只负责画：这样
/// 区间口径只在一个地方定义。
library;

import 'daily_metrics.dart';
import 'health_common.dart';
import 'metric_baseline.dart';

class MetricTrend {
  const MetricTrend({
    required this.metric,
    required this.series,
    required this.baseline,
    required this.window,
    required this.availability,
    this.last7Average,
  });

  final HealthMetric metric;

  /// 近 7 天逐日值；null 表示当天没有记录。
  final List<double?> series;

  /// 个体基线（前 7 天中位数 / MAD，不含今天）。
  final BaselineStats? baseline;

  /// 基线窗口，用于「再 X 天解锁」。
  final BaselineWindow window;

  final DataAvailability availability;

  /// 最近 7 天（含今天）的均值；只用于卡片的一句日均说明。
  final double? last7Average;

  /// 有记录的天数。
  int get recordedDays => series.where((double? value) => value != null).length;

  bool get hasData => recordedDays > 0;

  bool get isReady => availability == DataAvailability.available;
}
