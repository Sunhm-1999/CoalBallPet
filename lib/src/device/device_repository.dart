import 'dart:async';

import '../auth/session_store.dart';
import '../first_use/first_use_repository.dart' show SecureUuidV7Generator;
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'device_api.dart';
import 'device_models.dart';

String _deviceDateKey(DateTime localDate) {
  final year = localDate.year.toString().padLeft(4, '0');
  final month = localDate.month.toString().padLeft(2, '0');
  final day = localDate.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

enum DeviceFailureKind {
  unauthenticated,
  permissionDenied,
  notFound,
  validation,
  conflict,

  /// 设备拒绝本次查询（离线/存储不可用/协议拒绝，HTTP 412）。
  deviceRejected,
  rateLimited,
  cancelled,
  timeout,
  connection,
  serviceUnavailable,
  contract,
  unsupportedPlatform,
  sessionStorage,
  unknown,
}

final class DeviceFailure {
  const DeviceFailure({
    required this.kind,
    this.serverCode,
    this.cause,
    this.stackTrace,
  });

  final DeviceFailureKind kind;
  final String? serverCode;
  final Object? cause;
  final StackTrace? stackTrace;
}

sealed class DeviceResult<T> {
  const DeviceResult();
}

final class DeviceSucceeded<T> extends DeviceResult<T> {
  const DeviceSucceeded(this.value);

  final T value;
}

final class DeviceFailed<T> extends DeviceResult<T> {
  const DeviceFailed(this.failure);

  final DeviceFailure failure;
}

abstract interface class DeviceRepository {
  Future<DeviceResult<DeviceListSnapshot>> getDevices({
    RequestCancellation? cancellation,
  });

  /// 分配二维码绑定码（链路二专用）。
  Future<DeviceResult<DeviceBindCode>> allocateBindCode({
    String? uid,
    RequestCancellation? cancellation,
  });

  /// 按 license 查询设备实时在线状态。
  Future<DeviceResult<DeviceOnlineStatus>> getDeviceStatusByLicense(
    String license, {
    RequestCancellation? cancellation,
  });

  /// 按绑定码查询设备实时状态（在线状态 + 绑定关系）。
  Future<DeviceResult<DeviceBindCodeStatus>> getDeviceStatusByBindCode(
    String bindCode, {
    RequestCancellation? cancellation,
  });

  /// 按 license 预检当前账号的绑定关系。
  Future<DeviceResult<DeviceLicenseStatus>> getLicenseBindingStatus(
    String license, {
    RequestCancellation? cancellation,
  });

  /// 按蓝牙 MAC 预检当前账号的绑定关系（几米定位器蓝牙链路）。
  ///
  /// [mac] 为蓝牙地址（大小写与分隔符由服务端归一）；返回值的
  /// [DeviceLicenseStatus.license] 是该 MAC 对应设备的真实 license，后续在线
  /// 状态查询与绑定必须用它。
  Future<DeviceResult<DeviceLicenseStatus>> getMacBindingStatus(
    String mac, {
    RequestCancellation? cancellation,
  });

  /// 按 license 检查设备固件是否有可升级版本（只读，无副作用）。
  ///
  /// 失败分支按后端错误码映射：`DEVICE_FIRMWARE_CHECK_INVALID` ->
  /// [DeviceFailureKind.validation]（400）、`DEVICE_NOT_FOUND` ->
  /// [DeviceFailureKind.notFound]（404）、
  /// `DEVICE_FIRMWARE_DEPENDENCY_FAILED` ->
  /// [DeviceFailureKind.serviceUnavailable]（503）。
  Future<DeviceResult<FirmwareUpgradeCheck>> checkFirmwareUpgrade({
    required String license,
    RequestCancellation? cancellation,
  });

  /// 下发固件升级任务（写操作）。
  ///
  /// [firmware] 必须是检查接口返回的原样回传（version/size/md5/objectKey）。
  /// 失败分支按后端错误码映射：`DEVICE_FIRMWARE_UPGRADE_REQUEST_INVALID` ->
  /// [DeviceFailureKind.validation]（400）、`DEVICE_FIRMWARE_ALREADY_LATEST` /
  /// `DEVICE_OTA_IN_PROGRESS` -> [DeviceFailureKind.conflict]（409）、
  /// `DEVICE_OFFLINE` -> [DeviceFailureKind.deviceRejected]（412）。
  Future<DeviceResult<FirmwareUpgradeTask>> upgradeFirmware({
    required String license,
    required FirmwarePackage firmware,
    RequestCancellation? cancellation,
  });

  /// 查询固件升级任务状态（只读，用于进度轮询）。
  ///
  /// 从未发起过升级时成功返回空任务（[FirmwareUpgradeStatus.task] 为 null）。
  /// 失败分支：`DEVICE_FIRMWARE_STATUS_INVALID` ->
  /// [DeviceFailureKind.validation]（400）、`DEVICE_NOT_FOUND` ->
  /// [DeviceFailureKind.notFound]（404）、`DEVICE_FIRMWARE_DEPENDENCY_FAILED` ->
  /// [DeviceFailureKind.serviceUnavailable]（503）。
  Future<DeviceResult<FirmwareUpgradeStatus>> getFirmwareUpgradeStatus({
    required String license,
    RequestCancellation? cancellation,
  });

  /// 建立账号-设备绑定关系（幂等，可安全重试）。
  ///
  /// 返回 [DeviceBindResult]：设备投影。
  Future<DeviceResult<DeviceBindResult>> bindDevice({
    required String license,
    required String name,
    String? petId,
    RequestCancellation? cancellation,
  });

  /// 把项圈绑定到指定宠物（同一接口也用于换绑）。
  ///
  /// 设备必须已是当前账号的设备；目标宠物必须是当前账号**自己管理**的宠物。
  /// `device_id` 不变，设备上已生效的权益继续有效。
  Future<DeviceResult<CollarPetRebindResult>> rebindCollarPet({
    required String deviceId,
    required String petId,
    RequestCancellation? cancellation,
  });

  /// 按 license 解绑设备（只允许管理员，幂等）。
  Future<DeviceResult<DeviceUnbindResult>> unbindDevice({
    required String license,
    RequestCancellation? cancellation,
  });

  /// 按 license 修改设备名称（只允许设备所有者）。
  ///
  /// 失败分支按后端错误码映射：`DEVICE_REQUEST_FIELD_INVALID` ->
  /// [DeviceFailureKind.validation]（400）、`DEVICE_ACCESS_DENIED` ->
  /// [DeviceFailureKind.permissionDenied]（403）、`DEVICE_NOT_FOUND` ->
  /// [DeviceFailureKind.notFound]（404）。
  Future<DeviceResult<DeviceRenameResult>> updateDeviceName({
    required String license,
    required String name,
    RequestCancellation? cancellation,
  });

  Future<DeviceResult<DeviceUnbindResult>> unbindDeviceById({
    required String deviceId,
    RequestCancellation? cancellation,
  });

  Future<DeviceResult<DeviceLeaveResult>> leaveDevice({
    required String deviceId,
    RequestCancellation? cancellation,
  });
}

/// 项圈实时定位能力。
///
/// 独立于 [DeviceRepository]，避免所有设备仓库测试替身都必须实现新增接口。
abstract interface class CollarLocationRepository {
  Future<DeviceResult<DeviceLocation>> getDeviceLocation({
    required String petId,
    required String license,
    required DateTime localDate,
    RequestCancellation? cancellation,
  });
}

/// 设备最后一次 GPS 上报查询能力。
///
/// 独立于 [DeviceRepository]，避免所有设备仓库测试替身都必须实现新增接口。
abstract interface class DeviceLastReportRepository {
  Future<DeviceResult<DeviceLastReport?>> getLastReport({
    required String license,
    RequestCancellation? cancellation,
  });
}

/// 触发实时定位能力（只下发、不等坐标）。
///
/// 独立接口的理由与 [DeviceLastReportRepository] 相同：避免所有设备仓库替身都被迫实现。
/// 服务端只保证"设备受理"，坐标要等设备上报后用 [DeviceLastReportRepository] 轮询。
abstract interface class DeviceLocationTriggerRepository {
  Future<DeviceResult<DeviceLocationTrigger>> triggerDeviceLocation({
    required String license,
    required String petId,
    RequestCancellation? cancellation,
  });
}

/// 喂食器粮仓余量读取能力（真实设备上报值）。
///
/// 独立于 [DeviceRepository]，避免所有设备仓库测试替身都必须实现新增接口。
/// 只读、无副作用、不需要幂等键；只认设备物理标识 `license`，
/// 且仅喂食器可读（其它类型设备服务端返回 409 `DEVICE_TYPE_MISMATCH`）。
abstract interface class FeederStorageRepository {
  Future<DeviceResult<FeederStorage>> getFeederStorage({
    required String license,
    RequestCancellation? cancellation,
  });
}

/// 饮水机水位读取能力（真实设备上报值）。
///
/// 独立于 [DeviceRepository]，避免所有设备仓库测试替身都必须实现新增接口。
/// 只读、无副作用、不需要幂等键；只认设备物理标识 `license`，
/// 且仅饮水机可读（其它类型设备服务端返回 409 `DEVICE_TYPE_MISMATCH`）。
abstract interface class WaterLevelRepository {
  Future<DeviceResult<WaterLevel>> getWaterLevel({
    required String license,
    RequestCancellation? cancellation,
  });
}

/// 项圈一键报警能力。
///
/// 独立于 [DeviceRepository]，避免所有设备仓库测试替身都必须实现新增接口。
abstract interface class CollarAlarmRepository {
  /// 对目标项圈设备触发一键报警。
  ///
  /// 仅发送设备 [license]；播放次数由后端固定，客户端不传播放次数。
  Future<DeviceResult<DevicePlayAlarmResult>> playCollarAlarm({
    required String license,
    RequestCancellation? cancellation,
  });
}

/// 项圈安全围栏管理能力。
///
/// 与 [CollarLocationRepository] 一样独立出来，避免所有设备仓库测试替身
/// 都必须实现围栏接口。
abstract interface class GeofenceRepository {
  Future<DeviceResult<List<Geofence>>> getGeofences({
    required String deviceId,
    RequestCancellation? cancellation,
  });

  Future<DeviceResult<Geofence>> getGeofence({
    required String deviceId,
    required String geofenceId,
    RequestCancellation? cancellation,
  });

  Future<DeviceResult<Geofence>> saveGeofence({
    required GeofenceSaveInput input,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  });

  Future<DeviceResult<GeofenceToggleResult>> setGeofenceEnabled({
    required String deviceId,
    required String geofenceId,
    required bool enabled,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  });

  Future<DeviceResult<GeofenceDeleteResult>> deleteGeofence({
    required String deviceId,
    required String geofenceId,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  });
}

final class RemoteDeviceRepository
    implements
        DeviceRepository,
        CollarLocationRepository,
        DeviceLastReportRepository,
        DeviceLocationTriggerRepository,
        FeederStorageRepository,
        WaterLevelRepository,
        CollarAlarmRepository,
        GeofenceRepository {
  const RemoteDeviceRepository(this._api);

  static const _pageSize = 50;

  final DeviceApi _api;

  @override
  Future<DeviceResult<DeviceListSnapshot>> getDevices({
    RequestCancellation? cancellation,
  }) => _perform(() => _fetchAllDevices(cancellation));

  @override
  Future<DeviceResult<DeviceBindCode>> allocateBindCode({
    String? uid,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    final dto = await _api.allocateBindCode(uid: uid);
    return DeviceBindCode(value: dto.bindCode, expiresAt: dto.expiresAt);
  });

  @override
  Future<DeviceResult<DeviceOnlineStatus>> getDeviceStatusByLicense(
    String license, {
    RequestCancellation? cancellation,
  }) => _perform(() async {
    return _statusValue(await _api.getDeviceStatusByLicense(license));
  });

  @override
  Future<DeviceResult<DeviceBindCodeStatus>> getDeviceStatusByBindCode(
    String bindCode, {
    RequestCancellation? cancellation,
  }) => _perform(() async {
    final dto = await _api.getDeviceStatusByBindCode(bindCode);
    return DeviceBindCodeStatus(
      onlineStatus: _statusValue(dto.onlineStatus),
      bindingStatus: _bindingStatusValue(dto.bindingStatus),
      license: dto.license,
    );
  });

  @override
  Future<DeviceResult<DeviceLicenseStatus>> getLicenseBindingStatus(
    String license, {
    RequestCancellation? cancellation,
  }) => _perform(() async {
    final dto = await _api.getLicenseBindingStatus(license);
    return DeviceLicenseStatus(
      bindingStatus: _bindingStatusValue(dto.status),
      deviceType: _deviceTypeValue(dto.deviceType),
    );
  });

  @override
  Future<DeviceResult<DeviceLicenseStatus>> getMacBindingStatus(
    String mac, {
    RequestCancellation? cancellation,
  }) => _perform(() async {
    final dto = await _api.getMacBindingStatus(mac);
    return DeviceLicenseStatus(
      bindingStatus: _bindingStatusValue(dto.status),
      deviceType: _deviceTypeValue(dto.deviceType),
      license: dto.license,
    );
  });

  @override
  Future<DeviceResult<FirmwareUpgradeCheck>> checkFirmwareUpgrade({
    required String license,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    return (await _api.checkFirmwareUpgrade(
      license: license,
      cancellation: cancellation,
    )).toDomain();
  });

  @override
  Future<DeviceResult<FirmwareUpgradeTask>> upgradeFirmware({
    required String license,
    required FirmwarePackage firmware,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    return (await _api.upgradeFirmware(
      license: license,
      firmware: FirmwarePackageDto(
        version: firmware.version,
        sizeBytes: firmware.sizeBytes,
        md5: firmware.md5,
        objectKey: firmware.objectKey,
      ),
      cancellation: cancellation,
    )).toDomain();
  });

  @override
  Future<DeviceResult<FirmwareUpgradeStatus>> getFirmwareUpgradeStatus({
    required String license,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    return (await _api.getFirmwareUpgradeStatus(
      license: license,
      cancellation: cancellation,
    )).toDomain();
  });

  @override
  Future<DeviceResult<DeviceBindResult>> bindDevice({
    required String license,
    required String name,
    String? petId,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    return (await _api.bindDevice(
      license: license,
      name: name,
      petId: petId,
    )).toDomain();
  });

  @override
  Future<DeviceResult<CollarPetRebindResult>> rebindCollarPet({
    required String deviceId,
    required String petId,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    return (await _api.rebindCollarPet(
      deviceId: deviceId,
      petId: petId,
    )).toDomain();
  });

  @override
  Future<DeviceResult<DeviceUnbindResult>> unbindDevice({
    required String license,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    final dto = await _api.unbindDevice(license: license);
    return DeviceUnbindResult(deviceId: dto.deviceId, unboundAt: dto.unboundAt);
  });

  @override
  Future<DeviceResult<DeviceRenameResult>> updateDeviceName({
    required String license,
    required String name,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    return (await _api.updateDeviceName(
      license: license,
      name: name,
      cancellation: cancellation,
    )).toDomain();
  });

  @override
  Future<DeviceResult<DeviceLocation>> getDeviceLocation({
    required String petId,
    required String license,
    required DateTime localDate,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    return (await _api.getDeviceLocation(
      petId: petId,
      license: license,
      date: _deviceDateKey(localDate),
      cancellation: cancellation,
    )).toDomain();
  });

  @override
  Future<DeviceResult<DevicePlayAlarmResult>> playCollarAlarm({
    required String license,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    return (await _api.playAlarm(
      license: license,
      cancellation: cancellation,
    )).toDomain();
  });

  @override
  Future<DeviceResult<DeviceUnbindResult>> unbindDeviceById({
    required String deviceId,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    final dto = await _api.unbindDeviceById(
      deviceId: deviceId,
      idempotencyKey: SecureUuidV7Generator().generate(),
      cancellation: cancellation,
    );
    return DeviceUnbindResult(deviceId: dto.deviceId, unboundAt: dto.unboundAt);
  });

  @override
  Future<DeviceResult<DeviceLeaveResult>> leaveDevice({
    required String deviceId,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    final dto = await _api.leaveDevice(
      deviceId: deviceId,
      cancellation: cancellation,
    );
    return DeviceLeaveResult(deviceId: dto.deviceId, leftAt: dto.leftAt);
  });

  @override
  Future<DeviceResult<List<Geofence>>> getGeofences({
    required String deviceId,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    final geofences = <Geofence>[];
    var page = 1;
    var total = 0;

    while (true) {
      final pageDto = await _api.listGeofences(
        deviceId: deviceId,
        page: page,
        pageSize: _pageSize,
        cancellation: cancellation,
      );
      geofences.addAll(pageDto.geofences.map((dto) => dto.toDomain()));
      total = pageDto.total;
      if (geofences.length >= total || pageDto.geofences.isEmpty) break;
      page += 1;
    }
    return geofences;
  });

  @override
  Future<DeviceResult<Geofence>> getGeofence({
    required String deviceId,
    required String geofenceId,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    final dto = await _api.getGeofence(
      deviceId: deviceId,
      geofenceId: geofenceId,
      cancellation: cancellation,
    );
    return dto.toDomain();
  });

  @override
  Future<DeviceResult<Geofence>> saveGeofence({
    required GeofenceSaveInput input,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    final dto = await _api.saveGeofence(
      input: input,
      idempotencyKey: idempotencyKey ?? SecureUuidV7Generator().generate(),
      cancellation: cancellation,
    );
    return dto.toDomain();
  });

  @override
  Future<DeviceResult<GeofenceToggleResult>> setGeofenceEnabled({
    required String deviceId,
    required String geofenceId,
    required bool enabled,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    final dto = await _api.setGeofenceEnabled(
      deviceId: deviceId,
      geofenceId: geofenceId,
      enabled: enabled,
      idempotencyKey: idempotencyKey ?? SecureUuidV7Generator().generate(),
      cancellation: cancellation,
    );
    return dto.toDomain();
  });

  @override
  Future<DeviceResult<GeofenceDeleteResult>> deleteGeofence({
    required String deviceId,
    required String geofenceId,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    final dto = await _api.deleteGeofence(
      deviceId: deviceId,
      geofenceId: geofenceId,
      idempotencyKey: idempotencyKey ?? SecureUuidV7Generator().generate(),
      cancellation: cancellation,
    );
    return dto.toDomain();
  });

  Future<DeviceListSnapshot> _fetchAllDevices(
    RequestCancellation? cancellation,
  ) async {
    final devices = <DeviceSummary>[];
    final seenIds = <String>{};
    var page = 1;
    var total = 0;

    while (true) {
      final response = await _api.listDevices(
        page: page,
        pageSize: _pageSize,
        cancellation: cancellation,
      );
      if (response.page != page || response.pageSize != _pageSize) {
        throw const FormatException('Device pagination response is invalid.');
      }
      total = response.total;
      final before = devices.length;
      for (final dto in response.devices) {
        if (!seenIds.add(dto.deviceId)) {
          throw FormatException('Duplicate deviceId: ${dto.deviceId}.');
        }
        devices.add(dto.toDomain());
      }
      if (devices.length >= total || response.devices.length < _pageSize) {
        return DeviceListSnapshot(devices: devices, total: total);
      }
      if (devices.length == before) {
        throw const FormatException('Device pagination made no progress.');
      }
      page += 1;
    }
  }

  @override
  Future<DeviceResult<DeviceLastReport?>> getLastReport({
    required String license,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    final dto = await _api.getDeviceLastReportByLicense(
      license,
      cancellation: cancellation,
    );
    if (!dto.hasPosition) return null;
    return DeviceLastReport(
      license: dto.license,
      latitude: dto.latitude!,
      longitude: dto.longitude!,
      reportedAt: dto.reportedAt,
      ingestedAt: dto.ingestedAt,
    );
  });

  @override
  Future<DeviceResult<DeviceLocationTrigger>> triggerDeviceLocation({
    required String license,
    required String petId,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    final dto = await _api.triggerDeviceLocation(
      license: license,
      petId: petId,
      cancellation: cancellation,
    );
    return DeviceLocationTrigger(
      triggeredAt: dto.triggeredAt,
      accepted: dto.accepted,
    );
  });

  @override
  Future<DeviceResult<FeederStorage>> getFeederStorage({
    required String license,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    return (await _api.getFeederStorage(
      license: license,
      cancellation: cancellation,
    )).toDomain();
  });

  @override
  Future<DeviceResult<WaterLevel>> getWaterLevel({
    required String license,
    RequestCancellation? cancellation,
  }) => _perform(() async {
    return (await _api.getWaterLevel(
      license: license,
      cancellation: cancellation,
    )).toDomain();
  });

  DeviceOnlineStatus _statusValue(String raw) => switch (raw) {
    'DEVICE_ONLINE_STATUS_ONLINE' => DeviceOnlineStatus.online,
    'DEVICE_ONLINE_STATUS_OFFLINE' => DeviceOnlineStatus.offline,
    'DEVICE_ONLINE_STATUS_SLEEP' => DeviceOnlineStatus.sleep,
    _ => DeviceOnlineStatus.unknown,
  };

  DeviceBindingStatus _bindingStatusValue(String raw) => switch (raw) {
    'LICENSE_BINDING_STATUS_UNBOUND' => DeviceBindingStatus.unbound,
    'LICENSE_BINDING_STATUS_BOUND_BY_ME' => DeviceBindingStatus.boundByMe,
    'LICENSE_BINDING_STATUS_BOUND_BY_OTHER' => DeviceBindingStatus.boundByOther,
    'LICENSE_BINDING_STATUS_DEVICE_NOT_REGISTERED' =>
      DeviceBindingStatus.deviceNotRegistered,
    'LICENSE_BINDING_STATUS_UNSPECIFIED' => DeviceBindingStatus.unspecified,
    _ => DeviceBindingStatus.unknown,
  };

  DeviceType _deviceTypeValue(String raw) => switch (raw) {
    'DEVICE_TYPE_FEEDER' => DeviceType.feeder,
    'DEVICE_TYPE_LITTER_BOX' => DeviceType.litterBox,
    'DEVICE_TYPE_COLLAR' => DeviceType.collar,
    'DEVICE_TYPE_WATER_FOUNTAIN' => DeviceType.waterFountain,
    'DEVICE_TYPE_CAMERA' => DeviceType.camera,
    'collar' => DeviceType.collar,
    'feeder' => DeviceType.feeder,
    _ => DeviceType.unknown,
  };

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
      'DEVICE_FIRMWARE_CHECK_INVALID' ||
      'DEVICE_FIRMWARE_UPGRADE_REQUEST_INVALID' ||
      'DEVICE_FIRMWARE_STATUS_INVALID' ||
      'REQUEST_INVALID' => DeviceFailureKind.validation,
      'DEVICE_OFFLINE' => DeviceFailureKind.deviceRejected,
      'DEVICE_STATE_CONFLICT' ||
      'DEVICE_FIRMWARE_ALREADY_LATEST' ||
      'DEVICE_OTA_IN_PROGRESS' ||
      // 喂食器粮仓余量只接受喂食器 license，其它类型是接入 bug。
      'DEVICE_TYPE_MISMATCH' ||
      'RESOURCE_CONFLICT' ||
      'DEVICE_IDEMPOTENCY_CONFLICT' => DeviceFailureKind.conflict,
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
      _ when statusCode == 409 => DeviceFailureKind.conflict,
      _ when statusCode == 429 => DeviceFailureKind.rateLimited,
      _ when statusCode >= 500 => DeviceFailureKind.serviceUnavailable,
      _ => DeviceFailureKind.unknown,
    };
  }
}

