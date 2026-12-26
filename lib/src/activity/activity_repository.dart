import '../auth/session_store.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'activity_api.dart';
import 'activity_models.dart';
import 'activity_track_path.dart';

enum ActivityFailureKind {
  unauthenticated,
  permissionDenied,
  notFound,
  validation,
  cancelled,
  timeout,
  connection,
  serviceUnavailable,
  contract,
  unsupportedPlatform,
  sessionStorage,
  unknown,
}

final class ActivityFailure {
  const ActivityFailure({
    required this.kind,
    this.serverCode,
    this.cause,
    this.stackTrace,
  });

  final ActivityFailureKind kind;
  final String? serverCode;
  final Object? cause;
  final StackTrace? stackTrace;
}

sealed class ActivityResult<T> {
  const ActivityResult();
}

final class ActivitySucceeded<T> extends ActivityResult<T> {
  const ActivitySucceeded(this.value);

  final T value;
}

final class ActivityFailed<T> extends ActivityResult<T> {
  const ActivityFailed(this.failure);

  final ActivityFailure failure;
}

abstract interface class ActivityRepository {
  Future<ActivityResult<ActivityGpsTrackPage>> getGpsTrackPage({
    required String petId,
    required String license,
    required DateTime localDate,
    int page = 1,
    int pageSize = 5000,
    RequestCancellation? cancellation,
  });

  Future<ActivityResult<ActivityGpsTrack>> getGpsTrack({
    required String petId,
    required String license,
    required DateTime localDate,
    int pageSize = 5000,
    int maxPages = 20,
    RequestCancellation? cancellation,
  });

  Future<ActivityResult<ActivityStats>> getStats({
    required String petId,
    required String license,
    required DateTime localDate,
    RequestCancellation? cancellation,
  });

  /// 查询贴路几何（`activity/track_path`，契约见 `codex/api/service_gateway_api.md`）。
  ///
  /// 返回 `ActivitySucceeded(null)` 表示「当天暂时给不出贴路几何」（服务端
  /// `paths: []`，或路由未上线/未生成返回 404）：调用方静默回退本地几何，
  /// 不当失败、不弹错。
  Future<ActivityResult<ActivityTrackPath?>> getTrackPath({
    required String petId,
    required String license,
    required DateTime localDate,
    int algorithmVersion = 0,
    bool refresh = false,
    RequestCancellation? cancellation,
  });

  /// 查询有 GPS 轨迹/运动数据的 UTC 自然日（日历标记；近一年窗口）。
  ///
  /// 契约：`GET /furball_home/devices/pets/{petId}/activity/days`，后端待实现；
  /// 不可用/失败时返回失败，调用方静默不打点。
  Future<ActivityResult<ActivityDays>> getActivityDays({
    required String petId,
    required String license,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  });
}

final class RemoteActivityRepository implements ActivityRepository {
  const RemoteActivityRepository(this._api);

  final ActivityApi _api;

