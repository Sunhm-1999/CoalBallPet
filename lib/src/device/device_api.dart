import '../auth/authenticated_api_client.dart';
import '../network/api_timeouts.dart';
import '../network/api_transport_types.dart';
import 'device_models.dart';

final class DeviceListPageDto {
  DeviceListPageDto({
    required List<DeviceSummaryDto> devices,
    required this.total,
    required this.page,
    required this.pageSize,
  }) : devices = List<DeviceSummaryDto>.unmodifiable(devices);

  final List<DeviceSummaryDto> devices;
  final int total;
  final int page;
  final int pageSize;
}

final class DeviceSummaryDto {
  const DeviceSummaryDto({
    required this.deviceId,
    required this.deviceType,
    required this.name,
    required this.onlineStatus,
    required this.modelCode,
    required this.firmwareVersion,
    this.license,
    this.petId,
    this.companyId,
    this.productId,
    required this.batteryPercent,
    required this.lastSeenAt,
    required this.lastSyncedAt,
    required this.createdAt,
    required this.isOwner,
    required this.sharedByDisplayName,
    this.camId,
    this.iccid,
    this.cameraAbility,
  });

  final String deviceId;
  final String deviceType;
  final String name;
  final String onlineStatus;
  final String modelCode;
  final String firmwareVersion;
  final int? batteryPercent;
  final DateTime? lastSeenAt;
  final DateTime? lastSyncedAt;
  final DateTime createdAt;
  final bool isOwner;
  final String? sharedByDisplayName;

  /// 设备厂商（xiaohe_paas）侧流媒体凭据；后端未下发时为空。
  final String? companyId;
  final String? productId;
  final String? license;
  final String? petId;
  final int? camId;

  /// SIM 卡 ICCID（流量卡号），仅设备所有者返回；后端未下发时为空。
  final String? iccid;

  /// 是否具备摄像头能力（device 表 `camera_ability`）；后端未下发时为空。
  final bool? cameraAbility;

  DeviceSummary toDomain() {
    return DeviceSummary(
      deviceId: deviceId,
      type: _deviceType(deviceType),
      serverTypeCode: deviceType,
      name: name,
      onlineStatus: _onlineStatus(onlineStatus),
      serverOnlineStatusCode: onlineStatus,
      modelCode: modelCode,
      firmwareVersion: firmwareVersion,
      license: license,
      petId: petId,
      companyId: companyId,
      productId: productId,
      batteryPercent: batteryPercent,
      lastSeenAt: lastSeenAt,
      lastSyncedAt: lastSyncedAt,
      createdAt: createdAt,
      isOwner: isOwner,
      sharedByDisplayName: sharedByDisplayName,
      camId: camId,
      iccid: iccid,
      cameraAbility: cameraAbility,
    );
  }
}

/// 绑定接口的响应：设备投影。
final class DeviceBindResultDto {
  const DeviceBindResultDto({required this.device});

  final DeviceSummaryDto device;

  DeviceBindResult toDomain() => DeviceBindResult(device: device.toDomain());
}

/// 项圈绑定宠物 / 换绑接口的响应（`POST …/items/{deviceId}/pet_rebind`）。
final class CollarPetRebindDto {
  const CollarPetRebindDto({
    required this.deviceId,
    required this.petId,
    required this.reboundAt,
  });

  final String deviceId;
  final String petId;

  /// 绑定完成时刻（UTC）。
  final DateTime reboundAt;

  CollarPetRebindResult toDomain() => CollarPetRebindResult(
    deviceId: deviceId,
    petId: petId,
    reboundAt: reboundAt,
  );
}

final class GeofenceDto {
  const GeofenceDto({
    required this.geofenceId,
    required this.deviceId,
    required this.petId,
    required this.name,
    required this.enabled,
    required this.geometry,
    required this.createdAt,
    required this.updatedAt,
  });

  final String geofenceId;
  final String deviceId;
  final String petId;
  final String name;
  final bool enabled;
  final GeofenceGeometry geometry;
  final DateTime createdAt;
  final DateTime updatedAt;

