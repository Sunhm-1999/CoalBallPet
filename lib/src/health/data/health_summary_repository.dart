import '../../home/home_models.dart';
import '../domain/health_summary_models.dart';

/// 健康摘要的独立数据接口。
///
/// 摘要与今日概览接口分开取数：概览给今日快照，
/// 摘要给周期日均对比，二者互不依赖。正式接口接入时替换
/// `healthSummaryRepositoryProvider` 的实现即可。
abstract interface class HealthSummaryRepository {
  Future<HealthSummary> fetchSummary({
    required String petId,
    required HomePetSpecies species,
    DateTime? historyStartedAt,
  });
}

/// 独立健康摘要 mock。
///
/// 只用于界面演示：按宠物数据历史选择比较周期，并返回一组与今日概览无关的
/// 周期日均数据。[historyStartedAt] 缺失或晚于当前时间时按最短历史处理，
/// 至少给出“对比上周”，不会伪造更长的历史。
final class MockHealthSummaryRepository implements HealthSummaryRepository {
  MockHealthSummaryRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  static const _weekChanges = <double>[-2.4, 6.8, 3.1, -1.8, 4.6];
  static const _monthChanges = <double>[4.2, -3.6, 2.8, 5.1, -2.2];
  static const _yearChanges = <double>[9.5, -6.4, 5.4, 8.1, 3.7];

  @override
  Future<HealthSummary> fetchSummary({
    required String petId,
    required HomePetSpecies species,
    DateTime? historyStartedAt,
  }) async {
    final now = _clock();
    final period = _periodFor(now: now, historyStartedAt: historyStartedAt);
    final offset = _petOffset(petId);
    final base = species == HomePetSpecies.dog
        ? const <double>[66, 5230, 186, 540, 486]
        : const <double>[32, 1840, 92, 320, 612];
    final periodScale = switch (period) {
      HealthSummaryPeriod.week => 0.96,
      HealthSummaryPeriod.month => 0.98,
      HealthSummaryPeriod.year => 1.0,
    };
    final changes = switch (period) {
      HealthSummaryPeriod.week => _weekChanges,
      HealthSummaryPeriod.month => _monthChanges,
      HealthSummaryPeriod.year => _yearChanges,
    };
    final petScale = 0.94 + offset * 0.03;

    final metrics = <HealthSummaryMetric>[
      for (var i = 0; i < base.length; i++)
        _metric(
          kind: HealthSummaryMetricKind.values[i],
          current: base[i] * periodScale * petScale,
          changePercent: changes[i] + (offset - 2) * 0.9,
        ),
    ];

    return HealthSummary(
      period: period,
      metrics: List<HealthSummaryMetric>.unmodifiable(metrics),
    );
  }

  HealthSummaryMetric _metric({
    required HealthSummaryMetricKind kind,
    required double current,
    required double changePercent,
  }) {
    final previous = changePercent == 0
        ? current
        : current / (1 + changePercent / 100);
    return HealthSummaryMetric(
      kind: kind,
      current: current,
      previous: previous,
    );
  }

  /// 数据历史决定比较基线：最短看上周，超过两个月看上月，满一年看去年同期。
  HealthSummaryPeriod _periodFor({
    required DateTime now,
    required DateTime? historyStartedAt,
  }) {
    if (historyStartedAt == null) return HealthSummaryPeriod.week;
    final started = historyStartedAt.toLocal();
    final current = now.toLocal();
    final yearBoundary = _addMonths(started, 12);
    if (!current.isBefore(yearBoundary)) return HealthSummaryPeriod.year;
    final twoMonthBoundary = _addMonths(started, 2);
    if (current.isAfter(twoMonthBoundary)) return HealthSummaryPeriod.month;
    return HealthSummaryPeriod.week;
  }

  DateTime _addMonths(DateTime at, int months) => DateTime(
    at.year,
    at.month + months,
    at.day,
    at.hour,
    at.minute,
    at.second,
    at.millisecond,
    at.microsecond,
  );

  int _petOffset(String petId) {
    var hash = 0;
    for (final code in petId.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    return hash % 5;
  }
}
