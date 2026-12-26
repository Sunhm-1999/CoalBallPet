// 设备页共享动作与格式化辅助函数。

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../network/api_transport_types.dart';
import '../widgets/furball_toast.dart';

/// "触发 + 轮询"的节奏。
///
/// 设备实测在下发指令后 0.4~7.24 秒上报定位（几米 A64 室内要等搜星超时才回落基站/WiFi），
/// 因此 2 秒一次、最多 16 秒足够覆盖；每次轮询都是一次轻量的"最后一次上报"读取。
const collarLocationRefreshInterval = Duration(seconds: 2);
const collarLocationRefreshTimeout = Duration(seconds: 16);

/// 触发一次设备定位，并轮询"最后一次上报"直到拿到本次触发产生的位置。
///
/// 这是实时定位的统一入口，替代早期"一次请求同步等设备坐标"的写法：
///   1. 触发接口只等设备受理（实测 0.5~1.3 秒）就返回 `triggeredAt`，
///      不会把设备侧耗时（室内 7~9 秒）挂在一个 HTTP 长请求上；
///   2. 轮询用 `ingestedAt`（服务端入库时间）与 `triggeredAt` 比较，
///      判定"这是不是本次触发的新位置"——设备时钟不可信，不能用上报时间判断；
///   3. 轮询超时后回退最近一次已知位置（时间戳如实带回，客户端可见新鲜度），
///      一处位置都没有时返回 timeout 失败，由调用方决定怎么提示。
///
/// [onTriggerAccepted] 在触发接口返回受理后、开始轮询前同步回调：调用方可以据此
/// 立刻给用户一句结论（地图页按用户口径 2026-12-02：受理即提示「定位已刷新」，
/// 不再等设备上报、也不再提示「定位未刷新」），而轮询仍继续在后台取新坐标。
Future<DeviceResult<DeviceLocation>> fetchRefreshedCollarLocation(
  // 收 Object 而不是 DeviceRepository：真实仓库同时实现多个能力接口，
  // 调用方手里可能只有其中某一个（例如 CollarLocationRepository）的静态类型。
  Object repository, {
  required String petId,
  required String license,
  Duration interval = collarLocationRefreshInterval,
  Duration timeout = collarLocationRefreshTimeout,
  RequestCancellation? cancellation,
  void Function(DeviceLocationTrigger trigger)? onTriggerAccepted,
}) async {
  final triggerRepository = repository is DeviceLocationTriggerRepository
      ? repository
      : null;
  final lastReportRepository = repository is DeviceLastReportRepository
      ? repository
      : null;
  if (triggerRepository == null || lastReportRepository == null) {
    return const DeviceFailed<DeviceLocation>(
      DeviceFailure(kind: DeviceFailureKind.serviceUnavailable),
    );
  }

  final triggerResult = await triggerRepository.triggerDeviceLocation(
    license: license,
    petId: petId,
    cancellation: cancellation,
  );
  if (triggerResult is DeviceFailed<DeviceLocationTrigger>) {
    final failure = triggerResult.failure;
    // 设备侧的确定性业务失败（离线/拒绝/无权限等）说明指令通道本身是通的，直接回传；
    // 其它失败（例如后端还没发布新路由导致 404）回退旧的同步定位接口，
    // 避免 App 先发版时地图完全不刷新——旧接口服务端仍然保留。
    if (!_isDeviceLocationBusinessFailure(failure) &&
        repository is CollarLocationRepository) {
      return repository.getDeviceLocation(
        petId: petId,
        license: license,
        localDate: DateTime.now(),
        cancellation: cancellation,
      );
    }
    return DeviceFailed<DeviceLocation>(failure);
  }
  if (triggerResult is! DeviceSucceeded<DeviceLocationTrigger>) {
    return const DeviceFailed<DeviceLocation>(
      DeviceFailure(kind: DeviceFailureKind.unknown),
    );
  }
  final triggeredAt = triggerResult.value.triggeredAt;
  // 指令已下发并被设备受理：先让调用方给出结论，再继续轮询取新坐标。
  onTriggerAccepted?.call(triggerResult.value);

  final deadline = DateTime.now().add(timeout);
  while (true) {
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<DeviceLocation>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final reportResult = await lastReportRepository.getLastReport(
      license: license,
      cancellation: cancellation,
    );
    if (reportResult case DeviceSucceeded<DeviceLastReport?>(:final value)) {
      if (value != null && _isLocationFromTrigger(value, triggeredAt)) {
        return DeviceSucceeded<DeviceLocation>(
          DeviceLocation(
            latitude: value.latitude,
            longitude: value.longitude,
            occurredAt: value.ingestedAt ?? value.reportedAt,
          ),
        );
      }
    }
    if (!DateTime.now().isBefore(deadline)) break;
    await Future<void>.delayed(interval);
  }

  // 超时兜底：还没等到新位置时回退最近一次已知位置（可能较旧，时间戳可自证新鲜度）。
  final fallback = await lastReportRepository.getLastReport(
    license: license,
    cancellation: cancellation,
  );
  if (fallback case DeviceSucceeded<DeviceLastReport?>(:final value)) {
    if (value != null) {
      return DeviceSucceeded<DeviceLocation>(
        DeviceLocation(
          latitude: value.latitude,
          longitude: value.longitude,
          occurredAt: value.ingestedAt ?? value.reportedAt,
        ),
      );
    }
  }
  return const DeviceFailed<DeviceLocation>(
    DeviceFailure(kind: DeviceFailureKind.timeout),
  );
}