  Geofence toDomain() => Geofence(
    geofenceId: geofenceId,
    deviceId: deviceId,
    petId: petId,
    name: name,
    enabled: enabled,
    geometry: geometry,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

final class DeviceGeofencePageDto {
  DeviceGeofencePageDto({
    required this.deviceId,
    required List<GeofenceDto> geofences,
    required this.total,
    required this.page,
    required this.pageSize,
  }) : geofences = List<GeofenceDto>.unmodifiable(geofences);

  final String deviceId;
  final List<GeofenceDto> geofences;
  final int total;
  final int page;
  final int pageSize;
}

final class GeofenceToggleResultDto {
  const GeofenceToggleResultDto({
    required this.geofenceId,
    required this.enabled,
    required this.updatedAt,
  });

  final String geofenceId;
  final bool enabled;
  final DateTime updatedAt;

  GeofenceToggleResult toDomain() => GeofenceToggleResult(
    geofenceId: geofenceId,
    enabled: enabled,
    updatedAt: updatedAt,
  );
}

final class GeofenceDeleteResultDto {
  const GeofenceDeleteResultDto({
    required this.geofenceId,
    required this.deletedAt,
  });

  final String geofenceId;
  final DateTime deletedAt;

  GeofenceDeleteResult toDomain() =>
      GeofenceDeleteResult(geofenceId: geofenceId, deletedAt: deletedAt);
}

final class DeviceBindCodeDto {
  const DeviceBindCodeDto({required this.bindCode, required this.expiresAt});

  final String bindCode;
  final DateTime expiresAt;
}

final class DeviceBindCodeStatusDto {
  const DeviceBindCodeStatusDto({
    required this.onlineStatus,
    required this.bindingStatus,
    this.license = '',
  });

  final String onlineStatus;
  final String bindingStatus;

  /// 服务端按绑定码解析出的设备 license。
  ///
  /// 绑定码未分配 / 已过期 / 设备还没上报时为空串；老版本服务端可能根本没有这个
  /// 字段，因此按缺省空串读取，不能当解析失败。
  final String license;
}

/// license 绑定状态预检响应（新增 deviceType 字段，供项圈宠物绑定流程使用）。
///
/// [license] 只在 MAC 口径的预检（`binding_status/mac`）里下发：服务端按 MAC
/// 反查出设备真实 license，客户端后续在线状态查询与绑定都必须用它。设备未注册
/// 时该字段为空字符串，不能拿它去调后续接口。
final class DeviceLicenseStatusDto {
  const DeviceLicenseStatusDto({
    required this.status,
    required this.deviceType,
    this.license = '',
  });

  final String status;
  final String deviceType;
  final String license;
}

/// 固件升级检查响应（`GET /furball_home/devices/firmware/check`）。
///
/// 无需升级时服务端只返回 `needsUpgrade=false`，不带 `firmware`。
final class FirmwareUpgradeCheckDto {
  const FirmwareUpgradeCheckDto({required this.needsUpgrade, this.firmware});

  final bool needsUpgrade;

  /// 最新固件包；仅需要升级时非空。
  final FirmwarePackageDto? firmware;

  FirmwareUpgradeCheck toDomain() => FirmwareUpgradeCheck(
    needsUpgrade: needsUpgrade,
    firmware: firmware?.toDomain(),
  );
}

/// 固件包信息：版本展示值、字节大小、文件 MD5 与 COS 对象键。
final class FirmwarePackageDto {
  const FirmwarePackageDto({
    required this.version,
    required this.sizeBytes,
    required this.md5,
    required this.objectKey,
  });

  final String version;
  final int sizeBytes;
  final String md5;
  final String objectKey;

  FirmwarePackage toDomain() => FirmwarePackage(
    version: version,
    sizeBytes: sizeBytes,
    md5: md5,
    objectKey: objectKey,
  );
}

/// 固件升级任务下发响应（`POST /furball_home/devices/firmware/upgrade`）。
final class FirmwareUpgradeTaskDto {
  const FirmwareUpgradeTaskDto({
    required this.taskId,
    required this.license,
    required this.version,
    required this.status,
    required this.dispatchedAt,
    this.deviceId = '',
    this.progressPercent = 0,
    this.errorMessage = '',
    this.updatedAt,
  });

  final String taskId;
  final String deviceId;
  final String license;
  final String version;
  final String status;
  final DateTime dispatchedAt;
  final int progressPercent;
  final String errorMessage;
  final DateTime? updatedAt;

  FirmwareUpgradeTask toDomain() => FirmwareUpgradeTask(
    taskId: taskId,
    deviceId: deviceId,
    license: license,
    version: version,
    status: status,
    dispatchedAt: dispatchedAt,
    progressPercent: progressPercent,
    errorMessage: errorMessage,
    updatedAt: updatedAt,
  );
}

/// 固件升级状态轮询响应（`GET /furball_home/devices/firmware/upgrade/status`）。
///
/// 从未发起过升级时服务端返回空对象，[task] 为 `null`。
final class FirmwareUpgradeStatusDto {
  const FirmwareUpgradeStatusDto({this.task});

  final FirmwareUpgradeTaskDto? task;

  FirmwareUpgradeStatus toDomain() =>
      FirmwareUpgradeStatus(task: task?.toDomain());
}

/// 设备最后一次上报的 GPS 定位。
///
/// `report == null` 表示设备从未上报定位（HTTP 仍为 200），不是错误。
final class DeviceLastReportDto {
  const DeviceLastReportDto({
    this.license = '',
    this.latitude,
    this.longitude,
    this.reportedAt,
    this.ingestedAt,
  });

  final String license;
  final double? latitude;
  final double? longitude;

  /// 定位采集时间；服务端未上报有效时间时为 `null`。
  final DateTime? reportedAt;

  /// 服务端入库时间；服务端未上报有效时间时为 `null`。
  final DateTime? ingestedAt;

  bool get hasPosition =>
      latitude != null &&
      longitude != null &&
      latitude!.abs() <= 90 &&
      longitude!.abs() <= 180;
}

/// 触发实时定位的响应（`POST /furball_home/devices/items/{license}/location/refresh`）。
///
/// 只代表"指令已下发且设备受理"；坐标要等设备上报后用 [DeviceLastReportDto] 读。
final class DeviceLocationTriggerDto {
  const DeviceLocationTriggerDto({
    required this.triggeredAt,
    required this.accepted,
  });

  /// 服务端下发（或窗口内复用）本次触发的时刻。
  final DateTime triggeredAt;

  /// 设备是否已受理本次定位指令。
  final bool accepted;
}

/// 喂食器粮仓余量响应（`GET /furball_home/devices/items/{license}/feeder_storage`）。
///
/// 从未上报过粮仓数据时 HTTP 仍为 200，`hasData=false`、`reportedAt="0"`，
/// 客户端必须先判断 [hasData]，不得把「无数据」当错误或展示 0 g。
///
/// 字段编码：`remainingWeight` 是 JSON number（克），
/// `reportedAt` 是 protobuf int64 的十进制字符串（Unix 毫秒），
/// 必须显式做字符串 → int 转换，不能按 number 解析。
final class FeederStorageDto {
  const FeederStorageDto({
    required this.license,
    required this.hasData,
    required this.remainingWeight,
    required this.reportedAtMilliseconds,
  });

  final String license;
  final bool hasData;
  final double remainingWeight;
  final int reportedAtMilliseconds;

  FeederStorage toDomain() => FeederStorage(
    license: license,
    hasData: hasData,
    remainingWeight: remainingWeight,
    reportedAtMilliseconds: reportedAtMilliseconds,
  );
}

/// 饮水机水位响应（`GET /furball_home/devices/items/{license}/water_level`）。
///
/// 从未上报过水位信息时 HTTP 仍为 200，`hasData=false`、`reportedAt="0"`，
/// 客户端必须先判断 [hasData]，不得把「无数据」当错误或展示 0 ml。
///
/// 字段编码：`volume` / `waterTemp` / `quality` 是 JSON number（int32），
/// `reportedAt` 是 protobuf int64 的十进制字符串（Unix 毫秒），
/// 必须显式做字符串 → int 转换，不能按 number 解析。
final class WaterLevelDto {
  const WaterLevelDto({
    required this.license,
    required this.hasData,
    required this.volume,
    required this.waterTemp,
    required this.quality,
    required this.reportedAtMilliseconds,
  });

  final String license;
  final bool hasData;

  /// 水箱剩余水量，单位毫升（ml）。
  final int volume;

  /// 水温，单位摄氏度（℃）；设备不上报时后端按 0 返回。
  final int waterTemp;

  /// 水质百分比（0–100）；设备不上报时后端按 0 返回。
  final int quality;

  final int reportedAtMilliseconds;

  WaterLevel toDomain() => WaterLevel(
    license: license,
    hasData: hasData,
    volumeMilliliters: volume,
    waterTemperatureCelsius: waterTemp,
    qualityPercent: quality,
    reportedAtMilliseconds: reportedAtMilliseconds,
  );
}

final class DeviceUnbindResultDto {
  const DeviceUnbindResultDto({
    required this.deviceId,
    required this.unboundAt,
  });

  final String deviceId;
  final DateTime unboundAt;
}

final class DeviceRenameResultDto {
  const DeviceRenameResultDto({required this.license, required this.name});

  final String license;
  final String name;

  DeviceRenameResult toDomain() =>
      DeviceRenameResult(license: license, name: name);
}

final class DeviceLocationDto {
  const DeviceLocationDto({
    required this.occurredAt,
    required this.latitude,
    required this.longitude,
  });

  final DateTime? occurredAt;
  final double latitude;
  final double longitude;

  DeviceLocation toDomain() => DeviceLocation(
    latitude: latitude,
    longitude: longitude,
    occurredAt: occurredAt,
  );
}

final class DevicePlayAlarmResultDto {
  const DevicePlayAlarmResultDto({
    required this.license,
    required this.operatedAt,
  });

  final String license;
  final int operatedAt;

  DevicePlayAlarmResult toDomain() => DevicePlayAlarmResult(
    license: license,
    operatedAtMilliseconds: operatedAt,
  );
}

final class DeviceLeaveResultDto {
  const DeviceLeaveResultDto({required this.deviceId, required this.leftAt});

  final String deviceId;
  final DateTime leftAt;

  DeviceLeaveResult toDomain() =>
      DeviceLeaveResult(deviceId: deviceId, leftAt: leftAt);
}

final class DeviceApi {
  const DeviceApi(this._client);

  static const listPath = '/furball_home/devices';
  static const allocateBindCodePath = '/furball_home/devices/bind_codes';
  static const bindDevicePath = '/furball_home/devices/bind';
  static const unbindDevicePath = '/furball_home/devices/unbind';
  static const updateDeviceNamePath = '/furball_home/devices/update_name';
  static const playAlarmPath = '/furball_home/devices/play_alarm';
  static const deviceItemsPathPrefix = '/furball_home/devices/items';
  static const statusByLicensePrefix = '/furball_home/devices/status/license/';
  static const statusByBindCodePrefix =
      '/furball_home/devices/status/bind_code/';
  static const bindingStatusByLicensePrefix =
      '/furball_home/devices/binding_status/license/';
  static const bindingStatusByMacPrefix =
      '/furball_home/devices/binding_status/mac/';
  static const firmwareCheckPath = '/furball_home/devices/firmware/check';
  static const firmwareUpgradePath = '/furball_home/devices/firmware/upgrade';
  static const firmwareUpgradeStatusPath =
      '/furball_home/devices/firmware/upgrade/status';
  static const lastReportByLicensePrefix =
      '/furball_home/devices/last_report/license/';
  static const saveGeofencePath = '/furball_home/devices/geofences/save';

  final AuthenticatedApiClient _client;

  Future<DeviceListPageDto> listDevices({
    required int page,
    required int pageSize,
    RequestCancellation? cancellation,
  }) async {
    if (page < 1) {
      throw ArgumentError.value(page, 'page', 'Must be at least 1.');
    }
    if (pageSize < 1 || pageSize > 50) {
      throw ArgumentError.value(pageSize, 'pageSize', 'Must be from 1 to 50.');
    }
    final response = await _client.getJson(
      listPath,
      query: <String, String>{'page': '$page', 'pageSize': '$pageSize'},
      cancellation: cancellation,
      // 设备清单是设备页 / 签到 / 权益 / 小屋共用的首屏清单，默认 5s 在真机上
      // 已被观测到掐断正常响应（见 [ApiTimeouts.deviceList] 的出处）。
      timeout: ApiTimeouts.deviceList,
    );
    final reader = _DeviceJsonReader(response);
    final total = reader.requiredInt64('total');
    final actualPage = reader.requiredInt('page');
    final actualPageSize = reader.requiredInt('pageSize');
    final devices = reader
        .requiredObjectList('devices')
        .map(_parseDevice)
        .toList();
    if (total < 0 ||
        actualPage < 1 ||
        actualPageSize < 1 ||
        actualPageSize > 50 ||
        total < devices.length) {
      throw const FormatException('Device pagination metadata is invalid.');
    }
    return DeviceListPageDto(
      devices: devices,
      total: total,
      page: actualPage,
      pageSize: actualPageSize,
    );
  }

  /// 分配二维码绑定码（链路二专用）。
  ///
  /// [uid] 可选：服务端以网关注入身份为准，不一致返回 400。
  Future<DeviceBindCodeDto> allocateBindCode({String? uid}) async {
    final response = await _client.postJson(
      allocateBindCodePath,
      <String, Object?>{
        if (uid != null && uid.trim().isNotEmpty) 'uid': uid.trim(),
      },
    );
    final reader = _DeviceJsonReader(response);
    return DeviceBindCodeDto(
      bindCode: reader.requiredString('bindCode'),
      expiresAt: reader.requiredUnixDateTime('expiresAt'),
    );
  }

  /// 按 license 查询设备实时在线状态。
  Future<String> getDeviceStatusByLicense(String license) {
    return _getDeviceStatus(
      '$statusByLicensePrefix${Uri.encodeComponent(license)}',
    );
  }

  /// 按绑定码查询设备实时状态（在线状态 + 当前账号绑定关系）。
  ///
  /// 绑定码尚未上报设备时 `bindingStatus` 为 UNSPECIFIED。
  Future<DeviceBindCodeStatusDto> getDeviceStatusByBindCode(
    String bindCode,
  ) async {
    final response = await _client.getJson(
      '$statusByBindCodePrefix${Uri.encodeComponent(bindCode)}',
    );
    final reader = _DeviceJsonReader(response);
    return DeviceBindCodeStatusDto(
      onlineStatus: reader.requiredString('onlineStatus'),
      bindingStatus: reader.requiredString('bindingStatus'),
      license: reader.protoString('license'),
    );
  }

  /// 按 license 查询设备最后一次上报的 GPS 定位。
  ///
  /// 设备从未上报定位时接口返回 HTTP 200 且 `report == null`，
  /// 客户端不得把「无数据」当错误处理。
  Future<DeviceLastReportDto> getDeviceLastReportByLicense(
    String license, {
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '$lastReportByLicensePrefix${Uri.encodeComponent(license)}',
      cancellation: cancellation,
    );
    final reader = _DeviceJsonReader(response);
    final rawReport = response['report'];
    DeviceLastReportDto? report;
    if (rawReport is Map) {
      final reportReader = _DeviceJsonReader(
        rawReport.map((key, value) => MapEntry(key.toString(), value)),
      );
      report = DeviceLastReportDto(
        latitude: reportReader.optionalDouble('latitude'),
        longitude: reportReader.optionalDouble('longitude'),
        reportedAt: reportReader.optionalUnixDateTime('reportedAt'),
        ingestedAt: reportReader.optionalUnixDateTime('ingestedAt'),
      );
    }
    return DeviceLastReportDto(
      license: reader.requiredString('license'),
      latitude: report?.latitude,
      longitude: report?.longitude,
      reportedAt: report?.reportedAt,
      ingestedAt: report?.ingestedAt,
    );
  }

  /// 触发一次实时定位：只下发指令并立即返回，**不同步等待坐标**。
  ///
  /// 返回的 `triggeredAt` 是服务端下发时刻（同一设备在服务端去重窗口内重复调用会复用
  /// 同一个值）。设备随后上报的定位点由后端落时序库，客户端用
  /// [getDeviceLastReportByLicense] 轮询，以 `ingestedAt > triggeredAt` 判定拿到新位置。
  ///
  /// 这条调用只等"设备受理"（网关对几米 A64 只等 0x81，实测 0.5~1.3 秒），
  /// 因此不需要像同步定位那样放宽超时；设备离线时返回 412
  /// `DEVICE_LOCATION_OFFLINE_UNAVAILABLE`（判断按机器码，不按 HTTP 状态码）。
  Future<DeviceLocationTriggerDto> triggerDeviceLocation({
    required String license,
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '$deviceItemsPathPrefix/${Uri.encodeComponent(license.trim())}/location/refresh',
      <String, Object?>{'petId': petId},
      cancellation: cancellation,
      timeout: const Duration(seconds: 10),
    );
    final reader = _DeviceJsonReader(response);
    return DeviceLocationTriggerDto(
      triggeredAt: reader.requiredUnixMillisDateTime('triggeredAt'),
      // 服务端始终回传 accepted；字段缺失时按"已受理"处理，避免把契约演进当成失败。
      accepted:
          reader.protoBool('accepted') || !response.containsKey('accepted'),
    );
  }

  /// 按 license 查询喂食器粮仓余量（只读，无副作用，不需要幂等键）。
  ///
  /// 只认设备物理标识 [license]（不是 deviceId），且只有喂食器可调用：
  /// 其它类型设备服务端返回 409 `DEVICE_TYPE_MISMATCH`。
  /// 从未上报过粮仓数据时 HTTP 仍为 200 且 `hasData=false`。
  Future<FeederStorageDto> getFeederStorage({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final trimmedLicense = license.trim();
    if (trimmedLicense.isEmpty) {
      throw ArgumentError.value(license, 'license', 'Must not be empty.');
    }
    final response = await _client.getJson(
      '$deviceItemsPathPrefix/${Uri.encodeComponent(trimmedLicense)}'
      '/feeder_storage',
      cancellation: cancellation,
    );
    final reader = _DeviceJsonReader(response);
    final echoedLicense = reader.protoString('license');
    return FeederStorageDto(
      license: echoedLicense.isEmpty ? trimmedLicense : echoedLicense,
      hasData: reader.requiredBool('hasData'),
      remainingWeight: reader.requiredDouble('remainingWeight'),
      reportedAtMilliseconds: _parseUnixMillisString(
        'reportedAt',
        reader.source['reportedAt'],
      ),
    );
  }

  /// 按 license 查询饮水机水位（只读，无副作用，不需要幂等键）。
  ///
  /// 只认设备物理标识 [license]（不是 deviceId），且只有饮水机可调用：
  /// 其它类型设备服务端返回 409 `DEVICE_TYPE_MISMATCH`。
  /// 从未上报过水位信息时 HTTP 仍为 200 且 `hasData=false`。
  Future<WaterLevelDto> getWaterLevel({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final trimmedLicense = license.trim();
    if (trimmedLicense.isEmpty) {
      throw ArgumentError.value(license, 'license', 'Must not be empty.');
    }
    final response = await _client.getJson(
      '$deviceItemsPathPrefix/${Uri.encodeComponent(trimmedLicense)}'
      '/water_level',
      cancellation: cancellation,
    );
    final reader = _DeviceJsonReader(response);
    final echoedLicense = reader.protoString('license');
    return WaterLevelDto(
      license: echoedLicense.isEmpty ? trimmedLicense : echoedLicense,
      hasData: reader.requiredBool('hasData'),
      volume: reader.requiredInt('volume'),
      waterTemp: reader.requiredInt('waterTemp'),
      quality: reader.requiredInt('quality'),
      reportedAtMilliseconds: _parseUnixMillisString(
        'reportedAt',
        reader.source['reportedAt'],
      ),
    );
  }

  Future<String> _getDeviceStatus(String path) async {
    final response = await _client.getJson(path);
    return _DeviceJsonReader(response).requiredString('onlineStatus');
  }

  /// 按 license 预检当前账号的绑定关系。
  Future<DeviceLicenseStatusDto> getLicenseBindingStatus(String license) async {
    final response = await _client.getJson(
      '$bindingStatusByLicensePrefix${Uri.encodeComponent(license)}',
    );
    final reader = _DeviceJsonReader(response);
    return DeviceLicenseStatusDto(
      status: reader.requiredString('status'),
      deviceType: reader.protoString('deviceType'),
    );
  }

  /// 按蓝牙 MAC 预检当前账号的绑定关系（几米定位器蓝牙链路）。
  ///
  /// [mac] 取蓝牙地址（`D8:27:4D:62:E9:22` 或 `D8274D62E922` 都行，大小写与
  /// 分隔符由服务端归一，客户端只做非空校验、不自行判格式非法）。蓝牙添加链路
  /// 只有广播地址、没有机身 IMEI，平台侧对这类标识另建索引，因此不能走 license
  /// 口径的预检接口。
  ///
  /// 响应里的 [DeviceLicenseStatusDto.license] 是服务端按 MAC 反查出的设备真实
  /// license：后续在线状态查询与绑定都要用它；设备未注册时为空字符串。
  Future<DeviceLicenseStatusDto> getMacBindingStatus(String mac) async {
    final trimmed = mac.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(mac, 'mac', 'Must not be empty.');
    }
    final response = await _client.getJson(
      '$bindingStatusByMacPrefix${Uri.encodeComponent(trimmed)}',
    );
    final reader = _DeviceJsonReader(response);
    return DeviceLicenseStatusDto(
      status: reader.requiredString('status'),
      deviceType: reader.protoString('deviceType'),
      license: reader.protoString('license'),
    );
  }

  /// 按 license 检查设备固件是否有可升级版本（只读，无副作用）。
  Future<FirmwareUpgradeCheckDto> checkFirmwareUpgrade({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final trimmedLicense = license.trim();
    if (trimmedLicense.isEmpty) {
      throw ArgumentError('license is required.');
    }
    final response = await _client.getJson(
      firmwareCheckPath,
      query: <String, String>{'license': trimmedLicense},
      cancellation: cancellation,
    );
    final reader = _DeviceJsonReader(response);
    final needsUpgrade = reader.requiredBool('needsUpgrade');
    final rawFirmware = reader.optionalObject('firmware');
    if (needsUpgrade && rawFirmware == null) {
      throw const FormatException(
        'firmware is required when needsUpgrade is true.',
      );
    }
    FirmwarePackageDto? firmware;
    if (rawFirmware != null) {
      final firmwareReader = _DeviceJsonReader(rawFirmware);
      final rawSize = firmwareReader.source['size'];
      final sizeBytes = switch (rawSize) {
        int value when value >= 0 => value,
        String value => int.tryParse(value),
        _ => null,
      };
      if (sizeBytes == null || sizeBytes < 0) {
        throw const FormatException(
          'firmware.size must be a non-negative int64 value.',
        );
      }
      firmware = FirmwarePackageDto(
        version: firmwareReader.requiredString('version'),
        sizeBytes: sizeBytes,
        md5: firmwareReader.requiredString('md5'),
        objectKey: firmwareReader.requiredString('objectKey'),
      );
    }
    return FirmwareUpgradeCheckDto(
      needsUpgrade: needsUpgrade,
      firmware: firmware,
    );
  }

  /// 下发固件升级任务（写操作，由后端生成唯一 taskId 并防重复）。
  ///
  /// [firmware] 必须是检查接口返回的原样回传：version/size/md5/objectKey
  /// 不做改写、不新增字段；size 以字节十进制字符串提交，客户端不二次格式化。
  ///
  /// **同步语义**：服务端落库后下发 StartUpgrade 并同步等待设备
  /// `set_thing_reply`，最长等 30000ms 才返回；因此这里必须显式放宽「等响应」
  /// 超时（默认 5s 会让客户端在 5s 掐断，服务端看到 Canceled 并把任务标成
  /// 已放弃）。取值与出处见 [ApiTimeouts.firmwareUpgrade]。
  Future<FirmwareUpgradeTaskDto> upgradeFirmware({
    required String license,
    required FirmwarePackageDto firmware,
    RequestCancellation? cancellation,
  }) async {
    final trimmedLicense = license.trim();
    if (trimmedLicense.isEmpty) {
      throw ArgumentError('license is required.');
    }
    final response = await _client.postJson(
      firmwareUpgradePath,
      <String, Object?>{
        'license': trimmedLicense,
        'firmware': <String, Object?>{
          'version': firmware.version,
          'size': '${firmware.sizeBytes}',
          'md5': firmware.md5,
          'objectKey': firmware.objectKey,
        },
      },
      cancellation: cancellation,
      timeout: ApiTimeouts.firmwareUpgrade,
    );
    return _parseFirmwareTaskDto(response);
  }

  /// 查询固件升级任务状态（只读，用于进度轮询）。
  Future<FirmwareUpgradeStatusDto> getFirmwareUpgradeStatus({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final trimmedLicense = license.trim();
    if (trimmedLicense.isEmpty) {
      throw ArgumentError('license is required.');
    }
    final response = await _client.getJson(
      firmwareUpgradeStatusPath,
      query: <String, String>{'license': trimmedLicense},
      cancellation: cancellation,
    );
    final reader = _DeviceJsonReader(response);
    final rawTask = reader.optionalObject('task');
    if (rawTask == null) {
      return const FirmwareUpgradeStatusDto();
    }
    return FirmwareUpgradeStatusDto(task: _parseFirmwareTaskDto(rawTask));
  }

  /// 建立账号-设备绑定关系（两条链路共用，幂等）。
  ///
  /// [name] 去除首尾空白后长度必须为 1-10 字符。
  ///
  Future<DeviceBindResultDto> bindDevice({
    required String license,
    required String name,
    String? petId,
  }) async {
    final response = await _client.postJson(
      bindDevicePath,
      <String, Object?>{
        'license': license,
        'name': name,
        if (petId != null && petId.trim().isNotEmpty) 'petId': petId.trim(),
      },
      // 服务端绑定要下发 DeviceBindNotify 并等设备回执才返回，设备侧偶发
      // MQTT 重连时这一步会超过默认 5 秒（实测一次 5.0 秒超时、重试才成功）。
      timeout: const Duration(seconds: 20),
    );
    final reader = _DeviceJsonReader(response);
    return DeviceBindResultDto(
      device: _parseDevice(reader.requiredObject('device')),
    );
  }

  /// 把项圈绑定到指定宠物（同一接口也用于换绑到另一只宠物）。
  ///
  /// 路径参数是**设备 ID**（不是 license）：`device_id` 全程不变，服务端在同一事务里
  /// 软删旧的「设备-宠物」关系并创建新关系，设备上已生效的权益继续有效。
  /// 仅设备所有者可调用；目标宠物必须是当前账号自己管理的宠物。
  Future<CollarPetRebindDto> rebindCollarPet({
    required String deviceId,
    required String petId,
  }) async {
    final trimmedDeviceId = deviceId.trim();
    final trimmedPetId = petId.trim();
    if (trimmedDeviceId.isEmpty) {
      throw ArgumentError('deviceId is required.');
    }
    if (trimmedPetId.isEmpty) {
      throw ArgumentError('petId is required.');
    }
    final response = await _client.postJson(
      '$deviceItemsPathPrefix/${Uri.encodeComponent(trimmedDeviceId)}/'
      'pet_rebind',
      <String, Object?>{'petId': trimmedPetId},
    );
    final reader = _DeviceJsonReader(response);
    return CollarPetRebindDto(
      deviceId: reader.requiredString('deviceId'),
      petId: reader.requiredString('petId'),
      reboundAt: reader.requiredUnixDateTime('reboundAt'),
    );
  }

  Future<DeviceLeaveResultDto> leaveDevice({
    required String deviceId,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '$deviceItemsPathPrefix/${Uri.encodeComponent(deviceId)}/leave',
      const <String, Object?>{},
      cancellation: cancellation,
    );
    final reader = _DeviceJsonReader(response);
    return DeviceLeaveResultDto(
      deviceId: reader.requiredString('deviceId'),
      leftAt: reader.requiredUnixDateTime('leftAt'),
    );
  }

  /// 按 license 解绑设备（只允许管理员，幂等）。
  Future<DeviceUnbindResultDto> unbindDevice({required String license}) async {
    final response = await _client.postJson(
      unbindDevicePath,
      <String, Object?>{'license': license},
      // 与绑定同理：服务端要下发 DeviceUnbindNotify 并等设备回执，
      // 设备侧 MQTT 抖动时会超过默认 5 秒。
      timeout: const Duration(seconds: 20),
    );
    final reader = _DeviceJsonReader(response);
    return DeviceUnbindResultDto(
      deviceId: reader.requiredString('deviceId'),
      unboundAt: reader.requiredUnixDateTime('unboundAt'),
    );
  }

  /// 按 license 修改设备名称。
  ///
  /// [name] 提交前先去除首尾空白；去除后为空时直接抛 [ArgumentError]，
  /// 不发起请求（后端同样会以 `DEVICE_REQUEST_FIELD_INVALID` 拒绝）。
  Future<DeviceRenameResultDto> updateDeviceName({
    required String license,
    required String name,
    RequestCancellation? cancellation,
  }) async {
    final trimmedName = name.trim();
    if (license.trim().isEmpty || trimmedName.isEmpty) {
      throw ArgumentError('license and a non-empty trimmed name are required.');
    }
    final response = await _client.postJson(
      updateDeviceNamePath,
      <String, Object?>{'license': license, 'name': trimmedName},
      cancellation: cancellation,
    );
    final reader = _DeviceJsonReader(response);
    return DeviceRenameResultDto(
      license: reader.requiredString('license'),
      name: reader.requiredString('name'),
    );
  }

  /// 获取设备当前定位。
  ///
  /// 设备在线时后端会实时下发一次定位；设备离线时返回指定日期最后缓存位置。
  ///
  /// 这条调用会真的触发设备定位，耗时不取决于网络而取决于设备：
  /// 几米 A64 类设备收到立即定位指令后先回"受理"，再在数秒后上报定位点
  /// （现场实测 0.4~7.2 秒，没搜到卫星时要先等搜星超时才回落到基站/WiFi）。
  /// 服务端会等到这次触发写入的新定位点再返回（device_rpc 的 Location.RefreshTimeout，
  /// 默认 12 秒），因此这里必须放宽到默认 5 秒之上，否则设备稍慢就必然客户端超时。
  /// 注意两者要同步调整：服务端等待上限应小于这里。
  Future<DeviceLocationDto> getDeviceLocation({
    required String license,
    required String petId,
    required String date,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '$deviceItemsPathPrefix/${Uri.encodeComponent(license.trim())}/location',
      query: <String, String>{'petId': petId, 'date': date},
      cancellation: cancellation,
      timeout: const Duration(seconds: 15),
    );
    final reader = _DeviceJsonReader(response);
    return DeviceLocationDto(
      occurredAt: reader.optionalUnixDateTime('timestamp'),
      latitude: reader.requiredDouble('latitude'),
      longitude: reader.requiredDouble('longitude'),
    );
  }

  /// 对目标项圈设备触发一键报警。
  ///
  /// App 只发送设备 license；播放次数由后端固定，客户端不传播放次数。
  Future<DevicePlayAlarmResultDto> playAlarm({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(playAlarmPath, <String, Object?>{
      'license': license,
    }, cancellation: cancellation);
    final reader = _DeviceJsonReader(response);
    return DevicePlayAlarmResultDto(
      license: reader.requiredString('license'),
      operatedAt: reader.requiredUnixMillis('operatedAt'),
    );
  }

  Future<DeviceGeofencePageDto> listGeofences({
    required String deviceId,
    required int page,
    required int pageSize,
    RequestCancellation? cancellation,
  }) async {
    if (page < 1) {
      throw ArgumentError.value(page, 'page', 'Must be at least 1.');
    }
    if (pageSize < 1 || pageSize > 50) {
      throw ArgumentError.value(pageSize, 'pageSize', 'Must be from 1 to 50.');
    }
    final response = await _client.getJson(
      '$deviceItemsPathPrefix/${Uri.encodeComponent(deviceId)}/geofences',
      query: <String, String>{'page': '$page', 'pageSize': '$pageSize'},
      cancellation: cancellation,
    );
    final reader = _DeviceJsonReader(response);
    final total = reader.requiredInt64('total');
    final actualPage = reader.requiredInt('page');
    final actualPageSize = reader.requiredInt('pageSize');
    final rawGeofences = reader.requiredObjectList('geofences');
    final geofences = rawGeofences.map(_parseGeofence).toList(growable: false);
    if (total < 0 ||
        actualPage < 1 ||
        actualPageSize < 1 ||
        actualPageSize > 50 ||
        total < geofences.length) {
      throw const FormatException('Geofence pagination metadata is invalid.');
    }
    return DeviceGeofencePageDto(
      deviceId: reader.protoString('deviceId'),
      geofences: geofences,
      total: total,
      page: actualPage,
      pageSize: actualPageSize,
    );
  }

  Future<GeofenceDto> getGeofence({
    required String deviceId,
    required String geofenceId,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '$deviceItemsPathPrefix/${Uri.encodeComponent(deviceId)}/geofences/'
      '${Uri.encodeComponent(geofenceId)}',
      cancellation: cancellation,
    );
    final reader = _DeviceJsonReader(response);
    return _parseGeofence(reader.requiredObject('geofence'));
  }

  Future<GeofenceDto> saveGeofence({
    required GeofenceSaveInput input,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(saveGeofencePath, <String, Object?>{
      'geofence': <String, Object?>{
        if (input.geofenceId case final id? when id.isNotEmpty)
          'geofenceId': id,
        'deviceId': input.deviceId,
        'name': input.name,
        'enabled': input.enabled,
        'geometry': _geometryToJson(input.geometry),
      },
      'idempotencyKey': idempotencyKey,
    }, cancellation: cancellation);
    final reader = _DeviceJsonReader(response);
    return _parseGeofence(reader.requiredObject('geofence'));
  }

  Future<GeofenceToggleResultDto> setGeofenceEnabled({
    required String deviceId,
    required String geofenceId,
    required bool enabled,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '$deviceItemsPathPrefix/${Uri.encodeComponent(deviceId)}/geofences/'
      '${Uri.encodeComponent(geofenceId)}/enabled',
      <String, Object?>{'enabled': enabled, 'idempotencyKey': idempotencyKey},
      cancellation: cancellation,
    );
    final reader = _DeviceJsonReader(response);
    return GeofenceToggleResultDto(
      geofenceId: reader.requiredString('geofenceId'),
      enabled: reader.protoBool('enabled'),
      updatedAt: reader.requiredUnixDateTime('updatedAt'),
    );
  }

  Future<GeofenceDeleteResultDto> deleteGeofence({
    required String deviceId,
    required String geofenceId,
    String? idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '$deviceItemsPathPrefix/${Uri.encodeComponent(deviceId)}/geofences/'
      '${Uri.encodeComponent(geofenceId)}/delete',
      <String, Object?>{
        if (idempotencyKey case final key? when key.isNotEmpty)
          'idempotencyKey': key,
      },
      cancellation: cancellation,
    );
    final reader = _DeviceJsonReader(response);
    return GeofenceDeleteResultDto(
      geofenceId: reader.requiredString('geofenceId'),
      deletedAt: reader.requiredUnixDateTime('deletedAt'),
    );
  }

  Future<DeviceUnbindResultDto> unbindDeviceById({
    required String deviceId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '$deviceItemsPathPrefix/${Uri.encodeComponent(deviceId)}/unbind',
      <String, Object?>{'idempotencyKey': idempotencyKey},
      cancellation: cancellation,
    );
    final reader = _DeviceJsonReader(response);
    return DeviceUnbindResultDto(
      deviceId: reader.requiredString('deviceId'),
      unboundAt: reader.requiredUnixDateTime('unboundAt'),
    );
  }
}

/// 解析固件升级任务（下发响应与状态查询的 `task` 块共用）。
///
/// 下发响应可缺少 `progressPercent/errorMessage/updatedAt`（默认 0/空/空）；
/// 状态查询响应缺少 `deviceId`（默认空字符串）。`progressPercent` 允许 int64
/// 十进制字符串与 JSON number，范围为 0-100。
FirmwareUpgradeTaskDto _parseFirmwareTaskDto(Map<String, Object?> source) {
  final reader = _DeviceJsonReader(source);
  final rawProgress = reader.source['progressPercent'];
  final parsedProgress = switch (rawProgress) {
    null => 0,
    int value => value,
    String value => int.tryParse(value) ?? -1,
    _ => -1,
  };
  if (parsedProgress < 0 || parsedProgress > 100) {
    throw const FormatException(
      'progressPercent must be an integer from 0 to 100.',
    );
  }
  return FirmwareUpgradeTaskDto(
    taskId: reader.requiredString('taskId'),
    license: reader.requiredString('license'),
    version: reader.requiredString('version'),
    status: reader.requiredString('status'),
    dispatchedAt: reader.requiredUnixDateTime('dispatchedAt'),
    deviceId: reader.protoString('deviceId'),
    progressPercent: parsedProgress,
    errorMessage: reader.protoString('errorMessage'),
    updatedAt: reader.optionalUnixDateTime('updatedAt'),
  );
}

DeviceSummaryDto _parseDevice(Map<String, Object?> source) {
  final reader = _DeviceJsonReader(source);
  final serverTypeCode = reader.requiredString('deviceType');
  final batteryPercent = reader.optionalInt('batteryPercent');
  if (batteryPercent != null && (batteryPercent < 0 || batteryPercent > 100)) {
    throw const FormatException('batteryPercent must be from 0 to 100.');
  }
  return DeviceSummaryDto(
    deviceId: reader.requiredString('deviceId'),
    deviceType: serverTypeCode,
    name:
        reader.optionalNonEmptyString('name') ??
        _fallbackDeviceName(serverTypeCode),
    onlineStatus: reader.requiredString('onlineStatus'),
    modelCode: reader.protoString('modelCode'),
    firmwareVersion: reader.protoString('firmwareVersion'),
    license: reader.optionalNonEmptyString('license'),
    petId: reader.optionalNonEmptyString('petId'),
    companyId: reader.optionalNonEmptyString('companyId'),
    productId: reader.optionalNonEmptyString('productId'),
    batteryPercent: batteryPercent,
    lastSeenAt: reader.optionalUnixDateTime('lastSeenAt'),
    lastSyncedAt: reader.optionalUnixDateTime('lastSyncedAt'),
    createdAt: reader.requiredUnixDateTime('createdAt'),
    isOwner: reader.protoBool('isOwner'),
    sharedByDisplayName: reader.optionalNonEmptyString('sharedByDisplayName'),
    camId: _optionalCamId(reader),
    iccid: reader.optionalNonEmptyString('iccid'),
    cameraAbility: _optionalCameraAbility(reader),
  );
}

/// 解析设备列表中的摄像头能力字段（proto int32 0/1 或布尔值）。
///
/// 同时兼容 `camera_ability`（snake_case）与 `cameraAbility`（camelCase，
/// 与设备列表其余 JSON 字段命名一致）；后端未下发时返回 null，
/// 由 [DeviceSummary.hasCamera] 按设备类型回退。
bool? _optionalCameraAbility(_DeviceJsonReader reader) {
  final raw = reader.source['camera_ability'] ?? reader.source['cameraAbility'];
  if (raw == null || raw == '') return null;
  if (raw is bool) return raw;
  if (raw is int) return raw != 0;
  if (raw is String) {
    final parsed = int.tryParse(raw);
    if (parsed != null) return parsed != 0;
  }
  throw const FormatException(
    'camera_ability must be a boolean or 0/1 integer.',
  );
}

GeofenceDto _parseGeofence(Map<String, Object?> source) {
  final reader = _DeviceJsonReader(source);
  return GeofenceDto(
    geofenceId: reader.requiredString('geofenceId'),
    deviceId: reader.requiredString('deviceId'),
    petId: reader.protoString('petId'),
    name: reader.requiredString('name'),
    enabled: reader.protoBool('enabled'),
    geometry: _parseGeofenceGeometry(reader.requiredObject('geometry')),
    createdAt: reader.requiredUnixDateTime('createdAt'),
    updatedAt: reader.requiredUnixDateTime('updatedAt'),
  );
}

GeofenceGeometry _parseGeofenceGeometry(Map<String, Object?> source) {
  final reader = _DeviceJsonReader(source);
  final type = switch (reader.requiredString('type')) {
    'GEOFENCE_TYPE_CIRCLE' => GeofenceGeometryType.circle,
    'GEOFENCE_TYPE_POLYGON' => GeofenceGeometryType.polygon,
    _ => GeofenceGeometryType.unknown,
  };
  final radiusMeters = reader.optionalInt('radiusMeters') ?? 0;
  final rawPoints = reader.optionalObjectList('points');
  final points = rawPoints.map(_parseGeoPoint).toList(growable: false);
  final rawCenter = reader.optionalObject('center');
  final center = rawCenter == null
      ? _fallbackGeofenceCenter(type, points)
      : _parseGeoPoint(rawCenter);
  return GeofenceGeometry(
    type: type,
    center: center,
    radiusMeters: radiusMeters,
    points: points,
  );
}

GeoPoint _fallbackGeofenceCenter(
  GeofenceGeometryType type,
  List<GeoPoint> points,
) {
  if (type == GeofenceGeometryType.circle) {
    throw const FormatException('circle geometry center is required.');
  }
  if (points.isEmpty) {
    return const GeoPoint(latitude: 0, longitude: 0);
  }
  final latitude =
      points.map((point) => point.latitude).reduce((a, b) => a + b) /
      points.length;
  final longitude =
      points.map((point) => point.longitude).reduce((a, b) => a + b) /
      points.length;
  return GeoPoint(latitude: latitude, longitude: longitude);
}

GeoPoint _parseGeoPoint(Map<String, Object?> source) {
  final reader = _DeviceJsonReader(source);
  return GeoPoint(
    latitude: reader.requiredDouble('latitude'),
    longitude: reader.requiredDouble('longitude'),
  );
}

Map<String, Object?> _geometryToJson(GeofenceGeometry geometry) {
  final type = switch (geometry.type) {
    GeofenceGeometryType.circle => 'GEOFENCE_TYPE_CIRCLE',
    GeofenceGeometryType.polygon => 'GEOFENCE_TYPE_POLYGON',
    GeofenceGeometryType.unknown => 'GEOFENCE_TYPE_POLYGON',
  };
  final points = geometry.points
      .map(
        (point) => <String, Object?>{
          'latitude': point.latitude,
          'longitude': point.longitude,
        },
      )
      .toList(growable: false);
  if (geometry.type == GeofenceGeometryType.circle) {
    return <String, Object?>{
      'type': type,
      'center': <String, Object?>{
        'latitude': geometry.center.latitude,
        'longitude': geometry.center.longitude,
      },
      'radiusMeters': geometry.radiusMeters,
      'points': points,
    };
  }
  return <String, Object?>{'type': type, 'points': points};
}

int? _optionalCamId(_DeviceJsonReader reader) {
  final raw = reader.source['camId'];
  if (raw == null || raw == '') return null;
  if (raw is int) return raw;
  if (raw is String) {
    final parsed = int.tryParse(raw);
    if (parsed != null) return parsed;
  }
  throw const FormatException('camId must be an integer or int64 string.');
}

DeviceType _deviceType(String value) => switch (value) {
  'DEVICE_TYPE_FEEDER' => DeviceType.feeder,
  'DEVICE_TYPE_LITTER_BOX' => DeviceType.litterBox,
  'DEVICE_TYPE_COLLAR' => DeviceType.collar,
  'DEVICE_TYPE_WATER_FOUNTAIN' => DeviceType.waterFountain,
  'DEVICE_TYPE_CAMERA' => DeviceType.camera,
  _ => DeviceType.unknown,
};

String _fallbackDeviceName(String serverTypeCode) =>
    switch (_deviceType(serverTypeCode)) {
      DeviceType.feeder => '共享喂食器',
      DeviceType.litterBox => '共享猫砂盆',
      DeviceType.collar => '共享项圈',
      DeviceType.waterFountain => '共享饮水机',
      DeviceType.camera => '共享摄像机',
      DeviceType.unknown => '共享设备',
    };

DeviceOnlineStatus _onlineStatus(String value) => switch (value) {
  'DEVICE_ONLINE_STATUS_ONLINE' => DeviceOnlineStatus.online,
  'DEVICE_ONLINE_STATUS_OFFLINE' => DeviceOnlineStatus.offline,
  'DEVICE_ONLINE_STATUS_SLEEP' => DeviceOnlineStatus.sleep,
  _ => DeviceOnlineStatus.unknown,
};

final class _DeviceJsonReader {
  const _DeviceJsonReader(this.source);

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

  String? optionalNonEmptyString(String key) {
    final value = source[key];
    if (value == null || value == '') return null;
    if (value is! String) throw FormatException('$key must be a string.');
    return value;
  }

  bool protoBool(String key) {
    final value = source[key];
    if (value == null) return false;
    if (value is! bool) throw FormatException('$key must be a boolean.');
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

  int? optionalInt(String key) {
    final value = source[key];
    if (value == null) return null;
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

  double requiredDouble(String key) {
    final value = source[key];
    if (value is num) return value.toDouble();
    if (value is String) {
      final parsed = double.tryParse(value);
      if (parsed != null) return parsed;
    }
    throw FormatException('$key must be a number.');
  }

  double? optionalDouble(String key) {
    final value = source[key];
    if (value == null || value == '') return null;
    if (value is num) return value.toDouble();
    if (value is String) {
      final parsed = double.tryParse(value);
      if (parsed != null) return parsed;
    }
    throw FormatException('$key must be a number.');
  }

  DateTime requiredUnixDateTime(String key) {
    final value = optionalUnixDateTime(key);
    if (value == null) throw FormatException('$key is required.');
    return value;
  }

  DateTime? optionalUnixDateTime(String key) {
    final value = source[key];
    if (value == null || value == '' || value == '0') return null;
    if (value is! String) {
      throw FormatException('$key must be a Unix milliseconds string.');
    }
    final milliseconds = int.tryParse(value);
    if (milliseconds == null || milliseconds < 0) {
      throw FormatException('$key must be a Unix milliseconds string.');
    }
    return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
  }

  /// 兼容 protobuf int64 字符串与 JSON number 两种时间戳表示。
  int requiredUnixMillis(String key) {
    final value = source[key];
    if (value is int) return value;
    if (value is String) {
      final parsed = int.tryParse(value);
      if (parsed != null && parsed >= 0) return parsed;
    }
    throw FormatException('$key must be a Unix milliseconds number or string.');
  }

  /// 兼容 protobuf int64 字符串与 JSON number 的毫秒时间戳，并转换为 UTC 时间。
  DateTime requiredUnixMillisDateTime(String key) =>
      DateTime.fromMillisecondsSinceEpoch(requiredUnixMillis(key), isUtc: true);

  List<Map<String, Object?>> requiredObjectList(String key) {
    final value = source[key];
    if (value is! List) throw FormatException('$key must be an array.');
    return value
        .map((item) {
          if (item is! Map) throw FormatException('$key must contain objects.');
          final result = <String, Object?>{};
          for (final entry in item.entries) {
            if (entry.key is! String) {
              throw FormatException('$key has a non-string key.');
            }
            result[entry.key! as String] = entry.value;
          }
          return result;
        })
        .toList(growable: false);
  }

  /// 可选对象数组：字段缺失或为 `null` 时返回空列表，其余校验与
  /// [requiredObjectList] 一致。
  List<Map<String, Object?>> optionalObjectList(String key) {
    final value = source[key];
    if (value == null) return const [];
    return requiredObjectList(key);
  }

  Map<String, Object?> requiredObject(String key) {
    final value = source[key];
    if (value is! Map) throw FormatException('$key must be an object.');
    final result = <String, Object?>{};
    for (final entry in value.entries) {
      if (entry.key is! String) {
        throw FormatException('$key has a non-string key.');
      }
      result[entry.key! as String] = entry.value;
    }
    return result;
  }

  Map<String, Object?>? optionalObject(String key) {
    final value = source[key];
    if (value == null) return null;
    if (value is! Map) throw FormatException('$key must be an object.');
    final result = <String, Object?>{};
    for (final entry in value.entries) {
      if (entry.key is! String) {
        throw FormatException('$key has a non-string key.');
      }
      result[entry.key! as String] = entry.value;
    }
    return result;
  }
}

/// protobuf int64 时间戳解析：契约里是十进制字符串（Unix 毫秒），
/// 这里显式做字符串 → int 转换，绝不按 JSON number 语义处理；
/// 同时兼容网关把 int64 直接序列化成 number 的情况。
int _parseUnixMillisString(String key, Object? raw) {
  final parsed = switch (raw) {
    String value => int.tryParse(value),
    int value => value,
    _ => null,
  };
  if (parsed == null || parsed < 0) {
    throw FormatException('$key must be a Unix milliseconds string.');
  }
  return parsed;
}
