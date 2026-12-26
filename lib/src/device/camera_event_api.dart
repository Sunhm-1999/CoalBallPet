// 毛球摄像机「今日动态」事件接口（DTO 层）。
//
// 只做 HTTP path、query 参数与 JSON -> DTO 解析，不含业务语义；
// 契约见服务端 `docs/device_detect_event_query_api.md`（2026-08-21）。
// 注意：protobuf int64 字段在 JSON 中一律是字符串，需先 int.parse。
// 2026-08-21 契约变更：两个接口请求参数由 deviceId 改为设备 license，
// 响应顶层新增 license 回显字段。

import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import 'camera_event_models.dart';

/// 事件列表页 DTO。
final class CameraEventPageDto {
  const CameraEventPageDto({
    required this.license,
    required this.total,
    required this.cursorTimestamp,
    required this.cursorEventId,
    required this.hasMore,
    required this.events,
  });

  /// 本次查询的设备 license（服务端回显请求参数）。
  final String license;

  final int total;
  final int cursorTimestamp;
  final int cursorEventId;
  final bool hasMore;
  final List<CameraEventDto> events;

  CameraEventPage toDomain() {
    return CameraEventPage(
      license: license,
      total: total,
      cursorTimestamp: cursorTimestamp,
      cursorEventId: cursorEventId,
      hasMore: hasMore,
      events: List<CameraEvent>.unmodifiable(
        events.map((event) => event.toDomain()),
      ),
    );
  }
}

/// 事件日历标记 DTO。
final class CameraEventDaysDto {
  const CameraEventDaysDto({required this.license, required this.days});

  /// 本次查询的设备 license（服务端回显请求参数）。
  final String license;

  /// 有事件的 UTC 自然日（UTC 零点毫秒，升序去重）。
  final List<DateTime> days;

  CameraEventDays toDomain() {
    return CameraEventDays(
      license: license,
      days: List<DateTime>.unmodifiable(days),
    );
  }
}

/// 单条宠物侦测事件 DTO。
final class CameraEventDto {
  const CameraEventDto({
    required this.eventId,
    required this.eventType,
    required this.startUtc,
    required this.hasRecord,
    required this.segments,
    required this.recordStartUtc,
    required this.recordEndUtc,
    required this.imageSize,
    required this.imageUrl,
    required this.hasVideo,
    required this.videoFileId,
    required this.videoUrl,
    required this.videoSize,
    required this.aiAnalysis,
    required this.focusTitles,
  });

  final int eventId;
  final String eventType;
  final DateTime startUtc;
  final bool hasRecord;
  final List<CameraEventSegmentDto> segments;
  final DateTime? recordStartUtc;
  final DateTime? recordEndUtc;
  final int imageSize;
  final String imageUrl;
  final bool hasVideo;
  final String videoFileId;
  final String videoUrl;
  final int videoSize;

  /// 全能 AI 图片分析结果 JSON 原文；空串表示该事件没有 AI 分析。
  final String aiAnalysis;

  /// 命中的自定义关注名称（如 `快递送达`）；缺失按空数组。
  final List<String> focusTitles;

  CameraEvent toDomain() {
    return CameraEvent(
      eventId: eventId,
      eventType: eventType,
      startUtc: startUtc,
      hasRecord: hasRecord,
      segments: List<CameraEventSegment>.unmodifiable(
        segments.map((segment) => segment.toDomain()),
      ),
      recordStartUtc: recordStartUtc,
      recordEndUtc: recordEndUtc,
      imageSize: imageSize,
      imageUrl: imageUrl,
      hasVideo: hasVideo,
      videoFileId: videoFileId,
      videoUrl: videoUrl,
      videoSize: videoSize,
      aiAnalysis: CameraEventAiAnalysis.tryParse(aiAnalysis),
      focusTitles: List<String>.unmodifiable(focusTitles),
    );
  }
}

/// 录像分段 DTO。
final class CameraEventSegmentDto {
  const CameraEventSegmentDto({
    required this.segmentSeq,
    required this.recordSource,
  });

