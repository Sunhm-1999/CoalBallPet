// 毛球摄像机「全能 AI」接口契约（DTO 层）。
//
// 只做 HTTP path、query/body 参数与 JSON -> DTO 解析，不含业务语义；
// 契约见 `docs/全能AI链路接口契约.md`（2026-08-27）。
// 注意：protobuf int64 字段在 JSON 中一律是字符串，需先 int.parse。
// 生产装配当前走 `MockCameraAiRepository`（部署环境暂不具备时序/向量库，用户要求
// 先用 mock 数据）；搜索/事件日历、自定义关注与 AI 日总结报告的真实后端接口已冻结
// 契约，环境就绪后把对应 production provider 切到本类（Remote）即可。

import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import 'camera_ai_models.dart';

/// AI 事件分页页 DTO。
final class AiMessageEventPageDto {
  const AiMessageEventPageDto({
    required this.license,
    required this.page,
    required this.hasMore,
    required this.events,
  });

  final String license;
  final int page;
  final bool hasMore;
  final List<AiMessageEventDto> events;

  AiMessageEventPage toDomain() {
    return AiMessageEventPage(
      license: license,
      page: page,
      hasMore: hasMore,
      events: List<AiMessageEvent>.unmodifiable(
        events.map((event) => event.toDomain()),
      ),
    );
  }
}

/// AI 事件日历标记 DTO。
final class AiMessageEventDaysDto {
  const AiMessageEventDaysDto({required this.license, required this.days});

  final String license;
  final List<DateTime> days;

  AiMessageEventDays toDomain() {
    return AiMessageEventDays(
      license: license,
      days: List<DateTime>.unmodifiable(days),
    );
  }
}

/// AI 总结报告日历标记 DTO。
final class AiSummaryReportDaysDto {
  const AiSummaryReportDaysDto({required this.license, required this.days});

  final String license;
  final List<DateTime> days;

  AiSummaryReportDays toDomain() {
    return AiSummaryReportDays(
      license: license,
      days: List<DateTime>.unmodifiable(days),
    );
  }
}

/// 单条 AI 事件 DTO。
final class AiMessageEventDto {
  const AiMessageEventDto({
    required this.eventId,
    required this.eventType,
    required this.startUtc,
    required this.title,
    required this.content,
    required this.imageUrl,
    required this.hasCloudVideo,
    required this.videoUrl,
    required this.focusTitles,
    required this.scoreDescription,
    required this.serviceId,
  });

  final String eventId;
  final String eventType;
  final DateTime startUtc;
  final String title;
  final String content;
  final String imageUrl;
  final bool hasCloudVideo;
  final String videoUrl;
  final List<String> focusTitles;
  final String scoreDescription;
  final int serviceId;

  AiMessageEvent toDomain() {
    return AiMessageEvent(
      eventId: eventId,
      eventType: eventType,
      startUtc: startUtc,
      title: title,
      content: content,
      imageUrl: imageUrl,
      hasCloudVideo: hasCloudVideo,
      videoUrl: videoUrl,
      focusTitles: List<String>.unmodifiable(focusTitles),
      scoreDescription: scoreDescription,
      serviceId: serviceId,
    );
  }
}

/// 总结报告「今日重点关注」条目 DTO。
final class AiSummaryPrimaryItemDto {
  const AiSummaryPrimaryItemDto({
    required this.paragraph,
    required this.title,
    required this.content,
    required this.messageCount,
  });

  final String paragraph;
  final String title;
  final String content;

  /// 关联消息数（protobuf int64，JSON 中为十进制字符串）。
  final int messageCount;

  AiSummaryPrimaryItem toDomain() => AiSummaryPrimaryItem(
    paragraph: paragraph,
    title: title,
    content: content,
    messageCount: messageCount,
  );
}