/// 演示模式（Preview/测试）喂食器粮仓余量：本地 Mock，单位克。
/// 真实实现走 `GET /furball_home/devices/items/{license}/feeder_storage`。
const double previewFeederStorageWeightGrams = 1200;

/// 演示模式（Preview/测试）饮水机水位：本地 Mock，单位固定毫升。
/// 真实实现走 `GET /furball_home/devices/items/{license}/water_level`。
const int previewWaterVolumeMilliliters = 800;
const int previewWaterTemperatureCelsius = 20;
const int previewWaterQualityPercent = 100;

final class PreviewDeviceRepository
    implements
        DeviceRepository,
        CollarLocationRepository,
        DeviceLastReportRepository,
        DeviceLocationTriggerRepository,
        FeederStorageRepository,
        WaterLevelRepository,
        CollarAlarmRepository,
        GeofenceRepository {
  const PreviewDeviceRepository({this.devices = const <DeviceSummary>[]});

  final List<DeviceSummary> devices;

  @override
  Future<DeviceResult<DeviceListSnapshot>> getDevices({
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceListSnapshot>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<DeviceListSnapshot>(
      DeviceListSnapshot(devices: devices, total: devices.length),
    );
  }

  @override
  Future<DeviceResult<DeviceBindCode>> allocateBindCode({
    String? uid,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceBindCode>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<DeviceBindCode>(
      DeviceBindCode(
        value: 'DEMO1234',
        expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 10)),
      ),
    );
  }

  @override
  Future<DeviceResult<DeviceLocation>> getDeviceLocation({
    required String petId,
    required String license,
    required DateTime localDate,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceLocation>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<DeviceLocation>(
      DeviceLocation(
        latitude: 31.2304,
        longitude: 121.4737,
        occurredAt: DateTime.now().toUtc(),
      ),
    );
  }

  @override
  Future<DeviceResult<DeviceLastReport?>> getLastReport({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceLastReport?>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    // Preview 无真实设备上报数据，返回成功空结果，由调用方降级到手机定位。
    return const DeviceSucceeded<DeviceLastReport?>(null);
  }

  @override
  Future<DeviceResult<DeviceLocationTrigger>> triggerDeviceLocation({
    required String license,
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceLocationTrigger>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    // 预览/演示模式不接触真实设备：直接返回"已受理"，由调用方继续走现有的预览定位。
    return DeviceSucceeded<DeviceLocationTrigger>(
      DeviceLocationTrigger(
        triggeredAt: DateTime.now().toUtc(),
        accepted: true,
      ),
    );
  }

  @override
  Future<DeviceResult<FeederStorage>> getFeederStorage({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<FeederStorage>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    // 演示模式继续用本地 Mock，不请求真实环境。
    return DeviceSucceeded<FeederStorage>(
      FeederStorage(
        license: license,
        hasData: true,
        remainingWeight: previewFeederStorageWeightGrams,
        reportedAtMilliseconds: DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
    );
  }

  @override
  Future<DeviceResult<WaterLevel>> getWaterLevel({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<WaterLevel>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    // 演示模式继续用本地 Mock，不请求真实环境。
    return DeviceSucceeded<WaterLevel>(
      WaterLevel(
        license: license,
        hasData: true,
        volumeMilliliters: previewWaterVolumeMilliliters,
        waterTemperatureCelsius: previewWaterTemperatureCelsius,
        qualityPercent: previewWaterQualityPercent,
        reportedAtMilliseconds: DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
    );
  }

  @override
  Future<DeviceResult<DevicePlayAlarmResult>> playCollarAlarm({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DevicePlayAlarmResult>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<DevicePlayAlarmResult>(
      DevicePlayAlarmResult(
        license: license,
        operatedAtMilliseconds: DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
    );
  }

  @override
  Future<DeviceResult<DeviceOnlineStatus>> getDeviceStatusByLicense(
    String license, {
    RequestCancellation? cancellation,
  }) async {
    return const DeviceSucceeded<DeviceOnlineStatus>(DeviceOnlineStatus.online);
  }

  @override
  Future<DeviceResult<DeviceBindCodeStatus>> getDeviceStatusByBindCode(
    String bindCode, {
    RequestCancellation? cancellation,
  }) async {
    return const DeviceSucceeded<DeviceBindCodeStatus>(
      DeviceBindCodeStatus(
        onlineStatus: DeviceOnlineStatus.online,
        bindingStatus: DeviceBindingStatus.unbound,
        // 演示模式没有真实设备：给一个固定的假 license，让手机扫码添加链路
        // 也能走到命名页（与真机服务端回吐 license 的行为保持一致）。
        license: '80e8b98512964f3d808ec773892bf9e6',
      ),
    );
  }

  @override
  Future<DeviceResult<DeviceLicenseStatus>> getLicenseBindingStatus(
    String license, {
    RequestCancellation? cancellation,
  }) async {
    return const DeviceSucceeded<DeviceLicenseStatus>(
      DeviceLicenseStatus(
        bindingStatus: DeviceBindingStatus.unbound,
        deviceType: DeviceType.unknown,
      ),
    );
  }

  @override
  Future<DeviceResult<DeviceLicenseStatus>> getMacBindingStatus(
    String mac, {
    RequestCancellation? cancellation,
  }) async {
    return const DeviceSucceeded<DeviceLicenseStatus>(
      DeviceLicenseStatus(
        bindingStatus: DeviceBindingStatus.unbound,
        deviceType: DeviceType.unknown,
      ),
    );
  }

  @override
  Future<DeviceResult<FirmwareUpgradeCheck>> checkFirmwareUpgrade({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<FirmwareUpgradeCheck>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    // Preview 不承担真实固件发布数据；未注入真实仓库时固件版本页保留本地
    // 演示（与既有行为一致），因此这里直接返回「无需升级」。
    return const DeviceSucceeded<FirmwareUpgradeCheck>(
      FirmwareUpgradeCheck(needsUpgrade: false),
    );
  }

  @override
  Future<DeviceResult<FirmwareUpgradeTask>> upgradeFirmware({
    required String license,
    required FirmwarePackage firmware,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<FirmwareUpgradeTask>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    // Preview：仅用于接口占位；真实升级由固件版本页在无真实仓库时保留的
    // 本地演示负责，这里返回一个模拟已下发的任务。
    return DeviceSucceeded<FirmwareUpgradeTask>(
      FirmwareUpgradeTask(
        taskId: 'preview-ota-task',
        deviceId: 'preview-bound-device',
        license: license,
        version: firmware.version,
        status: 'DEVICE_OTA_STATUS_DISPATCHED',
        dispatchedAt: DateTime.now().toUtc(),
      ),
    );
  }

  @override
  Future<DeviceResult<FirmwareUpgradeStatus>> getFirmwareUpgradeStatus({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<FirmwareUpgradeStatus>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    // Preview 不参与真实进度轮询；返回无任务，由调用方停留在开始升级态。
    return const DeviceSucceeded<FirmwareUpgradeStatus>(
      FirmwareUpgradeStatus(),
    );
  }

  @override
  Future<DeviceResult<DeviceBindResult>> bindDevice({
    required String license,
    required String name,
    String? petId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceBindResult>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final now = DateTime.now().toUtc();
    return DeviceSucceeded<DeviceBindResult>(
      DeviceBindResult(
        device: DeviceSummary(
          deviceId: 'preview-bound-device',
          type: DeviceType.feeder,
          serverTypeCode: 'DEVICE_TYPE_FEEDER',
          name: name,
          onlineStatus: DeviceOnlineStatus.online,
          serverOnlineStatusCode: 'DEVICE_ONLINE_STATUS_ONLINE',
          modelCode: 'PREVIEW_MQ_FEEDER',
          firmwareVersion: '1.0.0',
          lastSeenAt: now,
          lastSyncedAt: now,
          createdAt: now,
          isOwner: true,
          license: license,
        ),
      ),
    );
  }

  @override
  Future<DeviceResult<CollarPetRebindResult>> rebindCollarPet({
    required String deviceId,
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<CollarPetRebindResult>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    // 预览链路不做真实换绑：按接口口径回显本次的 deviceId / petId。
    return DeviceSucceeded<CollarPetRebindResult>(
      CollarPetRebindResult(
        deviceId: deviceId,
        petId: petId,
        reboundAt: DateTime.now().toUtc(),
      ),
    );
  }

  @override
  Future<DeviceResult<DeviceUnbindResult>> unbindDevice({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceUnbindResult>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<DeviceUnbindResult>(
      DeviceUnbindResult(
        deviceId: 'preview-bound-device',
        unboundAt: DateTime.now().toUtc(),
      ),
    );
  }

  @override
  Future<DeviceResult<DeviceRenameResult>> updateDeviceName({
    required String license,
    required String name,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceRenameResult>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final trimmedName = name.trim();
    if (license.trim().isEmpty || trimmedName.isEmpty) {
      return const DeviceFailed<DeviceRenameResult>(
        DeviceFailure(kind: DeviceFailureKind.validation),
      );
    }
    return DeviceSucceeded<DeviceRenameResult>(
      DeviceRenameResult(license: license, name: trimmedName),
    );
  }

  @override
  Future<DeviceResult<DeviceUnbindResult>> unbindDeviceById({
    required String deviceId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceUnbindResult>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<DeviceUnbindResult>(
      DeviceUnbindResult(deviceId: deviceId, unboundAt: DateTime.now().toUtc()),
    );
  }

  @override
  Future<DeviceResult<DeviceLeaveResult>> leaveDevice({
    required String deviceId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceLeaveResult>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<DeviceLeaveResult>(
      DeviceLeaveResult(deviceId: deviceId, leftAt: DateTime.now().toUtc()),
    );
  }

  @override
  Future<DeviceResult<List<Geofence>>> getGeofences({
    required String deviceId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<List<Geofence>>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<List<Geofence>>(
      List<Geofence>.unmodifiable(_previewGeofences(deviceId)),
    );
  }

  @override
  Future<DeviceResult<Geofence>> getGeofence({
    required String deviceId,
    required String geofenceId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<Geofence>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final index = _previewGeofences(
      deviceId,
    ).indexWhere((item) => item.geofenceId == geofenceId);
    if (index < 0) {
      return const DeviceFailed<Geofence>(
        DeviceFailure(
          kind: DeviceFailureKind.notFound,
          serverCode: 'DEVICE_RESOURCE_NOT_FOUND',
        ),
      );
    }
    return DeviceSucceeded<Geofence>(_previewGeofences(deviceId)[index]);
  }

  @override
  Future<DeviceResult<Geofence>> saveGeofence({
    required GeofenceSaveInput input,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<Geofence>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final now = DateTime.now().toUtc();
    final id = input.geofenceId?.isNotEmpty == true
        ? input.geofenceId!
        : 'preview-geofence-${now.microsecondsSinceEpoch}';
    final geofence = Geofence(
      geofenceId: id,
      deviceId: input.deviceId,
      petId: '',
      name: input.name,
      enabled: input.enabled,
      geometry: input.geometry,
      createdAt: now,
      updatedAt: now,
    );
    final areas = _previewGeofences(input.deviceId);
    final existingIndex = areas.indexWhere((item) => item.geofenceId == id);
    if (existingIndex >= 0) {
      areas[existingIndex] = geofence;
    } else {
      areas.insert(0, geofence);
    }
    return DeviceSucceeded<Geofence>(geofence);
  }

  @override
  Future<DeviceResult<GeofenceToggleResult>> setGeofenceEnabled({
    required String deviceId,
    required String geofenceId,
    required bool enabled,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<GeofenceToggleResult>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final now = DateTime.now().toUtc();
    final areas = _previewGeofences(deviceId);
    final index = areas.indexWhere((item) => item.geofenceId == geofenceId);
    if (index < 0) {
      return const DeviceFailed<GeofenceToggleResult>(
        DeviceFailure(
          kind: DeviceFailureKind.notFound,
          serverCode: 'DEVICE_RESOURCE_NOT_FOUND',
        ),
      );
    }
    final current = areas[index];
    final updated = Geofence(
      geofenceId: current.geofenceId,
      deviceId: current.deviceId,
      petId: current.petId,
      name: current.name,
      enabled: enabled,
      geometry: current.geometry,
      createdAt: current.createdAt,
      updatedAt: now,
    );
    areas[index] = updated;
    return DeviceSucceeded<GeofenceToggleResult>(
      GeofenceToggleResult(
        geofenceId: geofenceId,
        enabled: enabled,
        updatedAt: now,
      ),
    );
  }

  @override
  Future<DeviceResult<GeofenceDeleteResult>> deleteGeofence({
    required String deviceId,
    required String geofenceId,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<GeofenceDeleteResult>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final areas = _previewGeofences(deviceId);
    final before = areas.length;
    areas.removeWhere((item) => item.geofenceId == geofenceId);
    if (areas.length == before) {
      return const DeviceFailed<GeofenceDeleteResult>(
        DeviceFailure(
          kind: DeviceFailureKind.notFound,
          serverCode: 'DEVICE_RESOURCE_NOT_FOUND',
        ),
      );
    }
    return DeviceSucceeded<GeofenceDeleteResult>(
      GeofenceDeleteResult(
        geofenceId: geofenceId,
        deletedAt: DateTime.now().toUtc(),
      ),
    );
  }
}

final Map<String, List<Geofence>> _previewGeofenceStore =
    <String, List<Geofence>>{};

List<Geofence> _previewGeofences(String deviceId) {
  return _previewGeofenceStore.putIfAbsent(deviceId, () => <Geofence>[]);
}
