import 'package:coordtransform_dart/coordtransform_dart.dart';

import '../activity/activity_location_service.dart';
import 'device_models.dart';
import 'device_repository.dart';

/// 地图初始定位的来源。
enum DeviceMapPositionSource { deviceLastReport, phone }

/// 地图界面初始定位的统一结果。
///
/// 坐标一律为高德 **GCJ-02**：设备上报点服务端已按 GCJ-02 下发；手机定位是
/// 系统 WGS-84，在 [DeviceMapPositionResolver] 里统一转换后再落到这里，
/// 否则地图中心会和手机定位圆点（同样转成 GCJ-02）差出几百米。
final class DeviceMapPosition {
  const DeviceMapPosition({
    required this.latitude,
    required this.longitude,
    required this.source,
    this.reportedAt,
  });

  final double latitude;
  final double longitude;
  final DeviceMapPositionSource source;

  /// 设备最后一次上报定位的采集时间；来源为手机定位时为 `null`。
  final DateTime? reportedAt;

  bool get isValid => latitude.abs() <= 90 && longitude.abs() <= 180;
}

/// 所有地图界面统一的「初始定位」解析逻辑：
///
/// 1. 优先调用 `GET /furball_home/devices/last_report/license/:license`
///    获取设备最后一次上报的 GPS 定位（设备离线时也有缓存位置）；
/// 2. 无上报数据或接口报错时，降级为当前手机定位；
/// 3. 手机定位也不可用时返回 `null`，由调用方保持默认地图位置。
///
/// 设备从未上报定位时后端返回 HTTP 200 + `report: null`，属于正常空结果，
/// 不当作错误处理，直接走手机定位降级。
class DeviceMapPositionResolver {
  const DeviceMapPositionResolver({
    required this._deviceRepository,
    this.locationService = const ActivityLocationService(),
  });

  final DeviceRepository _deviceRepository;
  final ActivityLocationService locationService;

  DeviceLastReportRepository? get _lastReportRepository {
    final repository = _deviceRepository;
    return repository is DeviceLastReportRepository
        ? repository as DeviceLastReportRepository
        : null;
  }

  Future<DeviceMapPosition?> resolve(String license) async {
    final devicePosition = await resolveDeviceLastReport(license);
    if (devicePosition != null) return devicePosition;
    // 初始视野兜底属于被动链路：只静默检查权限，不弹系统定位权限框
    // （vivo 审核场景 7 口径，2026-11-11）。没有手机定位时由调用方保持默认视野。
    final phone = await locationService.getCurrentPhoneLocation();
    if (phone == null || !_valid(phone.latitude, phone.longitude)) {
      return null;
    }
    // Geolocator 返回 WGS-84，高德地图为 GCJ-02：手机保底视野必须和
    // 「我的定位」圆点用同一次转换，否则镜头中心与圆点会偏出几百米。
    final converted = CoordinateTransformUtil.wgs84ToGcj02(
      phone.longitude,
      phone.latitude,
    );
    return DeviceMapPosition(
      latitude: converted[1],
      longitude: converted[0],
      source: DeviceMapPositionSource.phone,
    );
  }

  /// 只解析设备最后一次上报（`last_report`），**不**降级到手机定位。
  ///
  /// 设备卡片在首份结果是手机兜底 / 空结果时会按 1s / 3s / 6s 补读几次，
  /// 卡片关闭地图页后也会静默重读一次；这些补读只关心「设备有没有新上报」，
  /// 不该每次都再拉一次手机定位（`getCurrentPosition` 在权限 / 卫星状态不好时
  /// 一次最长要等 8 秒，会把补读节奏整个拖慢），也不该用手机位置覆盖设备点。
  Future<DeviceMapPosition?> resolveDeviceLastReport(String license) async {
    final normalized = license.trim();
    final lastReportRepository = _lastReportRepository;
    if (normalized.isEmpty || lastReportRepository == null) return null;
    final result = await lastReportRepository.getLastReport(
      license: normalized,
    );
    switch (result) {
      case DeviceSucceeded<DeviceLastReport?>(:final value):
        final report = value;
        if (report != null && _valid(report.latitude, report.longitude)) {
          return DeviceMapPosition(
            latitude: report.latitude,
            longitude: report.longitude,
            source: DeviceMapPositionSource.deviceLastReport,
            reportedAt: report.reportedAt,
          );
        }
      case DeviceFailed<DeviceLastReport?>():
        // 读库失败按「这次没有设备上报」处理，调用方保留已有位置 / 继续补读。
        break;
    }
    return null;
  }

  bool _valid(double latitude, double longitude) {
    return latitude.abs() <= 90 && longitude.abs() <= 180;
  }
}