/// 单日 AI 总结报告 DTO。
final class AiDailySummaryDto {
  const AiDailySummaryDto({
    required this.summaryId,
    required this.dateUtc,
    required this.shortContent,
    required this.diary,
    required this.primaryList,
    required this.createdAtUtc,
  });

  /// 报告唯一 ID（服务端生成的 UUID v7 字符串）。
  final String summaryId;
  final DateTime dateUtc;
  final String shortContent;

  /// 报告正文（diary 字段）。
  final String diary;
  final List<AiSummaryPrimaryItemDto> primaryList;
  final DateTime createdAtUtc;

  AiDailySummary toDomain() {
    return AiDailySummary(
      summaryId: summaryId,
      dateUtc: dateUtc,
      shortContent: shortContent,
      diary: diary,
      primaryList: List<AiSummaryPrimaryItem>.unmodifiable(
        primaryList.map((item) => item.toDomain()),
      ),
      createdAtUtc: createdAtUtc,
    );
  }
}

/// AI 总结生成调度状态 DTO。
final class AiSummaryScheduleDto {
  const AiSummaryScheduleDto({required this.status});

  final AiSummaryTaskStatus status;

  AiSummarySchedule toDomain() => AiSummarySchedule(status: status);
}

/// 今日剩余生成次数 DTO。
final class AiSummaryQuotaDto {
  const AiSummaryQuotaDto({required this.remaining});

  final int remaining;

  AiSummaryQuota toDomain() => AiSummaryQuota(remaining: remaining);
}

/// 自定义关注项 DTO。
final class AiCustomFocusItemDto {
  const AiCustomFocusItemDto({
    required this.id,
    required this.title,
    required this.content,
    required this.enabled,
  });

  /// 关注项唯一 ID（服务端生成的 UUID v7 字符串）。
  final String id;
  final String title;
  final String content;
  final bool enabled;

  AiCustomFocusItem toDomain() => AiCustomFocusItem(
    id: id,
    title: title,
    content: content,
    enabled: enabled,
  );
}

/// 自定义关注配置 DTO。
final class AiCustomFocusConfigDto {
  const AiCustomFocusConfigDto({required this.items});

  final List<AiCustomFocusItemDto> items;

  AiCustomFocusConfig toDomain() {
    return AiCustomFocusConfig(
      items: List<AiCustomFocusItem>.unmodifiable(
        items.map((item) => item.toDomain()),
      ),
    );
  }
}

/// 设备 AI 权益状态 DTO。
final class AiDeviceStateDto {
  const AiDeviceStateDto({
    required this.hasAllRoundAi,
    required this.hasAiAndCloud,
    required this.openDay,
  });

  final bool hasAllRoundAi;
  final bool hasAiAndCloud;
  final int openDay;

  AiDeviceState toDomain() => AiDeviceState(
    hasAllRoundAi: hasAllRoundAi,
    hasAiAndCloud: hasAiAndCloud,
    openDay: openDay,
  );
}

/// 「全能 AI」接口客户端（HTTP 契约，Mock 后端阶段不调用）。
final class CameraAiApi {
  const CameraAiApi(this._client);

  static const queryEventDaysPath = '/furball_home/devices/ai/events/days';
  static const queryEventsPath = '/furball_home/devices/ai/events';
  static const searchMessagesPath = '/furball_home/devices/ai/search';
  static const summariesPath = '/furball_home/devices/ai/summaries';
  static const summaryReportDaysPath =
      '/furball_home/devices/ai/summaries/days';
  static const summaryQuotaPath = '/furball_home/devices/ai/summaries/quota';
  static const summarySchedulePath =
      '/furball_home/devices/ai/summaries/schedule';
  static const summaryGeneratePath =
      '/furball_home/devices/ai/summaries/generate';
  static const focusPath = '/furball_home/devices/ai/focus';
  static const deviceStatePath = '/furball_home/devices/ai/state';
  static const feedbackPath = '/furball_home/devices/ai/feedback';
  static const _maxPageSize = 30;

  final AuthenticatedApiClient _client;

