// 智能喂食仓库：状态查询 + 用户开关。
//
// 与 `feeding_record_repository.dart` 同一套范式：接口返回 [DeviceResult]，
// 异常在这里收敛成 [DeviceFailure]，页面/控制器不直接拼 HTTP。
// 契约：`GET/POST /furball_home/devices/items/{license}/smart_feeding`。

import '../network/api_transport_types.dart';
import 'device_failure_mapper.dart';
import 'device_repository.dart';
import 'smart_feeding_api.dart';
import 'smart_feeding_models.dart';

abstract interface class SmartFeedingRepository {
  /// 读取智能喂食状态（只读，无副作用）。
  ///
  /// `deviceSupported=false` 会是**成功**结果：普通设备服务端也返回 200。
  Future<DeviceResult<SmartFeedingStatus>> getStatus({
    required String license,
    RequestCancellation? cancellation,
  });

  /// 切换用户开关。
  ///
  /// 失败分支：`SMART_FEEDING_NOT_ENTITLED`（403，未开通/已到期）与
  /// `SMART_FEEDING_DEVICE_UNSUPPORTED`（400，设备不支持），两者的机器码在
  /// [DeviceFailure.serverCode] 里原样带回，由调用方决定文案。
  Future<DeviceResult<SmartFeedingToggleResult>> setEnabled({
    required String license,
    required bool enabled,
    RequestCancellation? cancellation,
  });
}

final class RemoteSmartFeedingRepository implements SmartFeedingRepository {
  const RemoteSmartFeedingRepository(this._api);

  final SmartFeedingApi _api;

  @override
  Future<DeviceResult<SmartFeedingStatus>> getStatus({
    required String license,
    RequestCancellation? cancellation,
  }) => runDeviceRequest(() async {
    return (await _api.getStatus(
      license: license,
      cancellation: cancellation,
    )).toDomain();
  });

  @override
  Future<DeviceResult<SmartFeedingToggleResult>> setEnabled({
    required String license,
    required bool enabled,
    RequestCancellation? cancellation,
  }) => runDeviceRequest(() async {
    return (await _api.setEnabled(
      license: license,
      enabled: enabled,
      cancellation: cancellation,
    )).toDomain();
  });
}
