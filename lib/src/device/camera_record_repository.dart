// 毛球摄像机「卡回看」设备直查数据源。
//
// 生产装配只允许走 [RemoteCameraRecordRepository]；[PreviewCameraRecordRepository]
// 仅供测试与显式 preview 使用（数据来自 `camera_feed_mock_data.dart`），
// 请求失败时不允许回退到 Preview 显示成功。

import '../config/app_config.dart';
import '../data/camera_feed_mock_data.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'camera_record_api.dart';
import 'camera_record_models.dart';
import 'device_repository.dart';

/// 卡回看设备直查能力（录像日历/录像片段/事件日历/事件列表）。
abstract interface class CameraRecordRepository {
  /// QueryRecordDays：查询窗口内设备存在录像的 UTC 自然日。
  Future<DeviceResult<RecordCalendarDays>> getRecordDays({
    required String license,
    int cameraId = 0,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  });

  /// QueryRecordSegments：查询时间窗内录像片段（单页，时间游标）。
  Future<DeviceResult<RecordSegmentsPage>> getRecordSegments({
    required String license,
    int cameraId = 0,
    required DateTime startUtc,
    required DateTime endUtc,
    int cursorStartUtcMs = 0,
    int limit = 50,
    RequestCancellation? cancellation,
  });

  /// QueryEventDays：查询窗口内设备事件索引存在事件的 UTC 自然日。
  Future<DeviceResult<RecordCalendarDays>> getDeviceEventDays({
    required String license,
    int cameraId = 0,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  });

  /// QueryEvents：按单个 UTC 自然日查询设备事件列表（时间倒序，
  /// offset/limit 分页）。默认显式请求抓图（`withCover=true`）。
  Future<DeviceResult<DeviceEventPage>> getDeviceEvents({
    required String license,
    int cameraId = 0,
    required DateTime dateUtc,
    int offset = 0,
    int limit = 30,
    bool withCover = true,
    RequestCancellation? cancellation,
  });
}

final class RemoteCameraRecordRepository implements CameraRecordRepository {
  const RemoteCameraRecordRepository(this._api);

  final CameraRecordApi _api;

