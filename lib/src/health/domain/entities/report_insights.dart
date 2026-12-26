/// 报告一级卡需要的派生结构：关注项、维度小结、时间桶、指标分桶序列。
///
/// 都由 `ReportAnalyzer` 一次算出，页面只负责排版；这样「报告说异常 5 次」
/// 与「报告说第 12 周有 3 次」永远来自同一次遍历。
library;

import 'daily_metrics.dart';
import 'metric_baseline.dart';
import 'report_audit.dart';

/// 关注项的来源类型，决定排序与文案。
enum HighlightKind {
  /// 急症事件（D7 类，最近发生的排最前）。
  urgentEvent,

  /// 持续未达标（达标率 <50% 或连续低于下限两周以上）。
  ongoingProblem,

  /// 单次异常事件（「需要留意」档，不在最近 14 天内的急症之外）。
  event,

  /// 达标率偏低但还没到「持续未达标」。
  slipping,
}

/// 一条「最该看的」项。
class ReportHighlight {
  const ReportHighlight({required this.kind, this.event, this.audit});

  final HighlightKind kind;
  final HealthEvent? event;
  final MetricAudit? audit;

  /// 点击要去哪个指标的解读页；换不出来的返回 null（不可点）。
  HealthMetric? get metric {
    final HealthEvent? item = event;
    if (item != null) return metricOfFinding(item.code);
    return audit?.metric;
  }

  /// 排序权重：急症事件 → 持续未达标 → 达标率偏低；同类按严重度。
  int get weight => switch (kind) {
    HighlightKind.urgentEvent => 0,
    HighlightKind.ongoingProblem => 1,
    HighlightKind.event => 2,
    HighlightKind.slipping => 3,
  };
}

/// 报告的四个维度，与健康页四签一一对应。
enum HealthDimension {
  sport,
  diet,
  sleep,
  excretion,

  /// 体征：体温与体重。
  vitals;

  bool contains(HealthMetric metric) => switch (this) {
    HealthDimension.sport =>
      metric.isActivity || metric == HealthMetric.gaitSymmetry,
    HealthDimension.diet => metric.isIntake,
    HealthDimension.sleep => metric.isSleep,
    HealthDimension.excretion => metric.isExcretion,
    HealthDimension.vitals => metric.isVital,
  };

  /// 该维度下参与报告的指标（顺序即展示顺序）。
  List<HealthMetric> get metrics => switch (this) {
    HealthDimension.sport => <HealthMetric>[
      HealthMetric.activeMinutes,
      HealthMetric.steps,
      HealthMetric.activityCalories,
      HealthMetric.gaitSymmetry,
    ],
    HealthDimension.diet => <HealthMetric>[
      HealthMetric.foodGrams,
      HealthMetric.waterMl,
    ],
    HealthDimension.sleep => <HealthMetric>[HealthMetric.sleepMinutes],
    HealthDimension.excretion => <HealthMetric>[
      HealthMetric.litterCount,
      HealthMetric.urineClumps,
      HealthMetric.stoolCount,
    ],
    HealthDimension.vitals => <HealthMetric>[
      HealthMetric.bodyTemp,
      HealthMetric.weightKg,
    ],
  };
}

/// 一个维度的汇总：达标率、其中几项在线内、记录天数。
class DimensionSummary {
  const DimensionSummary({
    required this.dimension,
    required this.audits,
    required this.recordedDays,
  });

  final HealthDimension dimension;

  /// 只含有参考标准且有记录天的指标。
  final List<MetricAudit> audits;

  /// 该维度下有记录的天数（各指标取最大值，不重复计天）。
  final int recordedDays;

  /// 是否够格给达标率（与报告级同一个门槛，不再另立 7 天）。
  bool get hasRate => audits.isNotEmpty && recordedDays >= minDaysForRate;

  /// 达标率：按记录天加权，避免一天数据的指标拉偏。
  double get compliance {
    final int total = audits.fold(
      0,
      (int sum, MetricAudit a) => sum + a.recordedDays,
    );
    if (total == 0) return 0;
    final int inRange = audits.fold(
      0,
      (int sum, MetricAudit a) => sum + a.inRangeDays,
    );
    return inRange / total;
  }

  int get onTrackCount => audits.where((MetricAudit a) => a.isOnTrack).length;

  /// 不够 7 天时用「本期均值是否在参考范围内」代替达标率。
  int get averageOnTargetCount => audits.where((MetricAudit a) {
    final double? average = a.average;
    final MetricStandard? standard = a.standard;
    return average != null && standard != null && standard.contains(average);
  }).length;

  int get measuredCount => audits.length;

  /// 与 `MetricAudit.minDaysForVerdict` 同源：报告级 `hasEnoughForRate` 用的
  /// 就是这个数，维度页不允许再出现第二套「7 天」。
  static const int minDaysForRate = MetricAudit.minDaysForVerdict;
}

/// 一个时间桶里的事件数（报告 C4 的柱状）。
class EventBucket {
  const EventBucket({
    required this.start,
    required this.end,
    required this.count,
  });

  final DateTime start;
  final DateTime end;
  final int count;

  bool get isEmpty => count == 0;
}

/// 指标某一个桶的均值；null 表示这个桶没有记录。
class MetricBucketPoint {
  const MetricBucketPoint({required this.start, required this.end, this.value});

  final DateTime start;
  final DateTime end;

  /// 桶内均值（按有记录的天算）。
  final double? value;

  /// 桶的标签位置（取中点，画图时用）。
  DateTime get middle {
    final int days = end.difference(start).inDays;
    return start.add(Duration(days: days ~/ 2));
  }
}

/// 报告「月度节奏」要画的一条序列：指标 + 每个桶的均值 + 参考范围。
class MetricBucketSeries {
  const MetricBucketSeries({
    required this.metric,
    required this.points,
    this.standard,
  });

  final HealthMetric metric;
  final List<MetricBucketPoint> points;
  final MetricStandard? standard;

  bool get hasData => points.any((MetricBucketPoint p) => p.value != null);
}

/// 没有参考范围、只能和「平时」比的指标快照（摄像头类）。
class MetricSnapshot {
  const MetricSnapshot({
    required this.metric,
    required this.recordedDays,
    this.average,
    this.baseline,
    this.total,
  });

  final HealthMetric metric;

  /// 有记录的天数。
  final int recordedDays;

  /// 按有记录的天算的日均。
  final double? average;

  /// 个体基线中位数（周期开始之前 7 天）。
  final double? baseline;

  /// 周期内合计（次数类用）。
  final double? total;

  bool get hasData => recordedDays > 0;
}
