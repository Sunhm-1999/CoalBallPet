// 毛球摄像机「卡回看」设备直查接口（DTO 层）。
//
// 只做 HTTP path、query 参数与 JSON -> DTO 解析，不含业务语义；
// 契约见服务端 `docs/device_direct_query_api.md`（2026-08-24）。
// 注意：protobuf int64 字段在 JSON 中一律是字符串，需先 int.parse；
// int32/bool 直接按 JSON 类型解析。
//
// ⚠️ 本组接口与「平台事件存储版」`CameraEventApi`（`/devices/events...`）
// 完全独立，不要复用对方的请求参数。

import '../auth/authenticated_api_client.dart';
import '../config/app_log.dart';
import '../network/api_transport_types.dart';
import 'camera_record_models.dart';

/// 设备直查接口的请求参数日志；开关与 release 短路统一走 [appLogEnabled]
/// （此前只读 `FURBALL_API_LOGS` 而不判 `kDebugMode`，release 包会照打）。
void _logRecordRequest(String path, Map<String, String> query) =>
    appLog('FURBALL_CAMERA_RECORD GET $path $query');

/// 录像/事件日历标记 DTO。
final class RecordCalendarDaysDto {
  const RecordCalendarDaysDto({required this.license, required this.days});

  /// 本次查询的设备 license（服务端回显请求参数）。
  final String license;

  /// 有录像/事件的 UTC 自然日（UTC 零点毫秒，升序去重）。
  final List<DateTime> days;

  RecordCalendarDays toDomain() {
    return RecordCalendarDays(
      license: license,
      days: List<DateTime>.unmodifiable(days),
    );
  }
}

/// 录像片段 DTO。
final class RecordSegmentDto {
  const RecordSegmentDto({
    required this.seq,
    required this.type,
    required this.startUtc,
    required this.endUtc,
    required this.eventType,
  });

  final int seq;
  final RecordSegmentType type;
  final DateTime startUtc;
  final DateTime endUtc;
  final int eventType;

  RecordSegment toDomain() => RecordSegment(
    seq: seq,
    type: type,
    startUtc: startUtc,
    endUtc: endUtc,
    eventType: eventType,
  );
}

/// 录像片段分页 DTO。
final class RecordSegmentsPageDto {
  const RecordSegmentsPageDto({
    required this.license,
    required this.startUtcMs,
    required this.endUtcMs,
    required this.truncated,
    required this.nextStartUtcMs,
    required this.segments,
  });

  final String license;
  final DateTime startUtcMs;
  final DateTime endUtcMs;
  final bool truncated;
  final int nextStartUtcMs;
  final List<RecordSegmentDto> segments;

  RecordSegmentsPage toDomain() {
    return RecordSegmentsPage(
      license: license,
      startUtcMs: startUtcMs,
      endUtcMs: endUtcMs,
      truncated: truncated,
      nextStartUtcMs: nextStartUtcMs,
      segments: List<RecordSegment>.unmodifiable(
        segments.map((segment) => segment.toDomain()),
      ),
    );
  }
}

/// 设备事件 DTO。
final class DeviceEventItemDto {
  const DeviceEventItemDto({
    required this.eventId,
    required this.eventType,
    required this.startUtc,
    required this.endUtc,
    required this.snapshotSize,
    required this.imageUrl,
  });

  final int eventId;
  final int eventType;
  final DateTime startUtc;
  final DateTime endUtc;
  final int snapshotSize;
  final String imageUrl;

  DeviceEventItem toDomain() => DeviceEventItem(
    eventId: eventId,
    eventType: eventType,
    startUtc: startUtc,
    endUtc: endUtc,
    snapshotSize: snapshotSize,
    imageUrl: imageUrl,
  );
}

/// 设备事件列表分页 DTO。
final class DeviceEventPageDto {
  const DeviceEventPageDto({
    required this.license,
    required this.date,
    required this.total,
    required this.offset,
    required this.limit,
    required this.events,
  });

  final String license;
  final DateTime date;
  final int total;
  final int offset;
  final int limit;
  final List<DeviceEventItemDto> events;

  DeviceEventPage toDomain() {
    return DeviceEventPage(
      license: license,
      date: date,
      total: total,
      offset: offset,
      limit: limit,
      events: List<DeviceEventItem>.unmodifiable(
        events.map((event) => event.toDomain()),
      ),
    );
  }
}

final class CameraRecordApi {
  const CameraRecordApi(this._client);

  static const queryRecordDaysPath = '/furball_home/devices/records/calendar';
  static const queryRecordSegmentsPath =
      '/furball_home/devices/records/segments';
  static const queryDeviceEventDaysPath =
      '/furball_home/devices/device_events/calendar';
  static const queryDeviceEventsPath = '/furball_home/devices/device_events';

