// 毛球摄像机「今日动态」事件数据源。
//
// 生产装配只允许走 [RemoteCameraEventRepository]；[PreviewCameraEventRepository]
// 仅供测试与显式 preview 使用（数据来自 `camera_feed_mock_data.dart`），
// 请求失败时不允许回退到 Preview 显示成功。

import '../auth/session_store.dart';
import '../config/app_config.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import '../data/camera_feed_mock_data.dart';
import 'camera_event_api.dart';
import 'camera_event_models.dart';
import 'device_repository.dart';

/// 摄像机事件查询能力。
abstract interface class CameraEventRepository {
  /// QueryEventDays：查询窗口内存在抓图已就绪事件的 UTC 自然日
  /// （UTC 零点毫秒，升序去重）。
  Future<DeviceResult<CameraEventDays>> getEventDays({
    required String license,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  });

  /// QueryEvents：查询设备在时间窗内时间倒序的事件（单页，双游标）。
  ///
  /// [focusId] 为可选自定义关注项 id（UUID v7 字符串），命中时只返回
  /// 关联该关注的事件。
  Future<DeviceResult<CameraEventPage>> getEvents({
    required String license,
    required DateTime startUtc,
    required DateTime endUtc,
    int cursorTimestamp = 0,
    int cursorEventId = 0,
    int limit = 20,
    String? focusId,
    RequestCancellation? cancellation,
  });
}

final class RemoteCameraEventRepository implements CameraEventRepository {
  const RemoteCameraEventRepository(this._api);

  final CameraEventApi _api;

  @override
  Future<DeviceResult<CameraEventDays>> getEventDays({
    required String license,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .queryEventDays(
          license: license,
          startDateUtc: startDateUtc,
          endDateUtc: endDateUtc,
          cancellation: cancellation,
        )
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<CameraEventPage>> getEvents({
    required String license,
    required DateTime startUtc,
    required DateTime endUtc,
    int cursorTimestamp = 0,
    int cursorEventId = 0,
    int limit = 20,
    String? focusId,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .queryEvents(
          license: license,
          startUtc: startUtc,
          endUtc: endUtc,
          cursorTimestamp: cursorTimestamp,
          cursorEventId: cursorEventId,
          limit: limit,
          withCover: true,
          focusId: focusId,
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
    } on SessionStoreException catch (error) {
      return DeviceFailed<T>(
        DeviceFailure(
          kind: DeviceFailureKind.sessionStorage,
          cause: error.cause,
          stackTrace: error.stackTrace,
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
      _ when statusCode == 429 => DeviceFailureKind.rateLimited,
      _ when statusCode >= 500 => DeviceFailureKind.serviceUnavailable,
      _ => DeviceFailureKind.unknown,
    };
  }
}

/// Preview 数据源：复用 HTML 原型同源 mock（`camera_feed_mock_data.dart`），
/// 仅测试与显式 preview 使用，生产装配不注入。
final class PreviewCameraEventRepository implements CameraEventRepository {
  const PreviewCameraEventRepository({this.language = AppLanguage.chinese});

  /// 演示事件文案的语言；缺省中文，装配侧传当前 App 语言。
  final AppLanguage language;

  @override
  Future<DeviceResult<CameraEventDays>> getEventDays({
    required String license,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<CameraEventDays>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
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
    return DeviceSucceeded<CameraEventDays>(
      CameraEventDays(
        license: license,
        days: List<DateTime>.unmodifiable(sorted),
      ),
    );
  }

  @override
  Future<DeviceResult<CameraEventPage>> getEvents({
    required String license,
    required DateTime startUtc,
    required DateTime endUtc,
    int cursorTimestamp = 0,
    int cursorEventId = 0,
    int limit = 20,
    String? focusId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<CameraEventPage>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final local = _localDateOnly(startUtc.toLocal());
    final messages = cameraFeedMessagesForDate(local, language: language);
    var source = messages;
    if (focusId != null) {
      // Preview 数据源没有关注概念：指定关注时按空结果处理，保持签名一致。
      source = const <CameraFeedMessage>[];
    }
    final events = <CameraEvent>[
      for (final message in source) _previewEvent(local, message),
    ];
    return DeviceSucceeded<CameraEventPage>(
      CameraEventPage(
        license: license,
        total: events.length,
        cursorTimestamp: 0,
        cursorEventId: 0,
        hasMore: false,
        events: List<CameraEvent>.unmodifiable(events),
      ),
    );
  }

  CameraEvent _previewEvent(DateTime localDay, CameraFeedMessage message) {
    final parts = message.time.split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    final local = DateTime(
      localDay.year,
      localDay.month,
      localDay.day,
      hour,
      minute,
    );
    return CameraEvent(
      eventId: local.millisecondsSinceEpoch,
      eventType: 'PetDetect',
      startUtc: local.toUtc(),
      hasRecord: false,
      segments: const <CameraEventSegment>[],
      imageSize: 0,
      imageUrl: message.imageUrl ?? '',
      hasVideo: false,
      videoUrl: message.videoUrl ?? '',
    );
  }
}

DateTime _localDateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);
