/// 逐日异常事件的回溯判定。
///
/// 与状态卡同一套阈值：偏低约 2σ 记「留意」；不食、连续两天活动低于平时一半、
/// 连续两天发热记「建议尽快处理」（D7 口径）。报告说「今年异常 5 次」和首页说
/// 「今天不正常」必须来自同一处，所以抽成独立服务。
library;

import '../entities/daily_metrics.dart';
import '../entities/health_common.dart';
import '../entities/health_finding.dart';
import '../entities/metric_baseline.dart';
import '../entities/report_audit.dart';
import 'report_index.dart';

class ReportEventDetector {
  const ReportEventDetector();

  /// 没有品种标准时的体温上限回退值：与健康区间 38.0–39.2 的上限同源。
  ///
  /// 事件判定默认用传入的 `MetricStandard.bodyTemp.max`，只有拿不到标准才用
  /// 这个值——之前固定 39.5 会造出「39.3 分布里有、事件里没有、结论说正常」。
  static const double feverFallbackMax = 39.2;

  /// 抓挠、叫声相对平时的放大倍数与绝对下限。
  static const double spikeRatio = 2;
  static const double scratchFloor = 30;
  static const double vocalizationFloor = 8;

  /// 回溯一个区间内的全部异常事件。
  List<HealthEvent> detect({
    required ReportIndex index,
    required DateTime from,
    required DateTime to,
    double? bodyTempMax,
  }) {
    final double feverLimit = bodyTempMax != null && bodyTempMax > 0
        ? bodyTempMax
        : feverFallbackMax;
    final List<HealthEvent> events = <HealthEvent>[];
    final Map<int, DateTime> lowActivity = <int, DateTime>{};
    final Map<int, DateTime> feverDays = <int, DateTime>{};

    for (
      DateTime day = from;
      !day.isAfter(to);
      day = day.add(const Duration(days: 1))
    ) {
      final DailyMetrics? record = index.at(day);
      if (record == null) continue;

      _activity(index, record, day, events, lowActivity);
      _intake(index, record, day, events);
      _digestive(record, day, events);
      _behavior(index, record, day, events);
      _temperature(record, day, feverDays, feverLimit);

      final int? awake = record.nightAwakeCount;
      if (awake != null && awake >= 4) {
        events.add(
          HealthEvent(
            date: day,
            code: FindingCode.nightWaking,
            level: FindingLevel.watch,
            value: awake.toDouble(),
          ),
        );
      }
      final double? gait = record.gaitSymmetry;
      if (gait != null && gait < 90) {
        events.add(
          HealthEvent(
            date: day,
            code: FindingCode.gaitAsymmetry,
            level: FindingLevel.watch,
            value: gait,
          ),
        );
      }
    }

    _escalate(
      events: events,
      days: lowActivity,
      code: FindingCode.activityDropHeavy,
      metric: HealthMetric.activeMinutes,
      index: index,
    );
    _escalate(
      events: events,
      days: feverDays,
      code: FindingCode.fever,
      metric: HealthMetric.bodyTemp,
      index: index,
    );
    return events;
  }

  /// 活动：偏离平时约 2σ 记「留意」；低于平时一半只记录，连续两天再升级。
  void _activity(
    ReportIndex index,
    DailyMetrics record,
    DateTime day,
    List<HealthEvent> events,
    Map<int, DateTime> lowActivity,
  ) {
    final double? value = record.activeMinutes?.toDouble();
    if (value == null) return;
    final BaselineStats? base = index.baseline(HealthMetric.activeMinutes, day);
    if (base == null || !base.isReady) return;
    if (value < base.median * 0.5) {
      lowActivity[ReportIndex.epochDay(day)] = day;
      return;
    }
    final double spread = base.mad > 0 ? base.mad : base.median * 0.05;
    final double threshold = base.median - 2 * 1.4826 * spread;
    // 只报「明显偏少」：低于平时 15% 以下才值得说，否则每天的小波动都成事件。
    if (value >= threshold || value >= base.median * 0.85) return;
    events.add(
      HealthEvent(
        date: day,
        code: FindingCode.activityDropHeavy,
        level: FindingLevel.watch,
        value: value,
        baseline: base.median,
      ),
    );
  }

