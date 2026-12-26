// 毛球摄像机「全能 AI」链路领域模型。
//
// 契约来源：`docs/全能AI链路接口契约.md`（2026-08-27，Mock 后端阶段）。
// 真实后端落地前由 `MockCameraAiRepository` 提供数据，页面只消费领域模型，
// 不直接接触 DTO。

import '../config/app_config.dart';
import 'camera_event_models.dart';

/// AI 事件服务分类（消息列表筛选用）。
enum AiEventServiceKind {
  all(0, '全部事件', 'All events'),
  elder(2, '老人看护', 'Elder care'),
  pet(3, '宠物监测', 'Pet monitoring'),
  kitchen(4, '厨房安全', 'Kitchen safety'),
  home(5, '家门监测', 'Door monitoring'),
  unknown(-1, '其他', 'Other');

  const AiEventServiceKind(this.serviceId, this.label, this.englishLabel);

  /// 与后端 serviceId 一致；`all` 为客户端筛选语义，不代表真实服务。
  final int serviceId;

  /// 中文展示名（默认语言下的既有口径，逐字不变）。
  final String label;

  /// 英文展示名；只用于英文界面展示，不参与任何接口匹配。
  final String englishLabel;

  /// 按语言取展示名。
  String displayLabel(AppLanguage language) =>
      language == AppLanguage.english ? englishLabel : label;

  static AiEventServiceKind fromServiceId(int value) {
    return switch (value) {
      2 => AiEventServiceKind.elder,
      3 => AiEventServiceKind.pet,
      4 => AiEventServiceKind.kitchen,
      5 => AiEventServiceKind.home,
      0 => AiEventServiceKind.all,
      _ => AiEventServiceKind.unknown,
    };
  }
}

/// 一条 AI 事件（消息列表 / 搜索 / 关键事件共用）。
final class AiMessageEvent {
  const AiMessageEvent({
    required this.eventId,
    required this.eventType,
    required this.startUtc,
    required this.title,
    required this.content,
    required this.imageUrl,
    this.hasCloudVideo = false,
    this.videoUrl = '',
    this.focusTitles = const <String>[],
    this.scoreDescription = '',
    this.serviceId = 0,
  });

  /// 事件唯一 ID（后端 int64 字符串，App 透传）。
  final String eventId;

  /// 事件类型标识（elder / pet / kitchen / home）。
  final String eventType;

  /// 事件触发时间（UTC）。
  final DateTime startUtc;

  /// AI 标题（如「门口有人」「宠物在活动」）。
  final String title;

  /// AI 描述正文（可为空，UI 回退到标题）。
  final String content;

  /// 抓拍封面地址；未就绪为空串。
  final String imageUrl;

  /// 是否带云回看视频片段。
  final bool hasCloudVideo;

  /// 云回看视频地址（有云回看权益时可用）。
  final String videoUrl;

  /// 命中的自定义关注标签（如 `#快递送达`），列表展示 `#xxx`。
  final List<String> focusTitles;

  /// AI 搜索相关度描述（高度相关 / 相关 / 低相关）。
  final String scoreDescription;

  /// 服务分类 id（老人看护/宠物监测/厨房安全/家门监测）。
  final int serviceId;
}

/// 平台事件 → 消息详情页模型。
///
/// 摄像机消息列表与带摄像头设备（喂食器「今日吃播」）的消息详情共用同一份
/// 字段口径：事件带全能 AI 分析时用分析的标题 / 正文，否则回退 [fallbackTitle]。
/// [useFocusTitleFallback] 为 true 时（设备详情列表行）在默认文案之前先用命中
/// 的自定义关注名称，保证详情标题与列表行标题一致。
AiMessageEvent aiMessageEventFromCameraEvent(
  CameraEvent event, {
  required String fallbackTitle,
  bool useFocusTitleFallback = false,
}) {
  final analysis = event.aiAnalysis;
  final hasAnalysis = analysis != null && analysis.hasContent;
  final focusTitle = event.focusTitles.isEmpty ? '' : event.focusTitles.first;
  return AiMessageEvent(
    eventId: '${event.eventId}',
    eventType: event.eventType,
    startUtc: event.startUtc,
    title: hasAnalysis
        ? analysis.title
        : (useFocusTitleFallback && focusTitle.isNotEmpty
              ? focusTitle
              : fallbackTitle),
    content: analysis?.content ?? '',
    imageUrl: event.imageUrl,
    hasCloudVideo: event.hasVideo,
    videoUrl: event.videoUrl,
    focusTitles: event.focusTitles,
    serviceId: 0,
  );
}

