enum DeviceType { feeder, litterBox, collar, waterFountain, camera, unknown }

enum DeviceOnlineStatus { online, offline, sleep, unknown }

/// 物理设备与当前账号的绑定关系，供扫码绑定前预检和绑定码轮询使用。
enum DeviceBindingStatus {
  unbound,
  boundByMe,
  boundByOther,
  deviceNotRegistered,
  unspecified,
  unknown,
}

/// license 绑定预检结果：绑定关系 + 物理设备类型（用于项圈等需要宠物绑定的设备）。
final class DeviceLicenseStatus {
  const DeviceLicenseStatus({
    required this.bindingStatus,
    required this.deviceType,
    this.license = '',
  });

  final DeviceBindingStatus bindingStatus;
  final DeviceType deviceType;

  /// 服务端按 MAC 反查出的设备真实 license；license 口径预检与设备未注册时为空。
  final String license;
}

/// 固件升级检查结果（`GET /furball_home/devices/firmware/check`）。
///
/// 无需升级时服务端只返回 `needsUpgrade=false`，不带 `firmware`；
/// 客户端必须先判断 [needsUpgrade]，不能根据 [firmware] 是否存在判断。
final class FirmwareUpgradeCheck {
  const FirmwareUpgradeCheck({required this.needsUpgrade, this.firmware});

  final bool needsUpgrade;

  /// 最新固件包；仅需要升级时非空。
  final FirmwarePackage? firmware;
}

/// 固件包信息：版本展示值、字节大小、文件 MD5 与 COS 对象键。
///
/// [objectKey] 是纯定位标识：禁止展示、禁止拼 URL、禁止当下载地址使用，
/// 客户端只在「开始升级」时原样回传。
final class FirmwarePackage {
  const FirmwarePackage({
    required this.version,
    required this.sizeBytes,
    required this.md5,
    required this.objectKey,
  });

  final String version;

  /// 固件包大小（字节），客户端负责格式化为「1.0 MB」等展示文案。
  final int sizeBytes;

  /// 固件包文件 MD5，小写 32 位十六进制，由设备端校验，App 只透传。
  final String md5;

  /// COS 对象键，App 不下载固件，只保存并在升级请求中原样回传。
  final String objectKey;
}