  /// 设备直查为同步下发，设备处理 + 网络往返最长约 8 秒，
  /// 客户端 HTTP 超时固定 ≥15 秒（不走全局 5 秒默认值）。
  static const timeout = Duration(seconds: 15);

  static const _segmentPageSize = 50;
  static const _eventPageSize = 30;

  final AuthenticatedApiClient _client;

  /// QueryRecordDays：查询窗口内设备存在录像的 UTC 自然日。
  Future<RecordCalendarDaysDto> queryRecordDays({
    required String license,
    int cameraId = 0,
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
    if (cameraId < 0) {
      throw ArgumentError.value(cameraId, 'cameraId', 'Must not be negative.');
    }
    final query = <String, String>{
      'license': deviceLicense,
      'cameraId': '$cameraId',
      'startDate': _utcDateKey(start),
      'endDate': _utcDateKey(end),
    };
    _logRecordRequest(queryRecordDaysPath, query);
    final response = await _client.getJson(
      queryRecordDaysPath,
      query: query,
      timeout: timeout,
      cancellation: cancellation,
    );
    return _parseCalendarDays(response);
  }

  /// QueryRecordSegments：查询时间窗内录像片段明细（单页，时间游标）。
  Future<RecordSegmentsPageDto> queryRecordSegments({
    required String license,
    int cameraId = 0,
    required DateTime startUtc,
    required DateTime endUtc,
    int cursorStartUtcMs = 0,
    int limit = _segmentPageSize,
    RequestCancellation? cancellation,
  }) async {
    final deviceLicense = license.trim();
    if (deviceLicense.isEmpty) {
      throw ArgumentError.value(license, 'license', 'Must not be empty.');
    }
    if (!startUtc.isBefore(endUtc)) {
      throw ArgumentError('startUtc must be before endUtc.');
    }
    if (cameraId < 0 || cursorStartUtcMs < 0) {
      throw ArgumentError(
        'cameraId and cursorStartUtcMs must not be negative.',
      );
    }
    if (limit < 1 || limit > 100) {
      throw ArgumentError.value(limit, 'limit', 'Must be from 1 to 100.');
    }
    final query = <String, String>{
      'license': deviceLicense,
      'cameraId': '$cameraId',
      'startUtcMs': '${startUtc.toUtc().millisecondsSinceEpoch}',
      'endUtcMs': '${endUtc.toUtc().millisecondsSinceEpoch}',
      'cursorStartUtcMs': '$cursorStartUtcMs',
      'limit': '$limit',
    };
    _logRecordRequest(queryRecordSegmentsPath, query);
    final response = await _client.getJson(
      queryRecordSegmentsPath,
      query: query,
      timeout: timeout,
      cancellation: cancellation,
    );
    final reader = _CameraRecordJsonReader(response);
    final responseLicense = reader.requiredString('license');
    final startUtcMs = reader.requiredUnixDateTime('startUtcMs');
    final endUtcMs = reader.requiredUnixDateTime('endUtcMs');
    final truncated = reader.requiredBool('truncated');
    final nextStartUtcMs = reader.requiredInt64('nextStartUtcMs');
    if (!startUtcMs.isBefore(endUtcMs) || nextStartUtcMs < 0) {
      throw const FormatException('Segments page window or cursor is invalid.');
    }
    final rawSegments = reader.source['segments'];
    if (rawSegments is! List) {
      throw const FormatException('segments must be an array.');
    }
    final segments = rawSegments
        .map((item) {
          if (item is! Map) {
            throw const FormatException('segments must contain objects.');
          }
          final segmentReader = _CameraRecordJsonReader(
            item.map((key, value) => MapEntry(key.toString(), value)),
          );
          return RecordSegmentDto(
            seq: segmentReader.requiredInt('seq'),
            type: _segmentType(segmentReader.requiredString('type')),
            startUtc: segmentReader.requiredUnixDateTime('startUtcMs'),
            endUtc: segmentReader.requiredUnixDateTime('endUtcMs'),
            eventType: segmentReader.protoInt('eventType'),
          );
        })
        .toList(growable: false);
    return RecordSegmentsPageDto(
      license: responseLicense,
      startUtcMs: startUtcMs,
      endUtcMs: endUtcMs,
      truncated: truncated,
      nextStartUtcMs: nextStartUtcMs,
      segments: segments,
    );
  }

  /// QueryEventDays：查询窗口内设备事件索引存在事件的 UTC 自然日。
  Future<RecordCalendarDaysDto> queryDeviceEventDays({
    required String license,
    int cameraId = 0,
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
    if (cameraId < 0) {
      throw ArgumentError.value(cameraId, 'cameraId', 'Must not be negative.');
    }
    final query = <String, String>{
      'license': deviceLicense,
      'cameraId': '$cameraId',
      'startDate': _utcDateKey(start),
      'endDate': _utcDateKey(end),
    };
    _logRecordRequest(queryDeviceEventDaysPath, query);
    final response = await _client.getJson(
      queryDeviceEventDaysPath,
      query: query,
      timeout: timeout,
      cancellation: cancellation,
    );
    return _parseCalendarDays(response);
  }

  /// QueryEvents：按单个 UTC 自然日查询设备事件列表（offset/limit 分页，
  /// 时间倒序）。`withCover=true` 时后端按 EventID 回查抓图并填充
  /// `imageUrl`；false/缺省时 imageUrl 为空。
  Future<DeviceEventPageDto> queryDeviceEvents({
    required String license,
    int cameraId = 0,
    required DateTime dateUtc,
    int offset = 0,
    int limit = _eventPageSize,
    bool withCover = true,
    RequestCancellation? cancellation,
  }) async {
    final deviceLicense = license.trim();
    if (deviceLicense.isEmpty) {
      throw ArgumentError.value(license, 'license', 'Must not be empty.');
    }
    final day = _utcDateOnly(dateUtc);
    if (offset < 0) {
      throw ArgumentError.value(offset, 'offset', 'Must not be negative.');
    }
    if (limit < 1 || limit > 100) {
      throw ArgumentError.value(limit, 'limit', 'Must be from 1 to 100.');
    }
    if (cameraId < 0) {
      throw ArgumentError.value(cameraId, 'cameraId', 'Must not be negative.');
    }
    final query = <String, String>{
      'license': deviceLicense,
      'cameraId': '$cameraId',
      'date': _utcDateKey(day),
      'offset': '$offset',
      'limit': '$limit',
      'withCover': withCover ? 'true' : 'false',
    };
    _logRecordRequest(queryDeviceEventsPath, query);
    final response = await _client.getJson(
      queryDeviceEventsPath,
      query: query,
      timeout: timeout,
      cancellation: cancellation,
    );
    final reader = _CameraRecordJsonReader(response);
    final responseLicense = reader.requiredString('license');
    final date = reader.requiredUtcDateKey('date');
    final total = reader.requiredInt64('total');
    final responseOffset = reader.requiredInt('offset');
    final responseLimit = reader.requiredInt('limit');
    if (total < 0 || responseOffset < 0 || responseLimit < 1) {
      throw const FormatException('Event page metadata is invalid.');
    }
    final rawEvents = reader.source['events'];
    if (rawEvents is! List) {
      throw const FormatException('events must be an array.');
    }
    final events = rawEvents
        .map((item) {
          if (item is! Map) {
            throw const FormatException('events must contain objects.');
          }
          final eventReader = _CameraRecordJsonReader(
            item.map((key, value) => MapEntry(key.toString(), value)),
          );
          return DeviceEventItemDto(
            eventId: eventReader.requiredInt64('eventId'),
            eventType: eventReader.requiredInt('eventType'),
            startUtc: eventReader.requiredUnixDateTime('startUtcMs'),
            endUtc: eventReader.requiredUnixDateTime('endUtcMs'),
            snapshotSize: eventReader.requiredInt64('snapshotSize'),
            imageUrl: eventReader.protoString('imageUrl'),
          );
        })
        .toList(growable: false);
    return DeviceEventPageDto(
      license: responseLicense,
      date: date,
      total: total,
      offset: responseOffset,
      limit: responseLimit,
      events: events,
    );
  }

  RecordCalendarDaysDto _parseCalendarDays(Map<String, Object?> response) {
    final reader = _CameraRecordJsonReader(response);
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
    return RecordCalendarDaysDto(
      license: responseLicense,
      days: List<DateTime>.unmodifiable(days),
    );
  }
}

RecordSegmentType _segmentType(String raw) => switch (raw) {
  'Continuous' => RecordSegmentType.continuous,
  'Event' => RecordSegmentType.event,
  'Mixed' => RecordSegmentType.mixed,
  _ => RecordSegmentType.unknown,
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

final class _CameraRecordJsonReader {
  const _CameraRecordJsonReader(this.source);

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
    final value = source[key];
    if (value is! String) {
      throw FormatException('$key must be a Unix milliseconds string.');
    }
    final milliseconds = int.tryParse(value);
    if (milliseconds == null || milliseconds < 0) {
      throw FormatException('$key must be a Unix milliseconds string.');
    }
    return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
  }

  /// 解析 `YYYY-MM-DD` 形式的 UTC 自然日字符串（如事件列表的 `date`）。
  DateTime requiredUtcDateKey(String key) {
    final value = source[key];
    if (value is! String) {
      throw FormatException('$key must be a UTC date key string.');
    }
    final parts = value.split('-');
    if (parts.length != 3) {
      throw FormatException('$key must be a UTC date key string.');
    }
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) {
      throw FormatException('$key must be a UTC date key string.');
    }
    return DateTime.utc(year, month, day);
  }
}
