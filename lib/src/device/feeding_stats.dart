// 喂养统计（喂食记录统计接口）的领域模型。
//
// 统计口径与页面分工：
// * 记录页顶部的「近 7 天喂养」概览卡与「喂养统计」页都消费同一份
//   [FeedingStatsReport]，避免两处各算一套数字；
// * 数据源是专用统计接口（`GET .../feeding_records/stats`，见
//   `feeding_stats_api.dart` / `feeding_stats_repository.dart`），后端已发布、
//   生产链路走 `RemoteFeedingStatsRepository`；
// * 自然日是**服务端统一业务时区**的自然日（与 `/feeding_records/summary` 同一套），
//   客户端不按本地 / UTC 二次切分，`days[].date` 直接用于「今天 / 昨天」等标签；
// * 只统计实际出粮：跳过 / 未执行不计入次数与克数，单独统计。
library;

/// 统计窗口：近 7 天 / 近 30 天（含今天）。
enum FeedingStatsRange {
  week,
  month;

  /// 窗口天数。
  int get days => switch (this) {
    FeedingStatsRange.week => 7,
    FeedingStatsRange.month => 30,
  };

  /// 接口参数值（契约草案：`range=7d|30d`）。
  String get apiValue => switch (this) {
    FeedingStatsRange.week => '7d',
    FeedingStatsRange.month => '30d',
  };
}

/// 一天内的时间段（时段分布用）。
enum FeedingStatsTimeSlot { morning, noon, evening, night }

/// 一天（本地自然日）的喂养统计。
final class FeedingStatsDay {
  const FeedingStatsDay({
    required this.date,
    required this.grams,
    required this.feeds,
    required this.planned,
    required this.executed,
    required this.skipped,
    required this.manual,
    required this.remainingGrams,
  });

  /// 本地自然日零点。
  final DateTime date;

  /// 实际出粮克数合计（设备回传优先，缺失按「份数 × 5 g」估算）。
  final double grams;

  /// 实际出粮次数（= 计划按时执行 + 手动）。
  final int feeds;

  /// 当天计划应执行的次数（按启用计划 × 星期几统计）。
  final int planned;

  /// 计划按时出粮的次数。
  final int executed;

  /// 计划被跳过（碗满等前置检查）的次数。
  final int skipped;

  /// 手动喂食次数。
  final int manual;

  /// 当天收盘时碗内余粮（克）；设备当天没有上报时为 null。
  final double? remainingGrams;

  bool get hasFeeding => feeds > 0;

  /// 计划到点但没有执行、也没有跳过记录的次数。
  int get missed {
    final value = planned - executed - skipped;
    return value < 0 ? 0 : value;
  }

  /// 当天计划完成率（0–1）；没有计划时为 0。
  double get completionRate {
    if (planned <= 0) return 0;
    final done = executed > planned ? planned : executed;
    return done / planned;
  }
}

/// 一个时间段的喂食量（时段分布用）。
final class FeedingStatsSlotBucket {
  const FeedingStatsSlotBucket({
    required this.slot,
    required this.feeds,
    required this.grams,
  });

  final FeedingStatsTimeSlot slot;
  final int feeds;
  final double grams;
}

/// 一次统计查询的完整结果（统计接口的响应）。
///
/// 聚合字段由服务端返回（客户端不再二次累加，避免两端口径漂移）；
/// [days] 按时间正序，最后一项是今天。
final class FeedingStatsReport {
  FeedingStatsReport({
    required this.range,
    required List<FeedingStatsDay> days,
    required this.totalGrams,
    required this.totalFeeds,
    required this.planFeeds,
    required this.manualFeeds,
    required this.skippedFeeds,
    required this.plannedFeeds,
    required this.executedPlannedFeeds,
    required this.averageRemainingGrams,
    required this.leftoverDays,
    required List<FeedingStatsSlotBucket> slots,
  }) : days = List<FeedingStatsDay>.unmodifiable(days),
       slots = List<FeedingStatsSlotBucket>.unmodifiable(slots);

  /// 余粮「偏高」阈值（克）：收盘余粮高于它算一天「剩粮」。
  ///
  /// 与设备侧的碗满判定不是同一个量（那是前置检查），这里只做趋势提示。
  static const double leftoverThresholdGrams = 150;

  final FeedingStatsRange range;

  /// 按时间正序的每日统计，最后一项是今天。
  final List<FeedingStatsDay> days;

  /// 窗口内实际出粮克数合计。
  final double totalGrams;

  /// 窗口内实际出粮次数。
  final int totalFeeds;

  /// 计划按时出粮的次数。
  final int planFeeds;

  /// 手动喂食次数。
  final int manualFeeds;

  /// 计划被跳过的次数。
  final int skippedFeeds;

  /// 计划应执行的总次数（含跳过 / 未执行）。
  final int plannedFeeds;

  /// 计划按时出粮的次数（与 [planFeeds] 同一值，服务端显式下发的字段）。
  final int executedPlannedFeeds;

  /// 有余粮上报的那些天的平均收盘余粮（克）；一天都没有时为 null。
  final double? averageRemainingGrams;

  /// 收盘余粮高于 [leftoverThresholdGrams] 的天数。
  final int leftoverDays;

  /// 时段分布（固定四段，可能为空计数）。
  final List<FeedingStatsSlotBucket> slots;

  /// 最近一天（今天）。
  FeedingStatsDay get today => days.last;

  /// 窗口内没有出粮、也没有跳过。
  bool get isEmpty => totalFeeds == 0 && skippedFeeds == 0;

  /// 计划完成率（0–1）：按时出粮 / 应执行；没有计划时为 0。
  double get completionRate {
    if (plannedFeeds <= 0) return 0;
    final done = executedPlannedFeeds > plannedFeeds
        ? plannedFeeds
        : executedPlannedFeeds;
    return done / plannedFeeds;
  }

  /// 计划到点但没执行的次数（含没有回执的）。
  int get missedPlannedFeeds {
    final value = plannedFeeds - executedPlannedFeeds - skippedFeeds;
    return value < 0 ? 0 : value;
  }

  /// 日均出粮克数（按窗口天数平均，没有喂食的天按 0 计）。
  double get averageGrams => days.isEmpty ? 0 : totalGrams / days.length;

  /// 出粮最多的那天（柱状图峰值；数据为空时取今天）。
  FeedingStatsDay get peakDay {
    if (days.isEmpty) return today;
    var peak = days.first;
    for (final day in days) {
      if (day.grams > peak.grams) peak = day;
    }
    return peak;
  }
}