  /// 进食：当天为 0 是「不食」（急症）；低于平时 70% 记「留意」。
  void _intake(
    ReportIndex index,
    DailyMetrics record,
    DateTime day,
    List<HealthEvent> events,
  ) {
    final double? value = record.foodGrams?.toDouble();
    if (value == null) return;
    if (value <= 0) {
      events.add(
        HealthEvent(
          date: day,
          code: FindingCode.noIntake,
          level: FindingLevel.urgent,
          value: value,
          baseline: index.baseline(HealthMetric.foodGrams, day)?.median,
        ),
      );
      return;
    }
    final BaselineStats? base = index.baseline(HealthMetric.foodGrams, day);
    if (base == null || !base.isReady) return;
    if (value >= base.median * 0.7) return;
    events.add(
      HealthEvent(
        date: day,
        code: FindingCode.intakeDrop,
        level: FindingLevel.watch,
        value: value,
        baseline: base.median,
      ),
    );
  }

  /// 摄像头：呕吐与软便按次记录，出现一次就值得看。
  void _digestive(DailyMetrics record, DateTime day, List<HealthEvent> events) {
    final int vomit = record.vomitCount ?? 0;
    if (vomit > 0) {
      events.add(
        HealthEvent(
          date: day,
          code: FindingCode.vomit,
          level: FindingLevel.watch,
          value: vomit.toDouble(),
        ),
      );
    }
    final int loose = record.looseStoolCount ?? 0;
    if (loose > 0) {
      events.add(
        HealthEvent(
          date: day,
          code: FindingCode.looseStool,
          level: FindingLevel.watch,
          value: loose.toDouble(),
        ),
      );
    }
  }

  /// 摄像头：抓挠与叫声要和「平时」比，放大两倍以上才报。
  void _behavior(
    ReportIndex index,
    DailyMetrics record,
    DateTime day,
    List<HealthEvent> events,
  ) {
    final double? scratch = record.scratchMinutes?.toDouble();
    if (scratch != null) {
      final BaselineStats? base = index.baseline(
        HealthMetric.scratchMinutes,
        day,
      );
      if (base != null &&
          base.isReady &&
          scratch >= scratchFloor &&
          scratch > base.median * spikeRatio) {
        events.add(
          HealthEvent(
            date: day,
            code: FindingCode.scratchIncrease,
            level: FindingLevel.watch,
            value: scratch,
            baseline: base.median,
          ),
        );
      }
    }
    final double? voice = record.vocalizationCount?.toDouble();
    if (voice != null) {
      final BaselineStats? base = index.baseline(
        HealthMetric.vocalizationCount,
        day,
      );
      if (base != null &&
          base.isReady &&
          voice >= vocalizationFloor &&
          voice > base.median * spikeRatio) {
        events.add(
          HealthEvent(
            date: day,
            code: FindingCode.vocalizationSpike,
            level: FindingLevel.watch,
            value: voice,
            baseline: base.median,
          ),
        );
      }
    }
  }

  /// 体温：先收集发热日，连续两天才升级为急症。
  void _temperature(
    DailyMetrics record,
    DateTime day,
    Map<int, DateTime> feverDays,
    double feverLimit,
  ) {
    final double? temp = record.bodyTempC;
    if (temp == null || temp < feverLimit) return;
    feverDays[ReportIndex.epochDay(day)] = day;
  }

  /// 连续两天异常 → 升级为「建议尽快处理」，一个连续段只记一次。
  void _escalate({
    required List<HealthEvent> events,
    required Map<int, DateTime> days,
    required FindingCode code,
    required HealthMetric metric,
    required ReportIndex index,
  }) {
    if (days.isEmpty) return;
    for (final int epoch in days.keys.toList()..sort()) {
      final bool hasPrevious = days.containsKey(epoch - 1);
      final DateTime day = days[epoch]!;
      if (!hasPrevious) continue;
      if (days.containsKey(epoch - 2)) continue;
      int streak = 0;
      for (int cursor = epoch; days.containsKey(cursor); cursor--) {
        streak++;
      }
      events.add(
        HealthEvent(
          date: day,
          code: code,
          level: FindingLevel.urgent,
          value: index.valueOf(metric, day),
          baseline: index.baseline(metric, day)?.median,
          streakDays: streak,
        ),
      );
    }
    // 孤立的单日异常仍然给出「留意」，否则只有发热一天的用户看不到任何提示。
    for (final MapEntry<int, DateTime> entry in days.entries) {
      if (days.containsKey(entry.key - 1) || days.containsKey(entry.key + 1)) {
        continue;
      }
      events.add(
        HealthEvent(
          date: entry.value,
          code: code,
          level: FindingLevel.watch,
          value: index.valueOf(metric, entry.value),
          baseline: index.baseline(metric, entry.value)?.median,
        ),
      );
    }
  }
}
