// 项圈体表温度仓库：统一把接口异常收敛为 DeviceResult，页面只关心成功 / 失败。
//
// 只读接口，无副作用、不需要幂等键；只认设备物理标识 `license`（不是 deviceId），
// 且仅项圈可读（其它类型设备服务端返回 409 `DEVICE_TYPE_MISMATCH`）。

import '../network/api_transport_types.dart';
import 'device_failure_mapper.dart';
import 'device_repository.dart';
import 'device_temperature_api.dart';
import 'device_temperature_models.dart';

abstract interface class CollarTemperatureRepository {
  Future<DeviceResult<CollarTemperature>> getTemperature({
    required String license,
    RequestCancellation? cancellation,
  });
}

final class RemoteCollarTemperatureRepository
    implements CollarTemperatureRepository {
  const RemoteCollarTemperatureRepository(this._api);

  final CollarTemperatureApi _api;

  @override
  Future<DeviceResult<CollarTemperature>> getTemperature({
    required String license,
    RequestCancellation? cancellation,
  }) {
    return runDeviceRequest(() async {
      return (await _api.getTemperature(
        license: license,
        cancellation: cancellation,
      )).toDomain();
    });
  }
}

/// 演示模式（Preview）项圈体表温度：本地 Mock，单位摄氏度。
/// 真实实现走 `GET /furball_home/devices/items/{license}/temperature`。
const double previewCollarTemperatureCelsius = 38.6;

/// 演示模式项圈体表温度：固定一条「已上报 / 正常」的读数，不请求真实环境。
///
/// 需要演示无数据或高温态时用构造参数切换，避免在页面里另造一份假数据。
final class PreviewCollarTemperatureRepository
    implements CollarTemperatureRepository {
  const PreviewCollarTemperatureRepository({
    this.hasData = true,
    this.celsius = previewCollarTemperatureCelsius,
    this.alarmState = CollarTemperatureAlarmState.normal,
  });

  final bool hasData;
  final double celsius;
  final CollarTemperatureAlarmState alarmState;

  @override
  Future<DeviceResult<CollarTemperature>> getTemperature({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<CollarTemperature>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    if (!hasData) {
      return DeviceSucceeded<CollarTemperature>(
        CollarTemperature.missing(license),
      );
    }
    return DeviceSucceeded<CollarTemperature>(
      CollarTemperature(
        license: license,
        hasData: true,
        celsius: celsius,
        alarmState: alarmState,
        reportedAtMilliseconds: DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
    );
  }
}

/// 显式失败实现：需要稳定的「同步失败 · 点击重试」态时装配
/// （预览 / 联调不依赖真实服务端的失败响应，走到与真实链路同一套失败收敛）。
final class FailingCollarTemperatureRepository
    implements CollarTemperatureRepository {
  const FailingCollarTemperatureRepository();

  @override
  Future<DeviceResult<CollarTemperature>> getTemperature({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<CollarTemperature>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return const DeviceFailed<CollarTemperature>(
      DeviceFailure(kind: DeviceFailureKind.serviceUnavailable),
    );
  }
}
