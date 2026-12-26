// 毛球摄像机「卡回看（存储卡回看）」设备直查领域模型。
//
// 契约来源：服务端 `docs/device_direct_query_api.md`（2026-08-24）：
//   GET /furball_home/devices/records/calendar       录像日历
//   GET /furball_home/devices/records/segments       录像片段
//   GET /furball_home/devices/device_events/calendar 事件日历
//   GET /furball_home/devices/device_events          事件列表（带抓图）
//
// ⚠️ 与「平台事件存储版」（`/furball_home/devices/events/days`、
// `/furball_home/devices/events`）完全独立，不要混用请求参数。
// int64 字段在 JSON 中一律为字符串，解析收口在 `CameraRecordApi`。

/// 日历标记：查询窗口内存在录像（或事件）的 UTC 自然日。
final class RecordCalendarDays {
  const RecordCalendarDays({required this.license, required this.days});

  /// 本次查询的设备 license（服务端回显请求参数）。
  final String license;

  /// 有录像/事件的 UTC 自然日（UTC 零点毫秒，升序去重）。
  final List<DateTime> days;
}

/// 录像片段类型（时间轴色块颜色依据，来自设备）。
enum RecordSegmentType {
  /// 全天录像。
  continuous,

  /// 事件录像。
  event,

  /// 旧设备兼容片段；颜色按连续录像处理。
  mixed,

  /// 未识别类型兜底。
  unknown,
}

/// 单日时间轴上的一个录像片段色块 `[startUtc, endUtc)`。
final class RecordSegment {
  const RecordSegment({
    required this.seq,
    required this.type,
    required this.startUtc,
    required this.endUtc,
    required this.eventType,
  });

  /// 录像片段序号。
  final int seq;

  final RecordSegmentType type;

  /// 色块起点（UTC 毫秒）。
  final DateTime startUtc;

  /// 色块终点（UTC 毫秒，右开）。
  final DateTime endUtc;

  /// 事件片段关联的事件类型数值枚举；全天片段为 0。
  final int eventType;
}

/// 录像片段分页（时间游标，按 startUtc 升序，可跨日）。
final class RecordSegmentsPage {
  const RecordSegmentsPage({
    required this.license,
    required this.startUtcMs,
    required this.endUtcMs,
    required this.truncated,
    required this.nextStartUtcMs,
    required this.segments,
  });

  final String license;

  /// 本次查询窗口回显（UTC 毫秒）。
  final DateTime startUtcMs;
  final DateTime endUtcMs;

  /// true=还有更多，需用 [nextStartUtcMs] 串行续页。
  final bool truncated;

  /// 下一页游标；`truncated=false` 时为 0。
  final int nextStartUtcMs;

  final List<RecordSegment> segments;
}

/// 设备事件（时间轴事件标记 + 抓图，时间倒序）。
final class DeviceEventItem {
  const DeviceEventItem({
    required this.eventId,
    required this.eventType,
    required this.startUtc,
    required this.endUtc,
    required this.snapshotSize,
    required this.imageUrl,
  });

  /// 事件唯一 ID（UTC 毫秒，同毫秒递增），App 一般只透传。
  final int eventId;

  /// 设备事件类型数值枚举（1=移动侦测、2=宠物出现、3=人形出现、
  /// 4=声音侦测、5=宠物投喂，以设备词表为准）。
  final int eventType;

  /// 事件触发时间（UTC 毫秒），即时间轴标记位置。
  final DateTime startUtc;

  /// 事件结束时间估算值（仅展示，不可用于精确时间轴）。
  final DateTime endUtc;

  /// 抓图字节数。
  final int snapshotSize;

  /// 抓图短期签名地址（约 1 小时有效，直接加载，不要持久化）；
  /// 抓图未就绪或 `withCover=false` 时为空。
  final String imageUrl;
}

/// 设备事件列表分页（offset/limit，时间倒序）。
final class DeviceEventPage {
  const DeviceEventPage({
    required this.license,
    required this.date,
    required this.total,
    required this.offset,
    required this.limit,
    required this.events,
  });

  final String license;

  /// 回显查询的 UTC 自然日。
  final DateTime date;

  /// 设备返回的符合条件事件总数（不受分页影响）。
  final int total;

  final int offset;
  final int limit;
  final List<DeviceEventItem> events;
}
