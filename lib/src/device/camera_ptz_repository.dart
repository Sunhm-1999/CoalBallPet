/// 毛球摄像机云台（PTZ）方向控制仓库。
///
/// 契约见服务端 `docs/ptz_control_app_api.md`（2026-08-21）：
/// - 按住方向键时调用一次 StartPTZ，松开 / 离开页面补发一次 StopPTZ；
/// - 两个接口都只允许设备所有者调用，目标必须是摄像机；
/// - 服务端同步等待设备回复最多 5 秒，客户端超时放宽到 10 秒。
///
/// 生产装配走 [RemoteCameraPtzRepository]；[MockCameraPtzRepository] 仅供
/// 测试与显式 preview 使用。
library;

import '../auth/session_store.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'camera_ptz_api.dart';
import 'camera_ptz_models.dart';
import 'device_repository.dart';

export 'camera_ptz_models.dart';

/// 云台方向控制接口。
abstract interface class CameraPtzRepository {
  /// 开始移动：向目标摄像机下发一次 StartPTZ。
  ///
  /// [speed] 建议 1~100；`0` 或缺失按服务端默认档 `1` 下发，禁止负数。
  Future<DeviceResult<CameraPtzCommandResult>> start({
    required String deviceId,
    required CameraPtzDirection direction,
    int speed = 1,
    RequestCancellation? cancellation,
  });

  /// 停止移动：向目标摄像机下发一次 StopPTZ。
  ///
  /// 设备未在运动时停止也返回成功，重复调用安全。
  Future<DeviceResult<CameraPtzCommandResult>> stop({
    required String deviceId,
    RequestCancellation? cancellation,
  });
}

/// 云台远程实现：走 [CameraPtzApi] 调用服务端 StartPTZ / StopPTZ。
final class RemoteCameraPtzRepository implements CameraPtzRepository {
  const RemoteCameraPtzRepository(this._api);

  final CameraPtzApi _api;

  @override
  Future<DeviceResult<CameraPtzCommandResult>> start({
    required String deviceId,
    required CameraPtzDirection direction,
    int speed = 1,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .start(
          deviceId: deviceId,
          direction: direction,
          speed: speed,
          cancellation: cancellation,
        )
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<CameraPtzCommandResult>> stop({
    required String deviceId,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .stop(deviceId: deviceId, cancellation: cancellation)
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
      'DEVICE_ACCESS_DENIED' ||
      'AUTH_PERMISSION_DENIED' => DeviceFailureKind.permissionDenied,
      'DEVICE_NOT_FOUND' ||
      'RESOURCE_NOT_FOUND' ||
      'DEVICE_RESOURCE_NOT_FOUND' => DeviceFailureKind.notFound,
      'DEVICE_REQUEST_FIELD_INVALID' ||
      'DEVICE_TYPE_MISMATCH' ||
      'REQUEST_INVALID' => DeviceFailureKind.validation,
      'DEVICE_STATE_CONFLICT' => DeviceFailureKind.conflict,
      'RATE_LIMITED' || 'AUTH_RATE_LIMITED' => DeviceFailureKind.rateLimited,
      'REQUEST_CANCELED' => DeviceFailureKind.cancelled,
      'UPSTREAM_TIMEOUT' => DeviceFailureKind.timeout,
      'UPSTREAM_UNAVAILABLE' ||
      'AUTH_SERVICE_UNAVAILABLE' ||
      'DEVICE_DEPENDENCY_FAILED' ||
      'INTERNAL_ERROR' => DeviceFailureKind.serviceUnavailable,
      _ when statusCode == 401 => DeviceFailureKind.unauthenticated,
      _ when statusCode == 403 => DeviceFailureKind.permissionDenied,
      _ when statusCode == 404 => DeviceFailureKind.notFound,
      _ when statusCode == 412 => DeviceFailureKind.conflict,
      _ when statusCode == 429 => DeviceFailureKind.rateLimited,
      _ when statusCode >= 500 => DeviceFailureKind.serviceUnavailable,
      _ => DeviceFailureKind.unknown,
    };
  }
}

/// 云台 mock 实现。
///
/// 仅测试与显式 preview 使用：记录调用并返回成功，不真正移动画面。
final class MockCameraPtzRepository implements CameraPtzRepository {
  MockCameraPtzRepository({this.delay = const Duration(milliseconds: 120)});

  /// 模拟网络往返的延迟；测试可传 [Duration.zero]。
  final Duration delay;

  /// 已下发的 StartPTZ 调用记录（追加顺序）。
  final List<CameraPtzStartCall> startCalls = <CameraPtzStartCall>[];

  /// 已下发的 StopPTZ 目标设备记录（追加顺序）。
  final List<String> stopDeviceIds = <String>[];

  @override
  Future<DeviceResult<CameraPtzCommandResult>> start({
    required String deviceId,
    required CameraPtzDirection direction,
    int speed = 1,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<CameraPtzCommandResult>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    startCalls.add(CameraPtzStartCall(deviceId, direction, speed));
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    return DeviceSucceeded<CameraPtzCommandResult>(
      _commandResult(deviceId, direction: direction, speed: speed),
    );
  }

  @override
  Future<DeviceResult<CameraPtzCommandResult>> stop({
    required String deviceId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<CameraPtzCommandResult>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    stopDeviceIds.add(deviceId);
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    return DeviceSucceeded<CameraPtzCommandResult>(_commandResult(deviceId));
  }

  CameraPtzCommandResult _commandResult(
    String deviceId, {
    CameraPtzDirection? direction,
    int? speed,
  }) {
    return CameraPtzCommandResult(
      license: 'license-$deviceId',
      operatedAt: DateTime.fromMillisecondsSinceEpoch(1782892800000),
      direction: direction,
      speed: speed,
    );
  }
}

/// 一次 StartPTZ 调用记录（mock 用于测试断言）。
final class CameraPtzStartCall {
  const CameraPtzStartCall(this.deviceId, this.direction, this.speed);

  final String deviceId;
  final CameraPtzDirection direction;
  final int speed;
}