  @override
  Future<ActivityResult<ActivityGpsTrackPage>> getGpsTrackPage({
    required String petId,
    required String license,
    required DateTime localDate,
    int page = 1,
    int pageSize = 5000,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getGpsTrackPage(
      petId: petId,
      license: license,
      date: activityDateKey(localDate),
      page: page,
      pageSize: pageSize,
      cancellation: cancellation,
    ),
  );

  @override
  Future<ActivityResult<ActivityGpsTrack>> getGpsTrack({
    required String petId,
    required String license,
    required DateTime localDate,
    int pageSize = 5000,
    int maxPages = 20,
    RequestCancellation? cancellation,
  }) {
    return _perform(() async {
      final points = <ActivityGpsPoint>[];
      final seenSequences = <int>{};
      var page = 1;
      var total = 0;
      var date = localDate;

      while (page <= maxPages) {
        final response = await _api.getGpsTrackPage(
          petId: petId,
          license: license,
          date: activityDateKey(localDate),
          page: page,
          pageSize: pageSize,
          cancellation: cancellation,
        );
        if (page == 1) {
          total = response.total;
          date = response.date;
        }
        final before = points.length;
        for (final point in response.points) {
          if (!seenSequences.add(point.sequence)) {
            throw FormatException('Duplicate GPS sequence: ${point.sequence}.');
          }
          points.add(point);
        }
        if (points.length >= total || response.points.length < pageSize) {
          break;
        }
        if (points.length == before) {
          throw const FormatException('GPS pagination made no progress.');
        }
        page += 1;
      }

      points.sort((a, b) {
        final sequenceOrder = a.sequence.compareTo(b.sequence);
        if (sequenceOrder != 0) return sequenceOrder;
        return a.occurredAt.compareTo(b.occurredAt);
      });
      return ActivityGpsTrack(
        petId: petId,
        points: points,
        total: total,
        date: date,
      );
    });
  }

  @override
  Future<ActivityResult<ActivityStats>> getStats({
    required String petId,
    required String license,
    required DateTime localDate,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getStats(
      petId: petId,
      license: license,
      date: activityDateKey(localDate),
      cancellation: cancellation,
    ),
  );

  @override
  Future<ActivityResult<ActivityDays>> getActivityDays({
    required String petId,
    required String license,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.getActivityDays(
      petId: petId,
      license: license,
      startDate: activityDateKey(startDateUtc),
      endDate: activityDateKey(endDateUtc),
      cancellation: cancellation,
    ),
  );

  @override
  Future<ActivityResult<ActivityTrackPath?>> getTrackPath({
    required String petId,
    required String license,
    required DateTime localDate,
    int algorithmVersion = 0,
    bool refresh = false,
    RequestCancellation? cancellation,
  }) async {
    final result = await _perform(
      () => _api.getTrackPath(
        petId: petId,
        license: license,
        date: activityDateKey(localDate),
        algorithmVersion: algorithmVersion,
        refresh: refresh,
        cancellation: cancellation,
      ),
    );
    // 404：路由未上线或当天还没生成贴路几何 —— 回退本地几何，不当失败。
    if (result case ActivityFailed<ActivityTrackPath?>(
      :final failure,
    ) when failure.kind == ActivityFailureKind.notFound) {
      return const ActivitySucceeded<ActivityTrackPath?>(null);
    }
    return result;
  }

  Future<ActivityResult<T>> _perform<T>(Future<T> Function() request) async {
    try {
      return ActivitySucceeded<T>(await request());
    } on ApiException catch (error, stackTrace) {
      return ActivityFailed<T>(_mapApiFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return ActivityFailed<T>(
        ActivityFailure(
          kind: ActivityFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on SessionStoreException catch (error) {
      return ActivityFailed<T>(
        ActivityFailure(
          kind: ActivityFailureKind.sessionStorage,
          cause: error.cause,
          stackTrace: error.stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return ActivityFailed<T>(
        ActivityFailure(
          kind: ActivityFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  ActivityFailure _mapApiFailure(ApiException error, StackTrace stackTrace) {
    return switch (error.failure) {
      ApiCancelledFailure() => const ActivityFailure(
        kind: ActivityFailureKind.cancelled,
      ),
      ApiTimeoutFailure() => ActivityFailure(
        kind: ActivityFailureKind.timeout,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiConnectionFailure() => ActivityFailure(
        kind: ActivityFailureKind.connection,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiUnsupportedFailure() => ActivityFailure(
        kind: ActivityFailureKind.unsupportedPlatform,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiContractFailure() => ActivityFailure(
        kind: ActivityFailureKind.contract,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiServerFailure(:final statusCode, :final code) => ActivityFailure(
        kind: _serverFailureKind(statusCode, code),
        serverCode: code,
        cause: error,
        stackTrace: stackTrace,
      ),
    };
  }

  ActivityFailureKind _serverFailureKind(int statusCode, String? code) {
    return switch (code) {
      'AUTH_UNAUTHENTICATED' ||
      'AUTH_REFRESH_TOKEN_INVALID' ||
      'COMMON_UNAUTHENTICATED' => ActivityFailureKind.unauthenticated,
      'AUTH_PERMISSION_DENIED' ||
      'PET_ACCESS_DENIED' ||
      'ACTIVITY_ACCESS_DENIED' => ActivityFailureKind.permissionDenied,
      'PET_NOT_FOUND' ||
      'RESOURCE_NOT_FOUND' ||
      'ACTIVITY_NOT_FOUND' => ActivityFailureKind.notFound,
      'REQUEST_INVALID' ||
      'ACTIVITY_REQUEST_INVALID' => ActivityFailureKind.validation,
      'REQUEST_CANCELED' => ActivityFailureKind.cancelled,
      'UPSTREAM_TIMEOUT' => ActivityFailureKind.timeout,
      'AUTH_SERVICE_UNAVAILABLE' ||
      'UPSTREAM_UNAVAILABLE' ||
      'INTERNAL_ERROR' => ActivityFailureKind.serviceUnavailable,
      _ when statusCode == 401 => ActivityFailureKind.unauthenticated,
      _ when statusCode == 403 => ActivityFailureKind.permissionDenied,
      _ when statusCode == 404 => ActivityFailureKind.notFound,
      _ when statusCode == 400 => ActivityFailureKind.validation,
      _ when statusCode >= 500 => ActivityFailureKind.serviceUnavailable,
      _ => ActivityFailureKind.unknown,
    };
  }
}

final class PreviewActivityRepository implements ActivityRepository {
  const PreviewActivityRepository();

  @override
  Future<ActivityResult<ActivityGpsTrackPage>> getGpsTrackPage({
    required String petId,
    required String license,
    required DateTime localDate,
    int page = 1,
    int pageSize = 5000,
    RequestCancellation? cancellation,
  }) async {
    return const ActivityFailed<ActivityGpsTrackPage>(
      ActivityFailure(kind: ActivityFailureKind.notFound),
    );
  }

  @override
  Future<ActivityResult<ActivityGpsTrack>> getGpsTrack({
    required String petId,
    required String license,
    required DateTime localDate,
    int pageSize = 5000,
    int maxPages = 20,
    RequestCancellation? cancellation,
  }) async {
    return const ActivityFailed<ActivityGpsTrack>(
      ActivityFailure(kind: ActivityFailureKind.notFound),
    );
  }

  @override
  Future<ActivityResult<ActivityStats>> getStats({
    required String petId,
    required String license,
    required DateTime localDate,
    RequestCancellation? cancellation,
  }) async {
    return const ActivityFailed<ActivityStats>(
      ActivityFailure(kind: ActivityFailureKind.notFound),
    );
  }

  @override
  Future<ActivityResult<ActivityDays>> getActivityDays({
    required String petId,
    required String license,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  }) async {
    return const ActivityFailed<ActivityDays>(
      ActivityFailure(kind: ActivityFailureKind.notFound),
    );
  }

  @override
  Future<ActivityResult<ActivityTrackPath?>> getTrackPath({
    required String petId,
    required String license,
    required DateTime localDate,
    int algorithmVersion = 0,
    bool refresh = false,
    RequestCancellation? cancellation,
  }) async {
    // 预览/未装配真实后端：没有贴路几何，调用方回退本地绘制。
    return const ActivitySucceeded<ActivityTrackPath?>(null);
  }
}
