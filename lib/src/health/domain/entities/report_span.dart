/// 报告跨度的档位：隔多久算一份报告，以及这个跨度下该用什么粒度。
///
/// 跨度跟着数据跨度自适应（`docs/report-ia.md` §5）：用 6 天就出 6 天报告，
/// 不硬叫「年度」；2 年要能看出两年之间的变化，所以单独一档。
library;

/// 能不能生成一份报告的唯一门槛（评审 §5：3 / 7 / 14 三套门槛收敛成一个）。
///
/// 只回答「能不能生成」；「够不够给达标率」是 `MetricAudit.minDaysForVerdict`
/// 的事，两个问题的答案不同，不要再合出第三个数。
const int minDaysForReport = 3;

/// 报告跨度档位。
enum ReportSpan {
  /// ≤14 天：记录快照，不给达标率结论。
  week,
  month,
  quarter,
  halfYear,
  year,

  /// >540 天：跨年报告，必须出现「今年 vs 去年」。
  biennium;

  static ReportSpan fromDays(int days) {
    if (days <= 14) return ReportSpan.week;
    if (days <= 45) return ReportSpan.month;
    if (days <= 120) return ReportSpan.quarter;
    if (days <= 240) return ReportSpan.halfYear;
    if (days <= 540) return ReportSpan.year;
    return ReportSpan.biennium;
  }

  /// 时间桶粒度（天）：≤14 天按日、≤240 天按周、更长按月。
  int get bucketDays => switch (this) {
    ReportSpan.week => 1,
    ReportSpan.month => 7,
    ReportSpan.quarter => 7,
    ReportSpan.halfYear => 7,
    ReportSpan.year => 30,
    ReportSpan.biennium => 30,
  };

  /// 快照型：样本不足，不给「达标率 / 持续未达标」这类结论。
  bool get isSnapshot => this == ReportSpan.week;

  /// 是否要展示月度节奏条（不足 12 根柱看不出形状）。
  bool get hasMonthlyRhythm => index >= ReportSpan.quarter.index;

  /// 是否要展示「去年同期」对比列。
  bool get hasYearAgo => index >= ReportSpan.year.index;
}

/// 报告详情页页头的跨度切换：6 天 / 3 个月 / 1 年 / 2 年。
///
/// 与 [ReportSpan]（信息密度的档位）不同，这里只回答「要往前回看多久」；
/// 可选性按**实际跨度天数**判断，不再用 90 天解锁 2 年这种假门槛。
enum ReportWindow {
  last6Days(6),
  last90Days(90),
  lastYear(365),
  lastTwoYears(730);

  const ReportWindow(this.days);

  /// 周期长度（天）。
  final int days;

  /// 这一档对应的信息密度档位。
  ReportSpan get span => ReportSpan.fromDays(days);

  /// 数据够不够选这一档。
  bool isAvailable(int recordedDays) => recordedDays >= days;

  /// 从当前周期天数反查档位；自适应（自定义）跨度返回 null。
  static ReportWindow? fromDays(int days) {
    for (final ReportWindow window in ReportWindow.values) {
      if (window.days == days) return window;
    }
    return null;
  }
}
