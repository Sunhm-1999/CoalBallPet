/// 喂食记录（真实喂食事实）领域模型。
///
/// 契约见 `docs/喂食记录后端接口需求提示词.md` 与
/// `codex/api/service_gateway_api.md` 8.24 节：
/// `POST/GET /furball_home/devices/items/{license}/feeding_records`。
library;

/// 喂食记录类型：计划喂食（设备按计划执行）/ 手动喂食（App 或设备端手动触发）。
enum FeedingRecordKind {
  manual,
  plan,

  /// 服务端下发了未知枚举名：只在「全部」里展示，不参与类型筛选。
  unknown,
}

/// 喂食记录数据来源。
enum FeedingRecordSource {
  /// App 上报（立即喂食成功后调用写入接口）。
  appManual,

  /// 设备遥测回填。
  deviceReport,

  /// 计划执行回填。
  schedule,
  unknown,
}

/// 喂食记录的**执行结论**（后端 `status`，可缺省）。
///
/// 只有计划执行链路会下发它：`SKIPPED`（碗满等前置检查拦下）/ `FAILED` /
/// `UNKNOWN`。`unspecified` 表示服务端没有下发（老记录 / 手动喂食），页面按
/// 改造前的样式展示，不加任何徽标。
enum FeedingRecordStatus { unspecified, succeeded, skipped, failed, unknown }

/// 「今日吃播」时间轴上，今日喂食计划的执行状态。
///
/// 由「计划列表 + 当日喂食记录」推导，不来自单一接口：
/// - [pending]：计划时刻还没到（或刚到、执行记录尚未回填）；
/// - [missed]：计划时刻已过，且没有匹配的执行记录；
/// - [dispensed]：有成功（或老服务端未下发结论）的计划执行记录；
/// - [skipped] / [failed] / [unknown]：有执行结论但没有出粮；
/// - [syncing]：喂食记录尚未就绪，暂时无法判断是否执行过。
enum FeedingPlanExecutionState {
  pending,
  missed,
  dispensed,
  skipped,
  failed,
  unknown,
  syncing,
}

/// 计划执行记录按仓聚合后的出粮份数（时间轴计划行展示用）。
typedef FeedingPlanBinPortion = ({String label, int portion});

/// 手动喂食的操作人（计划喂食为空）。
final class FeedingRecordOperator {
  const FeedingRecordOperator({
    required this.userId,
    required this.displayName,
  });

  final String userId;

  /// 展示名（分享成员用昵称）；服务端不下发手机号明文。
  final String displayName;
}

final class FeedingRecord {
  const FeedingRecord({
    required this.recordId,
    required this.kind,
    required this.source,
    required this.title,
    required this.portion,
    required this.weightGrams,
    required this.binLabel,
    required this.occurredAt,
    this.operator,
    this.status = FeedingRecordStatus.unspecified,
    this.skipReason = '',
    this.planId = '',
    this.planName = '',
    this.scheduledAt,
    this.executionId = '',
  });

  /// 立即喂食下发的每份出粮克数（客户端近似口径，界面展示必须带「约」）。
  static const gramsPerPortion = 5;

  final String recordId;
  final FeedingRecordKind kind;
  final FeedingRecordSource source;

  /// 展示标题：计划记录为计划名（如「早餐计划」）；为空时按 [kind] 用本地文案。
  final String title;

  /// 出粮份数。
  final int portion;

  /// 设备回传的实际出粮克数；设备未上报时为 null（不得反推后当真实值）。
  final double? weightGrams;

  /// 仓标识（如「01 仓」）；设备未上报时为空。
  final String binLabel;

  /// 发生时间（UTC）。
  final DateTime occurredAt;

  /// 手动喂食的操作人；计划喂食为 null。
  final FeedingRecordOperator? operator;

  /// 执行结论；服务端未下发时为 [FeedingRecordStatus.unspecified]。
  final FeedingRecordStatus status;

  /// 跳过 / 失败原因机器码（`BOWL_FULL` / `DEVICE_REJECTED` / `NO_RESULT` 等）；
  /// 没有原因时为空串。
  final String skipReason;

  /// 关联的计划 ID；手动喂食 / 老记录为空串。
  final String planId;

  /// 关联的计划名；服务端未下发时为空串。
  final String planName;

  /// 计划执行时刻（UTC）；服务端未下发时为 null。
  ///
  /// 与 [occurredAt] 分开：`occurredAt` 是设备真实出粮/判定时刻，计划时刻可能更早
  /// （预检提前量），记录卡仍按 `occurredAt` 展示时间。
  final DateTime? scheduledAt;

  /// 关联的智能喂食执行流水号；服务端未下发时为空串。
  final String executionId;

  /// 本次是否真的出粮了：跳过 / 失败的记录没有任何出粮，界面不得展示克数。
  bool get didDispense =>
      status != FeedingRecordStatus.skipped &&
      status != FeedingRecordStatus.failed;

  /// 设备未回传克数时的近似克数（每份 [gramsPerPortion] g）。
  int? get approximateWeightGrams =>
      weightGrams == null ? portion * gramsPerPortion : null;
}

/// 当日喂食汇总（服务端统一自然日口径）。
///
/// 数据来源：`GET /furball_home/devices/items/{license}/feeding_records/summary`
/// （`device_rpc.GetFeedingRecordsSummary`）。自然日按服务端统一业务时区计算，
/// 客户端不得用本地时区自行重算边界；设备当天没有喂食时服务端返回 0，
/// 这是「真实 0 次」，不是缺数据，页面应展示 `0 次` 而不是占位符。
final class FeedingRecordSummary {
  const FeedingRecordSummary({
    required this.license,
    required this.todayCount,
    required this.todayWeightGrams,
    this.lastOccurredAt,
    this.skippedCount = 0,
    this.failedCount = 0,
  });

  /// 回显的设备物理标识。
  final String license;

  /// 当日喂食次数。
  final int todayCount;

  /// 当日出粮克数合计：设备回传值优先，缺失时服务端按「份数 × 5 g」估算。
  final double todayWeightGrams;

  /// 当日最近一次喂食时刻（UTC）；当日没有记录时为 null。
  final DateTime? lastOccurredAt;

  /// 当日被跳过（碗满等前置检查）的次数；老服务端不下发时按 0 处理。
  final int skippedCount;

  /// 当日执行失败的次数；老服务端不下发时按 0 处理。
  final int failedCount;

  /// 是否需要展示「跳过 / 异常」分段（都为 0 时摘要与改造前逐字一致）。
  bool get hasSkipsOrFailures => skippedCount > 0 || failedCount > 0;
}

/// 一页喂食记录。
final class FeedingRecordPage {
  FeedingRecordPage({
    required List<FeedingRecord> records,
    required this.total,
    required this.page,
    required this.pageSize,
  }) : records = List<FeedingRecord>.unmodifiable(records);

  final List<FeedingRecord> records;

  /// 服务端命中的总条数（页面头部「共记录 N 次喂食」）。
  final int total;

  final int page;
  final int pageSize;

  bool get hasMore => page * pageSize < total;
}
