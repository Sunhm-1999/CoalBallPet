/// 设备类接口统一的失败语义映射与请求包装。
///
/// `device_rpc` 系列接口的错误码口径一致（见
/// `codex/api/device_control_app_integration.md` 第 0.4 / 8 节），
/// 新增设备接口复用本文件，避免逐份复制码表导致语义漂移。
library;

import '../auth/session_store.dart';
import '../network/api_client.dart';
import 'device_repository.dart';

/// 把 HTTP 状态 + 机器码映射为 [DeviceFailureKind]。
///
/// 未列出的 HTTP 状态按 gRPC 语义回退；服务端固定带机器码，
/// 状态回退只作为兜底。
DeviceFailureKind deviceFailureKindForServerResponse(
  int statusCode,
  String? code,
) {
  return switch (code) {
    'AUTH_UNAUTHENTICATED' ||
    'AUTH_REFRESH_TOKEN_INVALID' ||
    'COMMON_UNAUTHENTICATED' => DeviceFailureKind.unauthenticated,
    'AUTH_PERMISSION_DENIED' ||
    'DEVICE_ACCESS_DENIED' ||
    'DEVICE_PET_ACCESS_DENIED' => DeviceFailureKind.permissionDenied,
    'DEVICE_NOT_FOUND' ||
    'RESOURCE_NOT_FOUND' ||
    'DEVICE_RESOURCE_NOT_FOUND' => DeviceFailureKind.notFound,
    'DEVICE_REQUEST_FIELD_INVALID' ||
    'DEVICE_TYPE_MISMATCH' ||
    'DEVICE_FIRMWARE_CHECK_INVALID' ||
    'DEVICE_FIRMWARE_UPGRADE_REQUEST_INVALID' ||
    'DEVICE_FIRMWARE_STATUS_INVALID' ||
    'REQUEST_INVALID' => DeviceFailureKind.validation,
    'DEVICE_OFFLINE' ||
    'DEVICE_QUERY_REJECTED' => DeviceFailureKind.deviceRejected,
    'DEVICE_STATE_CONFLICT' ||
    'DEVICE_FIRMWARE_ALREADY_LATEST' ||
    'DEVICE_OTA_IN_PROGRESS' ||
    'DEVICE_IDEMPOTENCY_CONFLICT' ||
    'RESOURCE_CONFLICT' => DeviceFailureKind.conflict,
    'RATE_LIMITED' || 'AUTH_RATE_LIMITED' => DeviceFailureKind.rateLimited,
    'REQUEST_CANCELED' => DeviceFailureKind.cancelled,
    'UPSTREAM_TIMEOUT' => DeviceFailureKind.timeout,
    'DEVICE_DEPENDENCY_FAILED' ||
    'DEVICE_FIRMWARE_DEPENDENCY_FAILED' ||
    'AUTH_SERVICE_UNAVAILABLE' ||
    'UPSTREAM_UNAVAILABLE' ||
    'INTERNAL_ERROR' => DeviceFailureKind.serviceUnavailable,
    _ when statusCode == 401 => DeviceFailureKind.unauthenticated,
    _ when statusCode == 403 => DeviceFailureKind.permissionDenied,
    _ when statusCode == 404 => DeviceFailureKind.notFound,
    _ when statusCode == 412 => DeviceFailureKind.deviceRejected,
    _ when statusCode == 409 => DeviceFailureKind.conflict,
    _ when statusCode == 429 => DeviceFailureKind.rateLimited,
    _ when statusCode >= 500 => DeviceFailureKind.serviceUnavailable,
    _ => DeviceFailureKind.unknown,
  };
}

/// 把 [ApiException] 映射为 [DeviceFailure]。
DeviceFailure deviceFailureFromApiException(
  ApiException error,
  StackTrace stackTrace,
) {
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
      kind: deviceFailureKindForServerResponse(statusCode, code),
      serverCode: code,
      cause: error,
      stackTrace: stackTrace,
    ),
  };
}

/// 统一的设备侧请求包装：把异常收敛为 [DeviceResult]。
///
/// [ArgumentError] 表示入参在本地就已被校验拒绝（如份数越界、计划字段非法），
/// 与 [FormatException]（响应契约不符）分别映射为
/// [DeviceFailureKind.validation] / [DeviceFailureKind.contract]。
Future<DeviceResult<T>> runDeviceRequest<T>(
  Future<T> Function() request,
) async {
  try {
    return DeviceSucceeded<T>(await request());
  } on ApiException catch (error, stackTrace) {
    return DeviceFailed<T>(deviceFailureFromApiException(error, stackTrace));
  } on FormatException catch (error, stackTrace) {
    return DeviceFailed<T>(
      DeviceFailure(
        kind: DeviceFailureKind.contract,
        cause: error,
        stackTrace: stackTrace,
      ),
    );
  } on ArgumentError catch (error, stackTrace) {
    return DeviceFailed<T>(
      DeviceFailure(
        kind: DeviceFailureKind.validation,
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