/// 固件升级任务（下发结果与状态轮询共用）。
///
/// 服务端 5 分钟预算内只会返回 1 DISPATCHED / 2 DOWNLOADING / 3 INSTALLING；
/// 设备报成功是 4 SUCCEEDED，设备报失败是 5 FAILED。超时放弃的 6 ABANDONED
/// 在状态接口里同样映射成 `DEVICE_OTA_STATUS_FAILED`，只能通过
/// `error_message` 的 `abandoned:` 前缀识别。
final class FirmwareUpgradeTask {
  const FirmwareUpgradeTask({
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

  /// 后端生成的升级任务唯一标识（字符串，客户端不自造）。
  final String taskId;

  /// 下发响应返回的用户设备 ID；状态查询响应不包含时为默认空字符串。
  final String deviceId;

  final String license;
  final String version;

  /// `DEVICE_OTA_STATUS_*` 枚举名，客户端按名称渲染，禁止写死数值。
  final String status;

  /// 任务受理时间（Unix 毫秒）。
  final DateTime dispatchedAt;

  /// 0-100 整数进度。0 表示设备还没回报进度，App 应展示不确定进度，
  /// 不要画一条假的 0% 进度条；2/3 阶段即使 100 也仍算进行中。
  final int progressPercent;

  /// 失败原因；非失败态为空字符串。
  final String errorMessage;

  /// 最近一次设备上报时间（Unix 毫秒）；轮询判断新进度使用，不据此判失败。
  final DateTime? updatedAt;

  bool get dispatched => status == 'DEVICE_OTA_STATUS_DISPATCHED';

  bool get succeeded => status == 'DEVICE_OTA_STATUS_SUCCEEDED';

  bool get failed => status == 'DEVICE_OTA_STATUS_FAILED';

  /// 服务端仍在处理任务：1 DISPATCHED / 2 DOWNLOADING / 3 INSTALLING。
  ///
  /// 这三种状态下 App 必须停留在进度页，不得调用检查更新接口、也不得再次下发。
  bool get inProgress =>
      dispatched ||
      status == 'DEVICE_OTA_STATUS_DOWNLOADING' ||
      status == 'DEVICE_OTA_STATUS_INSTALLING';

  /// 4/5/6 都是终态；6 ABANDONED 在状态接口里同样映射成 FAILED。
  bool get isTerminal => succeeded || failed;
}

/// 固件升级状态查询结果（`GET /furball_home/devices/firmware/upgrade/status`）。
///
/// 设备从未发起过升级时服务端返回空对象，[task] 为 `null`。
final class FirmwareUpgradeStatus {
  const FirmwareUpgradeStatus({this.task});

  final FirmwareUpgradeTask? task;
}

final class DeviceBindCode {
  const DeviceBindCode({required this.value, required this.expiresAt});

  /// 8 位大写字母数字二维码绑定码（不含 0/O/1/I）。
  final String value;

  /// 绑定码过期时刻，Unix 毫秒（UTC）。
  final DateTime expiresAt;
}

/// 绑定码轮询返回的实时状态：在线状态 + 当前账号的绑定关系。
final class DeviceBindCodeStatus {
  const DeviceBindCodeStatus({
    required this.onlineStatus,
    required this.bindingStatus,
    this.license = '',
  });

  final DeviceOnlineStatus onlineStatus;
  final DeviceBindingStatus bindingStatus;

  /// 服务端按绑定码解析出的设备 license（绑定码未上报 / 未分配时为空串）。
  ///
  /// 手机扫码添加（4G）链路靠它拿到设备的真实 license 才能继续命名与绑定，
  /// 老版本服务端不带该字段时按空串处理，链路退回原有兜底。
  final String license;
}

final class DeviceUnbindResult {
  const DeviceUnbindResult({required this.deviceId, required this.unboundAt});

  final String deviceId;

  /// 解绑完成时刻（UTC）。
  final DateTime unboundAt;
}

/// 建立账号-设备绑定关系的结果：设备投影。
final class DeviceBindResult {
  const DeviceBindResult({required this.device});

  final DeviceSummary device;
}

/// 项圈绑定宠物 / 换绑宠物的结果。
///
/// 对应 `POST /furball_home/devices/items/{deviceId}/pet_rebind`：`device_id` 不变，
/// 只改「设备-宠物」关系，因此设备上的生效权益继续有效、不需要重新激活。
final class CollarPetRebindResult {
  const CollarPetRebindResult({
    required this.deviceId,
    required this.petId,
    required this.reboundAt,
  });

  final String deviceId;
  final String petId;

  /// 绑定完成时刻（UTC）。
  final DateTime reboundAt;
}

/// 添加设备流程的返回结果（`DeviceAddFlowPage` 退出时 pop 出的值）。
///
/// [added] 与改动前的 `pop(true)` 同义：流程确实建立了绑定关系（幂等复用也算），
/// 调用方据此刷新设备列表。
///
final class DeviceAddFlowResult {
  const DeviceAddFlowResult({this.added = false});

  /// 本次流程是否真的建立了绑定关系。
  final bool added;
}

final class DeviceSummary {
  DeviceSummary({
    required this.deviceId,
    required this.type,
    required this.serverTypeCode,
    required this.name,
    required this.onlineStatus,
    required this.serverOnlineStatusCode,
    required this.modelCode,
    required this.firmwareVersion,
    required this.lastSeenAt,
    required this.lastSyncedAt,
    required this.createdAt,
    required this.isOwner,
    this.license,
    this.petId,
    this.companyId,
    this.productId,
    this.batteryPercent,
    this.sharedByDisplayName,
    this.camId,
    this.iccid,
    this.cameraAbility,
  });

  final String deviceId;
  final DeviceType type;
  final String serverTypeCode;
  final String name;
  final DeviceOnlineStatus onlineStatus;
  final String serverOnlineStatusCode;
  final String modelCode;
  final String firmwareVersion;
  final int? batteryPercent;
  final DateTime? lastSeenAt;
  final DateTime? lastSyncedAt;
  final DateTime createdAt;
  final bool isOwner;
  final String? sharedByDisplayName;

  /// 设备厂商（xiaohe_paas）侧凭据，用于拉起 WebRTC 实时流；
  /// 后端设备数据未提供时为空，播放请求回退到编译期常量。
  final String? companyId;
  final String? productId;
  final String? license;
  final String? petId;
  final int? camId;

  /// SIM 卡 ICCID（流量卡号），仅设备所有者返回；后端未下发时为空。
  final String? iccid;

  /// 是否具备摄像头能力（device 表 `camera_ability=1`）。
  ///
  /// 云回看等权益仅可绑定到该字段为 `true` 的设备；后端未下发该字段时为空，
  /// 此时按设备类型回退判断（`DeviceType.camera` 视为具备摄像头）。
  final bool? cameraAbility;

  /// 是否具备摄像头：优先取服务端 `camera_ability`，未下发时按设备类型回退。
  bool get hasCamera => cameraAbility ?? type == DeviceType.camera;

  /// 设置页「产品型号」的展示值：**优先 `productId`**，其次 `modelCode`，
  /// 两者都为空时才用调用方的兜底文案。
  ///
  /// 2026-12-02 用户口径（逐字）：「所有设备的产品型号，都要用这个字段 productId 进行展示」。
  /// 真机 `GET /furball_home/devices` 实测 `modelCode` 为空串、`productId` 有值
  /// （如 `PV3Pe9jBuCEPnEYs`），此前页面显示的是客户端兜底常量。
  String productModelOr(String fallback) {
    final product = productId?.trim() ?? '';
    if (product.isNotEmpty) return product;
    final model = modelCode.trim();
    return model.isEmpty ? fallback : model;
  }

  /// 生成仅替换 `name` / `firmwareVersion` / `petId` 的副本，用于本地改名、固件升级
  /// 与项圈绑定宠物后回写共享设备列表。
  DeviceSummary copyWith({
    String? name,
    String? firmwareVersion,
    String? petId,
  }) {
    return DeviceSummary(
      deviceId: deviceId,
      type: type,
      serverTypeCode: serverTypeCode,
      name: name ?? this.name,
      onlineStatus: onlineStatus,
      serverOnlineStatusCode: serverOnlineStatusCode,
      modelCode: modelCode,
      firmwareVersion: firmwareVersion ?? this.firmwareVersion,
      lastSeenAt: lastSeenAt,
      lastSyncedAt: lastSyncedAt,
      createdAt: createdAt,
      isOwner: isOwner,
      license: license,
      petId: petId ?? this.petId,
      companyId: companyId,
      productId: productId,
      batteryPercent: batteryPercent,
      sharedByDisplayName: sharedByDisplayName,
      camId: camId,
      iccid: iccid,
      cameraAbility: cameraAbility,
    );
  }
}

/// 设备实时定位结果。
///
/// 对应 `GET /furball_home/devices/items/:license/location` 的成功响应；
/// 服务端已统一把设备上报的 WGS-84 转换为高德 GCJ-02 后下发。
final class DeviceLocation {
  const DeviceLocation({
    required this.latitude,
    required this.longitude,
    this.occurredAt,
  });

  final double latitude;
  final double longitude;

  /// 定位时间；服务端返回 `"0"` 时表示设备未上报有效时间。
  final DateTime? occurredAt;
}

/// 设备最后一次上报的 GPS 定位（来源：TDengine `device_gps_points`）。
/// 对外契约已统一为高德 GCJ-02；TDengine 内仍保存设备原始 WGS-84。
final class DeviceLastReport {
  const DeviceLastReport({
    required this.license,
    required this.latitude,
    required this.longitude,
    this.reportedAt,
    this.ingestedAt,
  });

  final String license;
  final double latitude;
  final double longitude;

  /// 设备采集该定位的时刻（设备时钟）。
  final DateTime? reportedAt;

  /// 服务端把该定位点写入时序库的时刻（服务端时钟）。
  ///
  /// 判断"是不是本次触发产生的新位置"必须用它：`reportedAt` 来自设备时钟，
  /// 设备未校时时会误判；`ingestedAt` 与触发接口返回的 `triggeredAt` 同一条时间轴。
  final DateTime? ingestedAt;
}

/// 触发一次实时定位的结果。
///
/// 只代表"指令已下发给设备并被受理"，**不代表已经定到位置**：设备随后才上报定位，
/// 客户端要用 `ingestedAt > triggeredAt` 轮询 [DeviceLastReport] 直到拿到新位置。
final class DeviceLocationTrigger {
  const DeviceLocationTrigger({
    required this.triggeredAt,
    required this.accepted,
  });

  /// 服务端下发（或窗口内复用）本次触发的时刻。
  final DateTime triggeredAt;

  /// 设备是否已受理本次定位指令。
  final bool accepted;
}

/// 项圈一键报警命令结果。
///
/// 对应 `POST /furball_home/devices/play_alarm` 的成功响应。
final class DevicePlayAlarmResult {
  const DevicePlayAlarmResult({
    required this.license,
    required this.operatedAtMilliseconds,
  });

  final String license;

  /// 后端受理报警指令的 Unix 毫秒时间戳（int64）。
  final int operatedAtMilliseconds;

  DateTime get operatedAt =>
      DateTime.fromMillisecondsSinceEpoch(operatedAtMilliseconds, isUtc: true);
}

/// 设备改名结果。
///
/// 对应 `device_rpc.Device_rpc/UpdateDeviceName` 的成功响应；`name` 是后端
/// 去除首尾空白后的最终设备名称，页面展示以该值为准。
final class DeviceRenameResult {
  const DeviceRenameResult({required this.license, required this.name});

  /// 本次修改的设备物理标识。
  final String license;

  /// 修改后的设备名称（后端已 TrimSpace）。
  final String name;
}

final class DeviceListSnapshot {
  DeviceListSnapshot({
    required List<DeviceSummary> devices,
    required this.total,
  }) : devices = List<DeviceSummary>.unmodifiable(devices);

  final List<DeviceSummary> devices;
  final int total;
}

final class DeviceLeaveResult {
  const DeviceLeaveResult({required this.deviceId, required this.leftAt});

  final String deviceId;
  final DateTime leftAt;
}

enum GeofenceGeometryType { circle, polygon, unknown }

final class GeoPoint {
  const GeoPoint({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

final class GeofenceGeometry {
  const GeofenceGeometry({
    required this.type,
    required this.center,
    this.radiusMeters = 0,
    this.points = const [],
  });

  const GeofenceGeometry.circle({
    required this.center,
    required this.radiusMeters,
  }) : type = GeofenceGeometryType.circle,
       points = const [];

  const GeofenceGeometry.polygon({required this.center, required this.points})
    : type = GeofenceGeometryType.polygon,
      radiusMeters = 0;

  final GeofenceGeometryType type;
  final GeoPoint center;
  final int radiusMeters;
  final List<GeoPoint> points;
}

final class Geofence {
  const Geofence({
    required this.geofenceId,
    required this.deviceId,
    this.petId = '',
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
}

final class GeofenceSaveInput {
  const GeofenceSaveInput({
    this.geofenceId,
    required this.deviceId,
    required this.name,
    required this.enabled,
    required this.geometry,
  });

  final String? geofenceId;
  final String deviceId;
  final String name;
  final bool enabled;
  final GeofenceGeometry geometry;
}

final class GeofenceToggleResult {
  const GeofenceToggleResult({
    required this.geofenceId,
    required this.enabled,
    required this.updatedAt,
  });

  final String geofenceId;
  final bool enabled;
  final DateTime updatedAt;
}

final class GeofenceDeleteResult {
  const GeofenceDeleteResult({
    required this.geofenceId,
    required this.deletedAt,
  });

  final String geofenceId;
  final DateTime deletedAt;
}

/// 喂食器粮仓余量（设备真实上报值）。
///
/// 数据链路：device-shadow → Kafka `prod.mqtt.v1.device.info` → event_rpc →
/// TDengine `device_telemetry`（`func_name='FeedStorage'`）。
/// 只在设备上报时更新，不是实时值；下拉刷新/进入页面重新拉取即可。
///
/// 接口不返回粮仓总容量与百分比：设备列表卡片按产品口径把
/// [nominalCapacityGrams] 当作满仓基准折算展示用百分比（与饮水机
/// [WaterLevel.nominalCapacityMilliliters] 同一口径），该折算只用于展示，
/// 不代表设备真实容量，也不参与出粮、缺粮告警或喂食量推算；
/// 同屏展示真实克数，让百分比有据可查。
final class FeederStorage {
  const FeederStorage({
    required this.license,
    required this.hasData,
    required this.remainingWeight,
    required this.reportedAtMilliseconds,
  });

  /// 设备从未上报过粮仓数据（接口 `hasData=false`）。
  const FeederStorage.missing(this.license)
    : hasData = false,
      remainingWeight = 0,
      reportedAtMilliseconds = 0;

  /// 回显的设备物理标识。
  final String license;

  /// 是否已有粮仓余量上报；为 false 时其余字段无意义，UI 展示「暂无数据」。
  final bool hasData;

  /// 粮仓剩余饲料重量，单位克（g）；`hasData=false` 时为 0。
  final double remainingWeight;

  /// 设备上报时刻的 Unix 毫秒时间戳（int64 十进制字符串显式转 int 得到）；
  /// `hasData=false` 时为 0。
  final int reportedAtMilliseconds;

  /// 数据新鲜度阈值：距上报时刻超过该时长即提示「数据为最近一次同步」。
  static const staleAfter = Duration(hours: 6);

  /// 粮仓标称容量（g）：产品口径把 2000 g 视为满仓（100%）。
  ///
  /// 接口不返回粮仓总容量，本值只作为客户端把 [remainingWeight] 折算成
  /// 展示用百分比/进度弧的基准；超过该值按 100% 截断，不做任何控制判断。
  static const nominalCapacityGrams = 2000;

  /// 按标称容量折算的余粮百分比（0–100 整数，向下取整）：
  /// 1200 g → 60%，2000 g → 100%，超出标称容量仍按 100% 截断。
  ///
  /// `hasData=false`（设备从未上报）时为 null，UI 展示占位符而不是 0%。
  int? get remainingPercent {
    if (!hasData) return null;
    return ((remainingWeight * 100) ~/ nominalCapacityGrams).clamp(0, 100);
  }

  /// 进度弧用的 0–1 比值：与 [remainingPercent] 同源，保证弧长与百分比数字一致。
  double? get remainingProgress {
    final percent = remainingPercent;
    return percent == null ? null : percent / 100;
  }

  /// 上报时刻（UTC）；无有效上报时间时为 null。
  DateTime? get reportedAt => reportedAtMilliseconds > 0
      ? DateTime.fromMillisecondsSinceEpoch(reportedAtMilliseconds, isUtc: true)
      : null;

  /// 在 [now] 时刻是否已过 [staleAfter]（无上报时间时按「非最新」处理）。
  bool isStaleAt(DateTime now) {
    final reported = reportedAt;
    if (reported == null) return true;
    return now.toUtc().difference(reported) >= staleAfter;
  }
}

/// 饮水机水位（设备真实上报值）。
///
/// 数据链路：device-shadow → Kafka `prod.mqtt.v1.device.info` → event_rpc →
/// TDengine `device_telemetry`（`func_name='WaterLevel'`）。
/// 只在设备上报时更新，不是实时值；下拉刷新/进入页面重新拉取即可。
///
/// 接口不返回水箱总容量与百分比：卡片按产品口径把 [nominalCapacityMilliliters]
/// 当作满箱基准折算展示用百分比（2026-09-10 需求），该折算只用于展示，
/// 不代表设备真实容量，也不参与控制、告警或饮水量推算；同时展示真实毫升数，
/// 让百分比有据可查。不得用两次水位差值自行推算饮水量（走后端 `pet_care_metrics`）。
///
/// `waterTemp` 与 `quality` 是设备协议可选字段，设备不上报时后端按 0 返回，
/// 这种 0 不能当成「0 ℃ / 0 %」展示。
final class WaterLevel {
  const WaterLevel({
    required this.license,
    required this.hasData,
    required this.volumeMilliliters,
    required this.waterTemperatureCelsius,
    required this.qualityPercent,
    required this.reportedAtMilliseconds,
  });

  /// 设备从未上报过水位信息（接口 `hasData=false`）。
  const WaterLevel.missing(this.license)
    : hasData = false,
      volumeMilliliters = 0,
      waterTemperatureCelsius = 0,
      qualityPercent = 0,
      reportedAtMilliseconds = 0;

  /// 回显的设备物理标识。
  final String license;

  /// 是否已有水位上报；为 false 时其余字段无意义，UI 展示「暂无数据」。
  final bool hasData;

  /// 水箱剩余水量，单位毫升（ml）；`hasData=false` 时为 0。
  final int volumeMilliliters;

  /// 水温，单位摄氏度（℃）；设备未上报（0）时按「暂不支持」展示。
  final int waterTemperatureCelsius;

  /// 水质百分比（0–100）；设备未上报（0）时按「暂不支持」展示。
  final int qualityPercent;

  /// 设备上报时刻的 Unix 毫秒时间戳（int64 十进制字符串显式转 int 得到）；
  /// `hasData=false` 时为 0。
  final int reportedAtMilliseconds;

  /// 数据新鲜度阈值：距上报时刻超过该时长即提示「数据为最近一次同步」。
  static const staleAfter = Duration(hours: 6);

  /// 水箱标称容量（ml）：产品口径把 1500 ml 视为满箱（100%）。
  ///
  /// 接口不返回水箱总容量，本值只作为客户端把 [volumeMilliliters] 折算成
  /// 展示用百分比/进度弧的基准；超过该值按 100% 截断，不做任何控制判断。
  static const nominalCapacityMilliliters = 1500;

  /// 按标称容量折算的水位百分比（0–100 整数，向下取整）：
  /// 800 ml → 53%，1500 ml → 100%，超出标称容量仍按 100% 截断。
  ///
  /// `hasData=false`（设备从未上报）时为 null，UI 展示占位符而不是 0%。
  int? get volumePercent {
    if (!hasData) return null;
    return ((volumeMilliliters * 100) ~/ nominalCapacityMilliliters).clamp(
      0,
      100,
    );
  }

  /// 进度弧用的 0–1 比值：与 [volumePercent] 同源，保证弧长与百分比数字一致。
  double? get volumeProgress {
    final percent = volumePercent;
    return percent == null ? null : percent / 100;
  }

  /// 上报时刻（UTC）；无有效上报时间时为 null。
  DateTime? get reportedAt => reportedAtMilliseconds > 0
      ? DateTime.fromMillisecondsSinceEpoch(reportedAtMilliseconds, isUtc: true)
      : null;

  /// 设备是否上报了水温：0 表示协议里该可选字段缺省。
  bool get hasWaterTemperature => hasData && waterTemperatureCelsius > 0;

  /// 设备是否上报了水质：0 表示协议里该可选字段缺省。
  bool get hasQuality => hasData && qualityPercent > 0;

  /// 在 [now] 时刻是否已过 [staleAfter]（无上报时间时按「非最新」处理）。
  bool isStaleAt(DateTime now) {
    final reported = reportedAt;
    if (reported == null) return true;
    return now.toUtc().difference(reported) >= staleAfter;
  }
}