/// AI 事件分页页。
final class AiMessageEventPage {
  const AiMessageEventPage({
    required this.license,
    required this.page,
    required this.hasMore,
    required this.events,
  });

  /// 本次查询的设备 license（服务端回显）。
  final String license;

  /// 当前页号（从 1 开始）。
  final int page;

  /// 是否还有下一页。
  final bool hasMore;

  /// 事件列表，时间倒序。
  final List<AiMessageEvent> events;
}

/// 有 AI 事件的 UTC 自然日集合（日历标记）。
final class AiMessageEventDays {
  const AiMessageEventDays({required this.license, required this.days});

  final String license;

  /// 有事件的 UTC 自然日（UTC 零点，升序去重）。
  final List<DateTime> days;
}

/// 有 AI 总结报告的 UTC 自然日集合（日历标记）。
final class AiSummaryReportDays {
  const AiSummaryReportDays({required this.license, required this.days});

  final String license;

  /// 有总结报告的 UTC 自然日（UTC 零点，升序去重）。
  final List<DateTime> days;
}

/// 总结报告中的「今日重点关注」条目。
final class AiSummaryPrimaryItem {
  const AiSummaryPrimaryItem({
    required this.paragraph,
    required this.title,
    required this.content,
    this.messageCount = 0,
  });

  /// 段落标记（查询关键事件时回传）。
  final String paragraph;
  final String title;
  final String content;

  /// 该条目关联的消息数。
  final int messageCount;
}

/// 单日 AI 总结报告。
final class AiDailySummary {
  const AiDailySummary({
    required this.summaryId,
    required this.dateUtc,
    required this.shortContent,
    required this.diary,
    required this.primaryList,
    required this.createdAtUtc,
  });

  final String summaryId;

  /// 报告对应的日期（UTC 自然日零点）。
  final DateTime dateUtc;

  /// 列表卡片摘要文案；消息页顶部 AI 总结报告入口卡展示当天最新一条。
  final String shortContent;

  /// 报告正文（智能体生成的 diary 字段）。
  final String diary;

  /// 今日重点关注。
  final List<AiSummaryPrimaryItem> primaryList;

  /// 报告生成完成时间（UTC）。
  final DateTime createdAtUtc;
}

/// AI 总结生成任务状态。
enum AiSummaryTaskStatus { idle, generating, completed, failed }

/// AI 总结生成调度状态。
final class AiSummarySchedule {
  const AiSummarySchedule({required this.status});

  final AiSummaryTaskStatus status;
}

/// 今日剩余生成次数。
final class AiSummaryQuota {
  const AiSummaryQuota({required this.remaining});

  final int remaining;
}

/// 自定义关注项。
final class AiCustomFocusItem {
  const AiCustomFocusItem({
    required this.id,
    required this.title,
    required this.content,
    required this.enabled,
  });

  /// 关注项唯一 ID（服务端生成的 UUID v7 字符串）。
  final String id;

  /// 关注名称（≤4 字）。
  final String title;

  /// 关注内容描述。
  final String content;

  /// 是否开启该关注项。
  final bool enabled;
}

/// 自定义关注配置。
final class AiCustomFocusConfig {
  const AiCustomFocusConfig({required this.items});

  /// 关注项列表（顺序即展示优先级）。
  final List<AiCustomFocusItem> items;
}

/// 设备 AI 权益状态。
final class AiDeviceState {
  const AiDeviceState({
    required this.hasAllRoundAi,
    this.hasAiAndCloud = false,
    this.openDay = 0,
  });

  /// 是否已开通全能 AI（含「全能 AI + 云回看」组合包）。
  final bool hasAllRoundAi;

  /// 是否已开通「全能 AI + 云回看」组合包。
  final bool hasAiAndCloud;

  /// 全能 AI 已连续守护天数。
  final int openDay;

  /// 是否具备 AI 能力（用于详情页 AI 摘要布局判断）。
  bool get hasAi => hasAllRoundAi || hasAiAndCloud;
}

/// 消息反馈类型（识别不准反馈 / 举报）。
enum AiMessageFeedbackType { feedback, tipOff }
