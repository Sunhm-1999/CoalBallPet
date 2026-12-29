import '../../home/home_models.dart';
import '../domain/health_models.dart';
import '../domain/health_trend_models.dart';
import 'health_repository.dart';

/// 单个健康领域的趋势数据接口。
///
/// 正式接口就绪后替换 [MockHealthDomainTrendRepository] 的注入即可，页面
/// 与图表都只依赖这个接口。一个趋势查询对应详情页里的一个周期柱状图。
abstract interface class HealthDomainTrendRepository {
  Future<HealthDomainTrend> fetchTrend({
    required String petId,
    required HomePetSpecies species,
    double? weightKg,
    required HealthDomain domain,
    required HealthTrendPeriod period,
    required DateTime periodStart,
  });
}

/// 仅用于界面演示的趋势 mock。
///
/// 今日的值直接取 [MockHealthRepository] 给概览的同一份快照，因此卡片主值
/// 与详情页选中今天的数值一致。历史日期按“宠物 + 领域 + 日期”生成确定性
/// 波动，不随时间或页面刷新变化；未来时间桶返回 null，不绘制柱子。
final class MockHealthDomainTrendRepository
    implements HealthDomainTrendRepository {
  MockHealthDomainTrendRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  @override
  Future<HealthDomainTrend> fetchTrend({
    required String petId,
    required HomePetSpecies species,
    double? weightKg,
    required HealthDomain domain,
    required HealthTrendPeriod period,
    required DateTime periodStart,
  }) async {
    final now = _clock();
    final today = _dateOnly(now);
    final start = _periodStartFor(period, periodStart);
    final overview = await MockHealthRepository(
      clock: _clock,
    ).fetchOverview(petId: petId, species: species, weightKg: weightKg);
    final base = _roundValue(domain, _baseValue(overview, domain));
    final cumulative = _isCumulative(domain);

    final points = switch (period) {
      HealthTrendPeriod.day => _dayPoints(
        domain: domain,
        petId: petId,
        day: start,
        today: today,
        now: now,
        baseValue: base,
        cumulative: cumulative,
      ),
      HealthTrendPeriod.week => _dailyPoints(
        domain: domain,
        petId: petId,
        start: start,
        dayCount: 7,
        today: today,
        baseValue: base,
      ),
      HealthTrendPeriod.month => _dailyPoints(
        domain: domain,
        petId: petId,
        start: start,
        dayCount: _daysInMonth(start.year, start.month),
        today: today,
        baseValue: base,
      ),
      HealthTrendPeriod.year => _yearPoints(
        domain: domain,
        petId: petId,
        year: start.year,
        today: today,
        baseValue: base,
      ),
    };

    return HealthDomainTrend(
      period: period,
      anchor: start,
      points: List<HealthTrendPoint>.unmodifiable(points),
      cumulative: cumulative,
    );
  }

  double _baseValue(HealthOverview overview, HealthDomain domain) =>
      switch (domain) {
        HealthDomain.exercise => overview.exercise.distanceKm,
        HealthDomain.feeding => overview.feeding.foodGrams,
        HealthDomain.sleep => overview.sleep.durationMinutes / 60,
        HealthDomain.weight => overview.weight.weightKg,
        HealthDomain.temperature => overview.temperature.celsius,
        HealthDomain.toilet => overview.toilet.boxUses.toDouble(),
        HealthDomain.camera => overview.camera.vocalizations.toDouble(),
        HealthDomain.gait => overview.gait.symmetryPercent.toDouble(),
      };

  bool _isCumulative(HealthDomain domain) => switch (domain) {
    HealthDomain.exercise ||
    HealthDomain.feeding ||
    HealthDomain.sleep ||
    HealthDomain.toilet ||
    HealthDomain.camera => true,
    HealthDomain.weight ||
    HealthDomain.temperature ||
    HealthDomain.gait => false,
  };

  List<HealthTrendPoint> _dailyPoints({
    required HealthDomain domain,
    required String petId,
    required DateTime start,
    required int dayCount,
    required DateTime today,
    required double baseValue,
  }) {
    return <HealthTrendPoint>[
      for (var index = 0; index < dayCount; index++)
        _dailyPoint(
          domain: domain,
          petId: petId,
          date: _addDays(start, index),
          today: today,
          baseValue: baseValue,
        ),
    ];
  }

  HealthTrendPoint _dailyPoint({
    required HealthDomain domain,
    required String petId,
    required DateTime date,
    required DateTime today,
    required double baseValue,
  }) {
    return HealthTrendPoint(
      start: date,
      value: _dailyValue(
        domain: domain,
        petId: petId,
        date: date,
        today: today,
        baseValue: baseValue,
      ),
    );
  }

  double? _dailyValue({
    required HealthDomain domain,
    required String petId,
    required DateTime date,
    required DateTime today,
    required double baseValue,
  }) {
    if (date.isAfter(today)) return null;
    if (_sameDay(date, today)) return baseValue;
    return _roundValue(
      domain,
      baseValue * _dailyFactor(domain: domain, petId: petId, date: date),
    );
  }

  List<HealthTrendPoint> _dayPoints({
    required HealthDomain domain,
    required String petId,
    required DateTime day,
    required DateTime today,
    required DateTime now,
    required double baseValue,
    required bool cumulative,
  }) {
    final elapsedHours = day.isAfter(today)
        ? -1
        : (_sameDay(day, today) ? now.hour : 23);
    final points = <HealthTrendPoint>[];
    final weights = cumulative ? _hourlyWeights(domain) : null;
    final totalWeight = weights == null || elapsedHours < 0
        ? 0.0
        : _sum(weights.take(elapsedHours + 1));

    final deviations = <double>[];
    if (!cumulative && elapsedHours >= 0) {
      for (var hour = 0; hour <= elapsedHours; hour++) {
        deviations.add(
          _unitNoise('$petId|${domain.name}|${_dayKey(day)}|$hour') - 0.5,
        );
      }
    }
    final meanDeviation = deviations.isEmpty
        ? 0.0
        : _sum(deviations) / deviations.length;
    final amplitude = switch (domain) {
      HealthDomain.weight => 0.08,
      HealthDomain.temperature => 0.12,
      HealthDomain.gait => 1.6,
      _ => 0.0,
    };

    for (var hour = 0; hour < 24; hour++) {
      final start = DateTime(day.year, day.month, day.day, hour);
      final hasData = elapsedHours >= 0 && hour <= elapsedHours;
      double? value;
      if (hasData && cumulative && weights != null && totalWeight > 0) {
        value = baseValue * weights[hour] / totalWeight;
      } else if (hasData) {
        value = baseValue + (deviations[hour] - meanDeviation) * 2 * amplitude;
      }
      points.add(HealthTrendPoint(start: start, value: value));
    }
    return points;
  }

  List<HealthTrendPoint> _yearPoints({
    required HealthDomain domain,
    required String petId,
    required int year,
    required DateTime today,
    required double baseValue,
  }) {
    final points = <HealthTrendPoint>[];
    for (var month = 1; month <= 12; month++) {
      final monthStart = DateTime(year, month);
      if (monthStart.isAfter(today)) {
        points.add(HealthTrendPoint(start: monthStart, value: null));
        continue;
      }
      final lastDay = year == today.year && month == today.month
          ? today.day
          : _daysInMonth(year, month);
      var sum = 0.0;
      var count = 0;
      for (var day = 1; day <= lastDay; day++) {
        final value = _dailyValue(
          domain: domain,
          petId: petId,
          date: DateTime(year, month, day),
          today: today,
          baseValue: baseValue,
        );
        if (value == null) continue;
        sum += value;
        count++;
      }
      points.add(
        HealthTrendPoint(
          start: monthStart,
          value: count == 0 ? null : sum / count,
        ),
      );
    }
    return points;
  }

  /// 日内累计量的小时分布权重。
  ///
  /// 只影响 mock 的形状：运动早晚各一峰、进食集中在饭点、睡眠集中在夜间和
  /// 午后、如厕/叫声分散在活动时段。权重会按当天已经过去的小时归一化。
  List<double> _hourlyWeights(HealthDomain domain) {
    final weights = List<double>.filled(24, 0.15);
    void addBump(int center, double amplitude, int width) {
      for (var hour = 0; hour < 24; hour++) {
        final distance = (hour - center).abs();
        if (distance > width) continue;
        weights[hour] += amplitude * (1 - distance / (width + 1));
      }
    }

    switch (domain) {
      case HealthDomain.exercise:
        addBump(8, 1.4, 2);
        addBump(12, 0.5, 1);
        addBump(18, 1.5, 2);
      case HealthDomain.feeding:
        addBump(7, 1.5, 1);
        addBump(12, 1.7, 1);
        addBump(18, 1.6, 1);
        addBump(21, 0.9, 1);
      case HealthDomain.sleep:
        for (var hour = 0; hour < 24; hour++) {
          weights[hour] = hour < 7 || hour >= 22
              ? 1.7
              : (hour >= 12 && hour <= 15 ? 0.9 : 0.25);
        }
      case HealthDomain.toilet:
        addBump(7, 1.2, 1);
        addBump(12, 0.9, 1);
        addBump(19, 1.1, 1);
        addBump(23, 0.7, 1);
      case HealthDomain.camera:
        addBump(9, 1.3, 2);
        addBump(16, 1.4, 2);
        addBump(19, 0.7, 1);
      case HealthDomain.weight || HealthDomain.temperature || HealthDomain.gait:
        break;
    }
    return weights;
  }

  double _dailyFactor({
    required HealthDomain domain,
    required String petId,
    required DateTime date,
  }) {
    final noise = _unitNoise(
      '$petId|${domain.name}|${date.year}-${date.month}-${date.day}',
    );
    final bounds = switch (domain) {
      HealthDomain.exercise => (0.70, 1.30),
      HealthDomain.feeding => (0.80, 1.20),
      HealthDomain.sleep => (0.86, 1.14),
      HealthDomain.weight => (0.96, 1.04),
      HealthDomain.temperature => (0.995, 1.005),
      HealthDomain.toilet => (0.55, 1.45),
      HealthDomain.camera => (0.50, 1.50),
      HealthDomain.gait => (0.94, 1.04),
    };
    return bounds.$1 + (bounds.$2 - bounds.$1) * noise;
  }

  double _roundValue(HealthDomain domain, double value) => switch (domain) {
    HealthDomain.exercise ||
    HealthDomain.feeding ||
    HealthDomain.sleep ||
    HealthDomain.weight ||
    HealthDomain.temperature => (value * 10).round() / 10,
    HealthDomain.toilet ||
    HealthDomain.camera ||
    HealthDomain.gait => value.roundToDouble(),
  };

  double _unitNoise(String input) {
    var hash = 0x811c9dc5;
    for (final code in input.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return (hash & 0xffffff) / 0xffffff;
  }

  double _sum(Iterable<double> values) {
    var sum = 0.0;
    for (final value in values) {
      sum += value;
    }
    return sum;
  }

  DateTime _periodStartFor(HealthTrendPeriod period, DateTime date) {
    final day = _dateOnly(date);
    return switch (period) {
      HealthTrendPeriod.day => day,
      HealthTrendPeriod.week => _addDays(day, -(day.weekday - 1)),
      HealthTrendPeriod.month => DateTime(day.year, day.month),
      HealthTrendPeriod.year => DateTime(day.year),
    };
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime _addDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _dayKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  int _daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;
}