  final int segmentSeq;
  final CameraEventRecordSource recordSource;

  CameraEventSegment toDomain() =>
      CameraEventSegment(segmentSeq: segmentSeq, recordSource: recordSource);
}

final class CameraEventApi {
  const CameraEventApi(this._client);

  static const queryEventDaysPath = '/furball_home/devices/events/days';
  static const queryEventsPath = '/furball_home/devices/events';
  static const _maxPageSize = 30;

  final AuthenticatedApiClient _client;

  /// QueryEventDays：返回查询窗口内存在抓图已就绪事件的 UTC 自然日
  /// （UTC 零点毫秒，升序去重）。
  Future<CameraEventDaysDto> queryEventDays({
    required String license,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  }) async {
    final deviceLicense = license.trim();
    if (deviceLicense.isEmpty) {
      throw ArgumentError.value(license, 'license', 'Must not be empty.');
    }
    final start = _utcDateOnly(startDateUtc);
    final end = _utcDateOnly(endDateUtc);
    if (start.isAfter(end)) {
      throw ArgumentError('startDateUtc must not be after endDateUtc.');
    }
    final response = await _client.getJson(
      queryEventDaysPath,
      query: <String, String>{
        'license': deviceLicense,
        'startDate': _utcDateKey(start),
        'endDate': _utcDateKey(end),
      },
      cancellation: cancellation,
    );
    final reader = _CameraEventJsonReader(response);
    final responseLicense = reader.requiredString('license');
    final rawDays = reader.source['days'];
    if (rawDays is! List) {
      throw const FormatException('days must be an array.');
    }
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
    for (var i = 1; i < days.length; i++) {
      if (days[i].isBefore(days[i - 1])) {
        throw const FormatException('days must be ascending.');
      }
      if (days[i] == days[i - 1]) {
        throw const FormatException('days must not contain duplicates.');
      }
    }
    return CameraEventDaysDto(
      license: responseLicense,
      days: List<DateTime>.unmodifiable(days),
    );
  }

  /// QueryEvents：返回设备在时间窗内时间倒序的事件列表（双游标分页）。
  ///
  /// [limit] 单页 1~30；`withCover` 建议始终显式传 `true` 以拿到抓图地址；
  /// [focusId] 为可选自定义关注项 id（UUID v7 字符串），命中时只返回
  /// 关联该关注的事件。
  Future<CameraEventPageDto> queryEvents({
    required String license,
    required DateTime startUtc,
    required DateTime endUtc,
    int cursorTimestamp = 0,
    int cursorEventId = 0,
    int limit = 20,
    bool withCover = true,
    String? focusId,
    RequestCancellation? cancellation,
  }) async {
    final deviceLicense = license.trim();
    if (deviceLicense.isEmpty) {
      throw ArgumentError.value(license, 'license', 'Must not be empty.');
    }
    if (!startUtc.isBefore(endUtc)) {
      throw ArgumentError('startUtc must be before endUtc.');
    }
    if (limit < 1 || limit > _maxPageSize) {
      throw ArgumentError.value(limit, 'limit', 'Must be from 1 to 30.');
    }
    if (cursorTimestamp < 0 || cursorEventId < 0) {
      throw ArgumentError('Cursors must not be negative.');
    }
    final response = await _client.getJson(
      queryEventsPath,
      query: <String, String>{
        'license': deviceLicense,
        'startUtcMs': '${startUtc.toUtc().millisecondsSinceEpoch}',
        'endUtcMs': '${endUtc.toUtc().millisecondsSinceEpoch}',
        'cursorTimestamp': '$cursorTimestamp',
        'cursorEventId': '$cursorEventId',
        'limit': '$limit',
        'withCover': withCover ? 'true' : 'false',
        'focusId': ?focusId,
      },
      cancellation: cancellation,
    );
    final reader = _CameraEventJsonReader(response);
    final responseLicense = reader.requiredString('license');
    final total = reader.requiredInt64('total');
    final cursorTimestampValue = reader.requiredInt64('cursorTimestamp');
    final cursorEventIdValue = reader.requiredInt64('cursorEventId');
    final hasMore = reader.requiredBool('hasMore');
    final rawEvents = reader.source['events'];
    if (rawEvents is! List) {
      throw const FormatException('events must be an array.');
    }
    final events = rawEvents
        .map((item) {
          if (item is! Map) {
            throw const FormatException('events must contain objects.');
          }
          final eventReader = _CameraEventJsonReader(
            item.map((key, value) => MapEntry(key.toString(), value)),
          );
          return _parseEvent(eventReader);
        })
        .toList(growable: false);
    if (total < 0 ||
        cursorTimestampValue < 0 ||
        cursorEventIdValue < 0 ||
        total < events.length) {
      throw const FormatException('Event pagination metadata is invalid.');
    }
    return CameraEventPageDto(
      license: responseLicense,
      total: total,
      cursorTimestamp: cursorTimestampValue,
      cursorEventId: cursorEventIdValue,
      hasMore: hasMore,
      events: events,
    );
  }
}