  @override
  Future<DeviceResult<RecordCalendarDays>> getRecordDays({
    required String license,
    int cameraId = 0,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .queryRecordDays(
          license: license,
          cameraId: cameraId,
          startDateUtc: startDateUtc,
          endDateUtc: endDateUtc,
          cancellation: cancellation,
        )
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<RecordSegmentsPage>> getRecordSegments({
    required String license,
    int cameraId = 0,
    required DateTime startUtc,
    required DateTime endUtc,
    int cursorStartUtcMs = 0,
    int limit = 50,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .queryRecordSegments(
          license: license,
          cameraId: cameraId,
          startUtc: startUtc,
          endUtc: endUtc,
          cursorStartUtcMs: cursorStartUtcMs,
          limit: limit,
          cancellation: cancellation,
        )
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<RecordCalendarDays>> getDeviceEventDays({
    required String license,
    int cameraId = 0,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .queryDeviceEventDays(
          license: license,
          cameraId: cameraId,
          startDateUtc: startDateUtc,
          endDateUtc: endDateUtc,
          cancellation: cancellation,
        )
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<DeviceEventPage>> getDeviceEvents({
    required String license,
    int cameraId = 0,
    required DateTime dateUtc,
    int offset = 0,
    int limit = 30,
    bool withCover = true,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .queryDeviceEvents(
          license: license,
          cameraId: cameraId,
          dateUtc: dateUtc,
          offset: offset,
          limit: limit,
          withCover: withCover,
          cancellation: cancellation,
        )
        .then((dto) => dto.toDomain()),
  );

  Future<DeviceResult<T>> _perform<T>(Future<T> Function() request) async {
    try {
      return DeviceSucceeded<T>(await request());
    } on ApiException catch (error, stackTrace) {
      return DeviceFailed<T>(_mapApiFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return DeviceFailed<T>(
        DeviceFailure(
          kind: DeviceFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return DeviceFailed<T>(
        DeviceFailure(
          kind: DeviceFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  DeviceFailure _mapApiFailure(ApiException error, StackTrace stackTrace) {
    return switch (error.failure) {
      ApiCancelledFailure() => const DeviceFailure(
        kind: DeviceFailureKind.cancelled,
      ),
      ApiTimeoutFailure() => DeviceFailure(
        kind: DeviceFailureKind.timeout,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiConnectionFailure() => DeviceFailure(
        kind: DeviceFailureKind.connection,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiUnsupportedFailure() => DeviceFailure(
        kind: DeviceFailureKind.unsupportedPlatform,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiContractFailure() => DeviceFailure(
        kind: DeviceFailureKind.contract,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiServerFailure(:final statusCode, :final code) => DeviceFailure(
        kind: _serverFailureKind(statusCode, code),
        serverCode: code,
        cause: error,
        stackTrace: stackTrace,
      ),
    };
  }

  DeviceFailureKind _serverFailureKind(int statusCode, String? code) {
    return switch (code) {
      'AUTH_UNAUTHENTICATED' ||
      'AUTH_REFRESH_TOKEN_INVALID' ||
      'COMMON_UNAUTHENTICATED' => DeviceFailureKind.unauthenticated,
      'AUTH_PERMISSION_DENIED' ||
      'DEVICE_ACCESS_DENIED' => DeviceFailureKind.permissionDenied,
      'DEVICE_NOT_FOUND' ||
      'RESOURCE_NOT_FOUND' ||
      'DEVICE_RESOURCE_NOT_FOUND' => DeviceFailureKind.notFound,
      'DEVICE_REQUEST_FIELD_INVALID' ||
      'REQUEST_INVALID' => DeviceFailureKind.validation,
      'DEVICE_QUERY_REJECTED' => DeviceFailureKind.deviceRejected,
      'RATE_LIMITED' || 'AUTH_RATE_LIMITED' => DeviceFailureKind.rateLimited,
      'REQUEST_CANCELED' => DeviceFailureKind.cancelled,
      'UPSTREAM_TIMEOUT' => DeviceFailureKind.timeout,
      'DEVICE_DEPENDENCY_FAILED' ||
      'AUTH_SERVICE_UNAVAILABLE' ||
      'UPSTREAM_UNAVAILABLE' ||
      'INTERNAL_ERROR' => DeviceFailureKind.serviceUnavailable,
      _ when statusCode == 401 => DeviceFailureKind.unauthenticated,
      _ when statusCode == 403 => DeviceFailureKind.permissionDenied,
      _ when statusCode == 404 => DeviceFailureKind.notFound,
      _ when statusCode == 412 => DeviceFailureKind.deviceRejected,
      _ when statusCode == 429 => DeviceFailureKind.rateLimited,
      _ when statusCode >= 500 => DeviceFailureKind.serviceUnavailable,
      _ => DeviceFailureKind.unknown,
    };
  }
}

/// Preview 数据源：复用 HTML 原型同源 mock（`camera_feed_mock_data.dart`），
/// 仅测试与显式 preview 使用，生产装配不注入。
final class PreviewCameraRecordRepository implements CameraRecordRepository {
  const PreviewCameraRecordRepository({this.language = AppLanguage.chinese});

  /// 演示事件文案的语言；缺省中文，装配侧传当前 App 语言。
  final AppLanguage language;

  @override
  Future<DeviceResult<RecordCalendarDays>> getRecordDays({
    required String license,
    int cameraId = 0,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<RecordCalendarDays>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<RecordCalendarDays>(
      _previewDays(license, startDateUtc, endDateUtc),
    );
  }

  @override
  Future<DeviceResult<RecordCalendarDays>> getDeviceEventDays({
    required String license,
    int cameraId = 0,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<RecordCalendarDays>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<RecordCalendarDays>(
      _previewDays(license, startDateUtc, endDateUtc),
    );
  }

  @override
  Future<DeviceResult<RecordSegmentsPage>> getRecordSegments({
    required String license,
    int cameraId = 0,
    required DateTime startUtc,
    required DateTime endUtc,
    int cursorStartUtcMs = 0,
    int limit = 50,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<RecordSegmentsPage>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final localDay = _localDateOnly(startUtc.toLocal());
    final segments = <RecordSegment>[
      RecordSegment(
        seq: 1,
        type: RecordSegmentType.continuous,
        startUtc: DateTime.utc(localDay.year, localDay.month, localDay.day),
        endUtc: DateTime.utc(localDay.year, localDay.month, localDay.day + 1),
        eventType: 0,
      ),
    ];
    for (final message in cameraFeedMessagesForDate(
      localDay,
      language: language,
    )) {
      final parts = message.time.split(':');
      final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
      final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
      final start = DateTime.utc(
        localDay.year,
        localDay.month,
        localDay.day,
        hour,
        minute,
      );
      segments.add(
        RecordSegment(
          seq: 100 + segments.length,
          type: RecordSegmentType.event,
          startUtc: start.subtract(const Duration(minutes: 2)),
          endUtc: start.add(const Duration(minutes: 2)),
          eventType: 2,
        ),
      );
    }
    segments.sort((a, b) => a.startUtc.compareTo(b.startUtc));
    return DeviceSucceeded<RecordSegmentsPage>(
      RecordSegmentsPage(
        license: license,
        startUtcMs: startUtc,
        endUtcMs: endUtc,
        truncated: false,
        nextStartUtcMs: 0,
        segments: List<RecordSegment>.unmodifiable(segments),
      ),
    );
  }

  @override
  Future<DeviceResult<DeviceEventPage>> getDeviceEvents({
    required String license,
    int cameraId = 0,
    required DateTime dateUtc,
    int offset = 0,
    int limit = 30,
    bool withCover = true,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceEventPage>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final localDay = _localDateOnly(dateUtc.toLocal());
    final messages = cameraFeedMessagesForDate(localDay, language: language);
    final events = <DeviceEventItem>[];
    for (var i = 0; i < messages.length; i++) {
      final message = messages[i];
      final parts = message.time.split(':');
      final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
      final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
      final start = DateTime.utc(
        localDay.year,
        localDay.month,
        localDay.day,
        hour,
        minute,
      );
      events.add(
        DeviceEventItem(
          eventId: start.millisecondsSinceEpoch + i,
          eventType: 2,
          startUtc: start,
          endUtc: start.add(const Duration(minutes: 1)),
          snapshotSize: 0,
          imageUrl: withCover ? (message.imageUrl ?? '') : '',
        ),
      );
    }
    events.sort((a, b) => b.startUtc.compareTo(a.startUtc));
    return DeviceSucceeded<DeviceEventPage>(
      DeviceEventPage(
        license: license,
        date: dateUtc,
        total: events.length,
        offset: offset,
        limit: limit,
        events: List<DeviceEventItem>.unmodifiable(events),
      ),
    );
  }

  RecordCalendarDays _previewDays(
    String license,
    DateTime startDateUtc,
    DateTime endDateUtc,
  ) {
    final days = <DateTime>{};
    final start = _localDateOnly(startDateUtc.toLocal());
    final end = _localDateOnly(endDateUtc.toLocal());
    for (
      var day = start;
      !day.isAfter(end);
      day = day.add(const Duration(days: 1))
    ) {
      if (cameraFeedHasMessages(day)) {
        days.add(DateTime.utc(day.year, day.month, day.day));
      }
    }
    final sorted = days.toList()..sort();
    return RecordCalendarDays(
      license: license,
      days: List<DateTime>.unmodifiable(sorted),
    );
  }
}

DateTime _localDateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);
