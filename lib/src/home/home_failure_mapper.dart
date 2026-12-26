import '../network/api_client.dart';
import 'home_repository.dart';

/// 把传输层 [ApiException] 映射为业务层 [HomeFailure]，
/// 供 HomeRepository 与回忆视频等模块共用，避免错误分类漂移。
HomeFailure mapApiFailureToHomeFailure(
  ApiException error,
  StackTrace stackTrace,
) {
  return switch (error.failure) {
    ApiCancelledFailure() => const HomeFailure(kind: HomeFailureKind.cancelled),
    ApiTimeoutFailure() => HomeFailure(
      kind: HomeFailureKind.timeout,
      cause: error,
      stackTrace: stackTrace,
    ),
    ApiConnectionFailure() => HomeFailure(
      kind: HomeFailureKind.connection,
      cause: error,
      stackTrace: stackTrace,
    ),
    ApiUnsupportedFailure() => HomeFailure(
      kind: HomeFailureKind.unsupportedPlatform,
      cause: error,
      stackTrace: stackTrace,
    ),
    ApiContractFailure() => HomeFailure(
      kind: HomeFailureKind.contract,
      cause: error,
      stackTrace: stackTrace,
    ),
    ApiServerFailure(:final statusCode, :final code) => HomeFailure(
      kind: serverFailureKind(statusCode, code),
      serverCode: code,
      cause: error,
      stackTrace: stackTrace,
    ),
  };
}

HomeFailureKind serverFailureKind(int statusCode, String? code) {
  return switch (code) {
    'AUTH_UNAUTHENTICATED' ||
    'AUTH_REFRESH_TOKEN_INVALID' ||
    'COMMON_UNAUTHENTICATED' => HomeFailureKind.unauthenticated,
    'AUTH_PERMISSION_DENIED' ||
    'USER_PET_ACCESS_DENIED' ||
    'DEVICE_PET_ACCESS_DENIED' => HomeFailureKind.permissionDenied,
    'USER_PET_NOT_FOUND' ||
    'DEVICE_PET_NOT_FOUND' ||
    'DEVICE_ACTIVITY_ROUTE_NOT_FOUND' ||
    'DEVICE_VOICE_EVENT_NOT_FOUND' => HomeFailureKind.notFound,
    'USER_REQUEST_FIELD_INVALID' ||
    'USER_PET_NAME_SENSITIVE' ||
    'DEVICE_REQUEST_FIELD_INVALID' ||
    'REQUEST_INVALID' ||
    'REQUEST_IDEMPOTENCY_KEY_INVALID' => HomeFailureKind.validation,
    'DEVICE_VOICE_PRICE_CHANGED' ||
    'USER_IDEMPOTENCY_CONFLICT' ||
    'RESOURCE_CONFLICT' => HomeFailureKind.conflict,
    'AUTH_RATE_LIMITED' || 'RATE_LIMITED' => HomeFailureKind.rateLimited,
    'REQUEST_CANCELED' => HomeFailureKind.cancelled,
    'UPSTREAM_TIMEOUT' => HomeFailureKind.timeout,
    'AUTH_SERVICE_UNAVAILABLE' ||
    'UPSTREAM_UNAVAILABLE' ||
    'AUTH_INTERNAL' ||
    'INTERNAL_ERROR' => HomeFailureKind.serviceUnavailable,
    _ when statusCode == 401 => HomeFailureKind.unauthenticated,
    _ when statusCode == 403 => HomeFailureKind.permissionDenied,
    _ when statusCode == 404 => HomeFailureKind.notFound,
    _ when statusCode == 409 => HomeFailureKind.conflict,
    _ when statusCode == 429 => HomeFailureKind.rateLimited,
    _ when statusCode >= 500 => HomeFailureKind.serviceUnavailable,
    _ => HomeFailureKind.unknown,
  };
}
