// 毛球摄像机「今日动态」宠物侦测事件领域模型。
//
// 契约来源：服务端 `docs/device_detect_event_query_api.md`（2026-08-21）：
// `GET /furball_home/devices/events/days` 与
// `GET /furball_home/devices/events`。所有 int64 字段在 JSON 中为字符串，
// 时间统一为 UTC 毫秒，解析收口在 `CameraEventApi`。

import 'dart:convert';

/// 录像分段来源。
enum CameraEventRecordSource { local, cloud, unknown }

/// 单个录像分段（本地 SD / 云端）。
final class CameraEventSegment {
  const CameraEventSegment({
    required this.segmentSeq,
    required this.recordSource,
  });

  final int segmentSeq;
  final CameraEventRecordSource recordSource;
}

/// 全能 AI 图片分析结果（回填自事件行 `ai_analysis` 列）。
///
/// 服务端存储 JSON 形如 `{"ai_event_type":"1","title":"...","content":"..."}`；
/// 客户端只消费 `title`/`content` 作为展示文案，`aiEventType` 为机器码不作为文案。
final class CameraEventAiAnalysis {
  const CameraEventAiAnalysis({
    required this.aiEventType,
    required this.title,
    required this.content,
  });

  /// 事件类型机器码（如 "1"）；"0" 表示图片没有值得分析的内容。
  final String aiEventType;

  /// AI 分析标题。
  final String title;

  /// AI 分析正文。
  final String content;

  /// 是否有可展示的分析文案（标题与正文都非空）。
  bool get hasContent => title.isNotEmpty && content.isNotEmpty;

  /// 容错解析 `ai_analysis` 列的 JSON；空串或非法 JSON 返回 null（按无分析处理）。
  /// 单条事件的分析字段损坏不应让整个事件列表解析失败。
  static CameraEventAiAnalysis? tryParse(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    try {
      final decoded = jsonDecode(value);
      if (decoded is! Map) return null;
      final aiEventType = decoded['ai_event_type'];
      final title = decoded['title'];
      final content = decoded['content'];
      if (aiEventType is! String || title is! String || content is! String) {
        return null;
      }
      return CameraEventAiAnalysis(
        aiEventType: aiEventType,
        title: title,
        content: content,
      );
    } on FormatException {
      return null;
    }
  }
}

/// 一条宠物侦测事件（抓图已就绪）。
final class CameraEvent {
  const CameraEvent({
    required this.eventId,
    required this.eventType,
    required this.startUtc,
    required this.hasRecord,
    required this.segments,
    required this.imageSize,
    required this.imageUrl,
    required this.hasVideo,
    this.recordStartUtc,
    this.recordEndUtc,
    this.videoFileId = '',
    this.videoUrl = '',
    this.videoSize = 0,
    this.aiAnalysis,
    this.focusTitles = const <String>[],
  });

  /// 事件唯一 ID（UTC 毫秒），App 一般只透传。
  final int eventId;

  /// 事件类型，当前固定 `PetDetect`。
  final String eventType;

  /// 事件触发时间（UTC 毫秒），列表时间轴位置。
  final DateTime startUtc;

  /// 是否有事件录制。
  final bool hasRecord;

  /// 录像分段列表（续录/跨片段时可能多个）。
  final List<CameraEventSegment> segments;

  /// 该事件自己的播放窗起点（含预录），录像点播 StartUtcMs。
  final DateTime? recordStartUtc;

  /// 该事件自己的播放终点，录像点播 EndUtcMs。
  final DateTime? recordEndUtc;

  /// 抓图字节数。
  final int imageSize;

  /// 抓图短期访问地址；未就绪或未请求时为 `null`。
  final String imageUrl;

  /// 云存视频是否就绪（预留，当前固定 false）。
  final bool hasVideo;

  /// 云存视频文件标识（预留）。
  final String videoFileId;

  /// 云存视频访问地址（预留）。
  final String videoUrl;

  /// 云存视频字节数（预留）。
  final int videoSize;

  /// 全能 AI 图片分析结果；null 表示该事件没有 AI 分析（客户端展示默认文案）。
  final CameraEventAiAnalysis? aiAnalysis;

  /// 命中的自定义关注名称（如 `快递送达`）；未命中为空数组。
  final List<String> focusTitles;
}

/// 事件列表分页页（双游标）。
final class CameraEventPage {
  const CameraEventPage({
    this.license = '',
    required this.total,
    required this.cursorTimestamp,
    required this.cursorEventId,
    required this.hasMore,
    required this.events,
  });

  /// 本次查询的设备 license（服务端回显请求参数）。
  final String license;

  /// 满足过滤条件的总数（抓图未就绪事件不计入）。
  final int total;

  /// 本页最后一条事件的触发时间；无更多页时为 0。
  final int cursorTimestamp;

  /// 本页最后一条事件的 EventID；无更多页时为 0。
  final int cursorEventId;

  /// 是否还有下一页。
  final bool hasMore;

  /// 事件列表，时间倒序。
  final List<CameraEvent> events;
}

/// 事件日历标记：查询窗口内有抓图已就绪事件的 UTC 自然日。
final class CameraEventDays {
  const CameraEventDays({required this.license, required this.days});

  /// 本次查询的设备 license（服务端回显请求参数）。
  final String license;

  /// 有事件的 UTC 自然日（UTC 零点，升序去重）。
  final List<DateTime> days;
}
