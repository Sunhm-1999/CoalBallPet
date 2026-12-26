import '../entities/daily_metrics.dart';
import '../entities/daily_metrics_series.dart';
import 'baseline_calculator.dart';

/// 指标详情页需要的周期统计：最近 7 天 / 30 天、月、年、5 周与 21 周。
///
/// 全部按「有记录的天」求日均；缺测不补 0。日历月 / 年用截至今天的同口径，
/// 避免「本月只过了一半」和整月直接比。
final class MetricPeriodStats {
  const MetricPeriodStats({
    required this.last7,
    required this.last30,
    required this.last7Average,
    required this.last30Average,
    required this.thisMonthAverage,
    required this.lastMonthAverage,
    required this.thisYearAverage,
    required this.lastYearAverage,
    required this.last5WeeksAverage,
    required this.prior21WeeksAverage,
    required this.last90DaysAverage,
    required this.prior270DaysAverage,
    required this.last26Weeks,
    required this.monthly12,
  });

  final List<double?> last7;
  final List<double?> last30;
  final double? last7Average;
  final double? last30Average;
  final double? thisMonthAverage;
  final double? lastMonthAverage;
  final double? thisYearAverage;
  final double? lastYearAverage;
  final double? last5WeeksAverage;
  final double? prior21WeeksAverage;
  final double? last90DaysAverage;
  final double? prior270DaysAverage;

  /// 最近 26 周的周均（最早在前，本周最后）；用于半年柱状图。
  final List<double?> last26Weeks;

  /// 最近 12 个自然月的日均（最早在前，当前月最后）。
  final List<double?> monthly12;

  static MetricPeriodStats compute({
    required List<DailyMetrics> records,
    required HealthMetric metric,
    DateTime? today,
  }) {
    final DateTime now = today ?? DateTime.now();
    final DateTime end = DateTime(now.year, now.month, now.day);
    const BaselineCalculator calculator = BaselineCalculator();

    final List<double?> last7 = <double?>[
      for (final (DateTime _, double? value) in metricSeries(
        records,
        metric,
        7,
        today: end,
      ))
        value,
    ];
    final List<double?> last30 = <double?>[
      for (final (DateTime _, double? value) in metricSeries(
        records,
        metric,
        30,
        today: end,
      ))
        value,
    ];

    final DateTime monthStart = DateTime(end.year, end.month);
    final DateTime lastMonthStart = DateTime(end.year, end.month - 1);
    final DateTime lastMonthEnd = _clampDay(
      lastMonthStart.year,
      lastMonthStart.month,
      end.day,
    );
    final DateTime yearStart = DateTime(end.year);
    final DateTime lastYearStart = DateTime(end.year - 1);
    final DateTime lastYearEnd = _clampDay(end.year - 1, end.month, end.day);

    return MetricPeriodStats(
      last7: last7,
      last30: last30,
      last7Average: _average(last7),
      last30Average: _average(last30),
      thisMonthAverage: calculator.periodAverage(
        records,
        metric,
        monthStart,
        end,
      ),
      lastMonthAverage: calculator.periodAverage(
        records,
        metric,
        lastMonthStart,
        lastMonthEnd,
      ),
      thisYearAverage: calculator.periodAverage(
        records,
        metric,
        yearStart,
        end,
      ),
      lastYearAverage: calculator.periodAverage(
        records,
        metric,
        lastYearStart,
        lastYearEnd,
      ),
      last5WeeksAverage: calculator.periodAverage(
        records,
        metric,
        end.subtract(const Duration(days: 34)),
        end,
      ),
      prior21WeeksAverage: calculator.periodAverage(
        records,
        metric,
        end.subtract(const Duration(days: 181)),
        end.subtract(const Duration(days: 35)),
      ),
      last90DaysAverage: calculator.periodAverage(
        records,
        metric,
        end.subtract(const Duration(days: 89)),
        end,
      ),
      prior270DaysAverage: calculator.periodAverage(
        records,
        metric,
        end.subtract(const Duration(days: 359)),
        end.subtract(const Duration(days: 90)),
      ),
      last26Weeks: <double?>[
        for (int i = 25; i >= 0; i--)
          calculator.periodAverage(
            records,
            metric,
            end.subtract(Duration(days: i * 7 + 6)),
            end.subtract(Duration(days: i * 7)),
          ),
      ],
      monthly12: <double?>[
        for (int i = 11; i >= 0; i--)
          calculator.periodAverage(
            records,
            metric,
            DateTime(end.year, end.month - i),
            i == 0
                ? end
                : DateTime(
                    end.year,
                    end.month - i + 1,
                  ).subtract(const Duration(days: 1)),
          ),
      ],
    );
  }

  static double? _average(List<double?> values) {
    final List<double> samples = values.whereType<double>().toList();
    if (samples.isEmpty) return null;
    final double sum = samples.fold(0, (double a, double b) => a + b);
    return sum / samples.length;
  }

  /// 构造上月 / 去年同一天；超出该月天数时取月末。
  static DateTime _clampDay(int year, int month, int day) {
    final int lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, day > lastDay ? lastDay : day);
  }
}