  /// 查询有 AI 事件的 UTC 自然日。
  Future<AiMessageEventDaysDto> queryEventDays({
    required String license,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      queryEventDaysPath,
      query: <String, String>{
        'license': license.trim(),
        'startDate': _utcDateKey(startDateUtc),
        'endDate': _utcDateKey(endDateUtc),
      },
      cancellation: cancellation,
    );
    final reader = _AiJsonReader(response);
    return AiMessageEventDaysDto(
      license: reader.requiredString('license'),
      days: _parseUtcDays(reader),
    );
  }

  /// 查询有 AI 总结报告的 UTC 自然日（日历标记）。
  Future<AiSummaryReportDaysDto> querySummaryReportDays({
    required String license,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      summaryReportDaysPath,
      query: <String, String>{
        'license': license.trim(),
        'startDate': _utcDateKey(startDateUtc),
        'endDate': _utcDateKey(endDateUtc),
      },
      cancellation: cancellation,
    );
    final reader = _AiJsonReader(response);
    return AiSummaryReportDaysDto(
      license: reader.requiredString('license'),
      days: _parseUtcDays(reader),
    );
  }

  /// 查询选中日 AI 事件（分页，可服务/关注筛选）。
  Future<AiMessageEventPageDto> queryEvents({
    required String license,
    required DateTime date,
    int page = 1,
    int pageSize = 20,
    int serviceId = 0,
    String? focusId,
    RequestCancellation? cancellation,
  }) async {
    if (page < 1 || pageSize < 1 || pageSize > _maxPageSize) {
      throw ArgumentError('Invalid page/pageSize.');
    }
    final response = await _client.getJson(
      queryEventsPath,
      query: <String, String>{
        'license': license.trim(),
        'date': _dateKey(date),
        'page': '$page',
        'pageSize': '$pageSize',
        'serviceId': '$serviceId',
        'focusId': ?focusId,
      },
      cancellation: cancellation,
    );
    final reader = _AiJsonReader(response);
    return AiMessageEventPageDto(
      license: reader.requiredString('license'),
      page: reader.requiredInt('page'),
      hasMore: reader.requiredBool('hasMore'),
      events: _parseEvents(reader),
    );
  }

  /// AI 关键词搜索。
  Future<List<AiMessageEventDto>> searchMessages({
    required String license,
    required DateTime date,
    required String content,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      searchMessagesPath,
      query: <String, String>{
        'license': license.trim(),
        'date': _dateKey(date),
        'content': content.trim(),
      },
      cancellation: cancellation,
    );
    final reader = _AiJsonReader(response);
    final raw = reader.source['items'];
    if (raw is! List) throw const FormatException('items must be an array.');
    return raw
        .map((item) {
          if (item is! Map) {
            throw const FormatException('items must contain objects.');
          }
          return _parseEvent(
            _AiJsonReader(
              item.map((key, value) => MapEntry(key.toString(), value)),
            ),
          );
        })
        .toList(growable: false);
  }

  /// 查询选中日 AI 总结报告列表。
  Future<List<AiDailySummaryDto>> querySummaries({
    required String license,
    required DateTime date,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      summariesPath,
      query: <String, String>{
        'license': license.trim(),
        'date': _dateKey(date),
      },
      cancellation: cancellation,
    );
    final reader = _AiJsonReader(response);
    final raw = reader.source['items'];
    if (raw is! List) throw const FormatException('items must be an array.');
    return raw
        .map((item) {
          if (item is! Map) {
            throw const FormatException('items must contain objects.');
          }
          return _parseSummary(
            _AiJsonReader(
              item.map((key, value) => MapEntry(key.toString(), value)),
            ),
          );
        })
        .toList(growable: false);
  }

  /// 今日剩余生成次数。
  Future<AiSummaryQuotaDto> querySummaryQuota({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      summaryQuotaPath,
      query: <String, String>{'license': license.trim()},
      cancellation: cancellation,
    );
    final reader = _AiJsonReader(response);
    return AiSummaryQuotaDto(remaining: reader.requiredInt('remaining'));
  }