CameraEventDto _parseEvent(_CameraEventJsonReader reader) {
  final rawFocusTitles = reader.source['focusTitles'];
  final focusTitles = <String>[];
  if (rawFocusTitles is List) {
    for (final item in rawFocusTitles) {
      if (item is String && item.trim().isNotEmpty) {
        focusTitles.add(item.trim());
      }
    }
  }
  return CameraEventDto(
    eventId: reader.requiredInt64('eventId'),
    eventType: reader.protoString('eventType'),
    startUtc: reader.requiredUnixDateTime('startUtcMs'),
    hasRecord: reader.protoBool('hasRecord'),
    segments: _parseSegments(reader),
    recordStartUtc: reader.optionalUnixDateTime('recordStartUtcMs'),
    recordEndUtc: reader.optionalUnixDateTime('recordEndUtcMs'),
    imageSize: reader.requiredInt64('imageSize'),
    imageUrl: reader.protoString('imageUrl'),
    hasVideo: reader.protoBool('hasVideo'),
    videoFileId: reader.protoString('videoFileId'),
    videoUrl: reader.protoString('videoUrl'),
    videoSize: reader.requiredInt64('videoSize'),
    aiAnalysis: reader.protoString('aiAnalysis'),
    focusTitles: List<String>.unmodifiable(focusTitles),
  );
}

List<CameraEventSegmentDto> _parseSegments(_CameraEventJsonReader reader) {
  final raw = reader.source['segments'];
  if (raw is! List) {
    throw const FormatException('segments must be an array.');
  }
  return raw
      .map((item) {
        if (item is! Map) {
          throw const FormatException('segments must contain objects.');
        }
        final segmentReader = _CameraEventJsonReader(
          item.map((key, value) => MapEntry(key.toString(), value)),
        );
        return CameraEventSegmentDto(
          segmentSeq: segmentReader.requiredInt('segmentSeq'),
          recordSource: _recordSource(
            segmentReader.protoString('recordSource'),
          ),
        );
      })
      .toList(growable: false);
}

CameraEventRecordSource _recordSource(String raw) => switch (raw) {
  'local' => CameraEventRecordSource.local,
  'cloud' => CameraEventRecordSource.cloud,
  _ => CameraEventRecordSource.unknown,
};

DateTime _utcDateOnly(DateTime value) {
  final utc = value.toUtc();
  return DateTime.utc(utc.year, utc.month, utc.day);
}

String _utcDateKey(DateTime value) {
  final year = value.year.toString().padLeft(4, '0');
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

final class _CameraEventJsonReader {
  const _CameraEventJsonReader(this.source);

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

  int requiredInt64(String key) {
    final value = source[key];
    if (value is! String) {
      throw FormatException('$key must be an int64 string.');
    }
    final parsed = int.tryParse(value);
    if (parsed == null) throw FormatException('$key must be an int64 string.');
    return parsed;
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