/// 判定某个上报点是否来自本次触发：优先用服务端入库时间，老服务端没有该字段时
/// 退化为设备采集时间（设备时钟准确时同样成立）。
bool _isLocationFromTrigger(DeviceLastReport report, DateTime triggeredAt) {
  final serverTime = report.ingestedAt ?? report.reportedAt;
  if (serverTime == null) return false;
  return !serverTime.isBefore(triggeredAt);
}

/// 设备侧确定性的定位业务失败：这些场景回退旧接口也不会得到不同结论。
///
/// `DEVICE_REQUEST_FIELD_INVALID`（400）也属于这一类：参数非法时老的同步定位接口
/// 只会回同一个错误，回退等于把一个错误打两遍（日志里就是 `refresh` 400 之后又打
/// 一次 `location` 400）。真正需要回退的是「新路由还没发布」这类没有业务码的 404。
bool _isDeviceLocationBusinessFailure(DeviceFailure failure) {
  return const <String>{
    'DEVICE_LOCATION_OFFLINE_UNAVAILABLE',
    'DEVICE_STATE_CONFLICT',
    'DEVICE_TYPE_MISMATCH',
    'DEVICE_ACCESS_DENIED',
    'DEVICE_NOT_FOUND',
    'DEVICE_PET_NOT_FOUND',
    'DEVICE_REQUEST_FIELD_INVALID',
    'REQUEST_INVALID',
  }.contains(failure.serverCode);
}

/// 实时定位失败提示。
///
/// [messages] 缺省为中文目录，调用点按需传入 `ref.read(deviceMessagesProvider)`
/// 以跟随当前语言；不传时输出与改造前逐字一致。
String collarLocationFailureMessage(
  DeviceFailure failure, {
  DeviceMessageCatalog messages = const DeviceMessageCatalog.chinese(),
}) {
  return messages.collarLocationFailureMessage(failure);
}

/// 是否「设备离线、无法获取实时位置」：这类失败改由地图页底部组件常驻
/// 提示，不再弹 toast。
bool isCollarLocationOfflineFailure(DeviceFailure? failure) {
  return failure?.serverCode == 'DEVICE_LOCATION_OFFLINE_UNAVAILABLE';
}

/// 一键报警失败提示：优先按服务端错误码，其次按失败类型兜底。
///
/// [messages] 缺省为中文目录（与改造前逐字一致），调用点按需传当前语言目录。
String collarAlarmFailureMessage(
  DeviceFailure failure, {
  DeviceMessageCatalog messages = const DeviceMessageCatalog.chinese(),
}) {
  return messages.collarAlarmRequestFailureMessage(failure);
}

Future<void> copyValue(
  BuildContext context,
  String value, {
  DeviceMessageCatalog messages = const DeviceMessageCatalog.chinese(),
}) async {
  await Clipboard.setData(ClipboardData(text: value));
  if (!context.mounted) return;
  showFurballToast(
    context,
    message: messages.deviceCodeCopied,
    duration: const Duration(milliseconds: 1500),
  );
}