  /// 今日总结生成调度状态。
  Future<AiSummaryScheduleDto> querySummarySchedule({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      summarySchedulePath,
      query: <String, String>{'license': license.trim()},
      cancellation: cancellation,
    );
    final reader = _AiJsonReader(response);
    return AiSummaryScheduleDto(
      status: _summaryStatus(reader.requiredString('status')),
    );
  }

  /// 触发今日 AI 总结生成。
  Future<AiSummaryScheduleDto> triggerSummary({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      summaryGeneratePath,
      <String, Object?>{'license': license.trim()},
      cancellation: cancellation,
    );
    final reader = _AiJsonReader(response);
    return AiSummaryScheduleDto(
      status: _summaryStatus(reader.requiredString('status')),
    );
  }

  /// 查询总结报告中某个「重点关注」段落关联的关键事件。
  Future<List<AiMessageEventDto>> queryPrimaryMessages({
    required String license,
    required String summaryId,
    required String paragraph,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '$summariesPath/$summaryId/primary',
      query: <String, String>{
        'license': license.trim(),
        'paragraph': paragraph,
      },
      cancellation: cancellation,
    );
    final reader = _AiJsonReader(response);
    final raw = reader.source['items'];
    if (raw is! List) throw const FormatException('items must be an array.');
    return raw
        .map((item) {
          if (item is! Map) {
            throw const FormatException('items must contain objects.');
          }
          return _parseEvent(
            _AiJsonReader(
              item.map((key, value) => MapEntry(key.toString(), value)),
            ),
          );
        })
        .toList(growable: false);
  }

  /// 查询自定义关注配置。
  Future<AiCustomFocusConfigDto> queryFocus({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      focusPath,
      query: <String, String>{'license': license.trim()},
      cancellation: cancellation,
    );
    final reader = _AiJsonReader(response);
    return AiCustomFocusConfigDto(items: _parseFocusItems(reader));
  }

  /// 新增自定义关注。
  Future<AiCustomFocusItemDto> addFocus({
    required String license,
    required String title,
    required String content,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(focusPath, <String, Object?>{
      'license': license.trim(),
      'title': title.trim(),
      'content': content.trim(),
    }, cancellation: cancellation);
    return _parseFocusItem(_AiJsonReader(response));
  }

  /// 编辑自定义关注。
  Future<AiCustomFocusItemDto> editFocus({
    required String id,
    required String title,
    required String content,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson('$focusPath/$id', <String, Object?>{
      'title': title.trim(),
      'content': content.trim(),
    }, cancellation: cancellation);
    return _parseFocusItem(_AiJsonReader(response));
  }

  /// 删除自定义关注。
  Future<void> deleteFocus({
    required String id,
    required String license,
    RequestCancellation? cancellation,
  }) async {
    await _client.postJson('$focusPath/$id/delete', <String, Object?>{
      'license': license.trim(),
    }, cancellation: cancellation);
  }

  /// 开关单个自定义关注。
  Future<AiCustomFocusItemDto> setFocusEnabled({
    required String id,
    required bool enabled,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '$focusPath/$id/enabled',
      <String, Object?>{'enabled': enabled},
      cancellation: cancellation,
    );
    return _parseFocusItem(_AiJsonReader(response));
  }

  /// 保存自定义关注排序。
  Future<AiCustomFocusConfigDto> reorderFocus({
    required String license,
    required List<String> ids,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '$focusPath/reorder',
      <String, Object?>{'license': license.trim(), 'ids': ids},
      cancellation: cancellation,
    );
    final reader = _AiJsonReader(response);
    return AiCustomFocusConfigDto(items: _parseFocusItems(reader));
  }

  /// 查询设备 AI 权益状态。
  Future<AiDeviceStateDto> queryDeviceState({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      deviceStatePath,
      query: <String, String>{'license': license.trim()},
      cancellation: cancellation,
    );
    final reader = _AiJsonReader(response);
    return AiDeviceStateDto(
      hasAllRoundAi: reader.requiredBool('hasAllRoundAi'),
      hasAiAndCloud: reader.requiredBool('hasAiAndCloud'),
      openDay: reader.requiredInt('openDay'),
    );
  }

  /// 提交消息反馈 / 举报。
  Future<void> submitFeedback({
    required String messageId,
    required AiMessageFeedbackType type,
    required String content,
    RequestCancellation? cancellation,
  }) async {
    await _client.postJson(feedbackPath, <String, Object?>{
      'messageId': messageId,
      'type': type == AiMessageFeedbackType.feedback ? 'feedback' : 'tipOff',
      'content': content.trim(),
    }, cancellation: cancellation);
  }
}

List<AiMessageEventDto> _parseEvents(_AiJsonReader reader) {
  final raw = reader.source['events'];
  if (raw is! List) throw const FormatException('events must be an array.');
  return raw
      .map((item) {
        if (item is! Map) {
          throw const FormatException('events must contain objects.');
        }
        return _parseEvent(
          _AiJsonReader(
            item.map((key, value) => MapEntry(key.toString(), value)),
          ),
        );
      })
      .toList(growable: false);
}

AiMessageEventDto _parseEvent(_AiJsonReader reader) {
  final rawFocus = reader.source['focusTitles'];
  final focusTitles = <String>[];
  if (rawFocus is List) {
    for (final item in rawFocus) {
      if (item is String && item.trim().isNotEmpty) {
        focusTitles.add(item.trim());
      }
    }
  }
  return AiMessageEventDto(
    eventId: reader.requiredInt64String('eventId'),
    eventType: reader.protoString('eventType'),
    startUtc: reader.requiredUnixDateTime('startUtcMs'),
    title: reader.protoString('title'),
    content: reader.protoString('content'),
    imageUrl: reader.protoString('imageUrl'),
    hasCloudVideo: reader.protoBool('hasCloudVideo'),
    videoUrl: reader.protoString('videoUrl'),
    focusTitles: List<String>.unmodifiable(focusTitles),
    scoreDescription: reader.protoString('scoreDescription'),
    serviceId: reader.protoInt('serviceId'),
  );
}

AiDailySummaryDto _parseSummary(_AiJsonReader reader) {
  final rawPrimary = reader.source['primaryList'];
  final primaryList = <AiSummaryPrimaryItemDto>[];
  if (rawPrimary is List) {
    for (final item in rawPrimary) {
      if (item is! Map) {
        throw const FormatException('primaryList must contain objects.');
      }
      final itemReader = _AiJsonReader(
        item.map((key, value) => MapEntry(key.toString(), value)),
      );
      primaryList.add(
        AiSummaryPrimaryItemDto(
          paragraph: itemReader.requiredString('paragraph'),
          title: itemReader.protoString('title'),
          content: itemReader.protoString('content'),
          messageCount: itemReader.protoInt64('messageCount'),
        ),
      );
    }
  }
  return AiDailySummaryDto(
    summaryId: reader.requiredString('summaryId'),
    dateUtc: reader.requiredUnixDateTime('date'),
    shortContent: reader.protoString('shortContent'),
    diary: reader.protoString('diary'),
    primaryList: List<AiSummaryPrimaryItemDto>.unmodifiable(primaryList),
    createdAtUtc: reader.requiredUnixDateTime('createdAt'),
  );
}

List<AiCustomFocusItemDto> _parseFocusItems(_AiJsonReader reader) {
  final raw = reader.source['items'];
  if (raw is! List) throw const FormatException('items must be an array.');
  return raw
      .map((item) {
        if (item is! Map) {
          throw const FormatException('items must contain objects.');
        }
        return _parseFocusItem(
          _AiJsonReader(
            item.map((key, value) => MapEntry(key.toString(), value)),
          ),
        );
      })
      .toList(growable: false);
}

AiCustomFocusItemDto _parseFocusItem(_AiJsonReader reader) {
  return AiCustomFocusItemDto(
    id: reader.requiredString('id'),
    title: reader.requiredString('title'),
    content: reader.requiredString('content'),
    enabled: reader.requiredBool('enabled'),
  );
}

/// 解析日历标记接口的 `days` 字段：int64 毫秒字符串数组 → UTC 零点列表。
List<DateTime> _parseUtcDays(_AiJsonReader reader) {
  final rawDays = reader.source['days'];
  if (rawDays is! List) throw const FormatException('days must be an array.');
  final days = <DateTime>[];
  for (final raw in rawDays) {
    if (raw is! String) {
      throw const FormatException('days must contain int64 strings.');
    }
    final milliseconds = int.tryParse(raw);
    if (milliseconds == null || milliseconds < 0) {
      throw const FormatException('days must contain int64 strings.');
    }
    days.add(DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true));
  }
  return List<DateTime>.unmodifiable(days);
}

AiSummaryTaskStatus _summaryStatus(String raw) => switch (raw) {
  'generating' => AiSummaryTaskStatus.generating,
  'completed' => AiSummaryTaskStatus.completed,
  'failed' => AiSummaryTaskStatus.failed,
  _ => AiSummaryTaskStatus.idle,
};

String _utcDateKey(DateTime value) {
  final utc = value.toUtc();
  return _dateKey(utc);
}

String _dateKey(DateTime value) {
  final year = value.year.toString().padLeft(4, '0');
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

final class _AiJsonReader {
  const _AiJsonReader(this.source);

  final Map<String, Object?> source;

  String requiredString(String key) {
    final value = source[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('$key must be a non-empty string.');
    }
    return value;
  }

  String protoString(String key) {
    final value = source[key];
    if (value == null) return '';
    if (value is! String) throw FormatException('$key must be a string.');
    return value;
  }

  bool protoBool(String key) {
    final value = source[key];
    if (value == null) return false;
    if (value is! bool) throw FormatException('$key must be a boolean.');
    return value;
  }

  bool requiredBool(String key) {
    final value = source[key];
    if (value is! bool) throw FormatException('$key must be a boolean.');
    return value;
  }

  int requiredInt(String key) {
    final value = source[key];
    if (value is! int) throw FormatException('$key must be an integer.');
    return value;
  }

  int protoInt(String key) {
    final value = source[key];
    if (value == null) return 0;
    if (value is! int) throw FormatException('$key must be an integer.');
    return value;
  }

  /// protobuf int64 字段按 JSON 标准编码为十进制字符串；缺失或非法按 0 处理。
  int protoInt64(String key) {
    final value = source[key];
    if (value == null || value == '') return 0;
    if (value is! String) {
      throw FormatException('$key must be an int64 string.');
    }
    final parsed = int.tryParse(value);
    if (parsed == null) throw FormatException('$key must be an int64 string.');
    return parsed;
  }

  String requiredInt64String(String key) {
    final value = source[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('$key must be an int64 string.');
    }
    final parsed = int.tryParse(value);
    if (parsed == null) throw FormatException('$key must be an int64 string.');
    return value;
  }

  DateTime requiredUnixDateTime(String key) {
    final value = optionalUnixDateTime(key);
    if (value == null) throw FormatException('$key is required.');
    return value;
  }

  DateTime? optionalUnixDateTime(String key) {
    final value = source[key];
    if (value == null || value == '' || value == '0') return null;
    if (value is! String) {
      throw FormatException('$key must be a Unix milliseconds string.');
    }
    final milliseconds = int.tryParse(value);
    if (milliseconds == null || milliseconds < 0) {
      throw FormatException('$key must be a Unix milliseconds string.');
    }
    return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
  }
}
