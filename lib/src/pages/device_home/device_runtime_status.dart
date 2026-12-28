import '../../device/device_models.dart';
import '../devices_common_types.dart';
import 'device_home_models.dart';

/// 设备联网制式：项圈走 4G，其余设备走 Wi-Fi。
enum DeviceNetworkType { wifi, cellular4g }

/// 设备主页状态行消费的运行时数据（信号档位 / 充电状态）。
///
/// 后端尚未提供信号档位与充电字段，这里先用 [deviceRuntimeStatusOf] 生成占位
/// 数据；接入真实字段后只需替换该函数的实现。
final class DeviceRuntimeStatus {
  const DeviceRuntimeStatus({
    required this.networkType,
    required this.signalLevel,
    required this.charging,
  });

  final DeviceNetworkType networkType;

  /// 当前信号档位：Wi-Fi 0–3 格，4G 0–4 格；0 表示无信号 / 不可用。
  final int signalLevel;

  final bool charging;

  int get signalMaxLevel => networkType == DeviceNetworkType.cellular4g ? 4 : 3;
}

/// 运行时状态占位：
/// * 信号：在线设备给满格；离线 / 状态未知给 0（界面整组灰显）。
/// * 充电：在线、电量已知且未满时按充电中处理（仅用于验收充电闪电）。
DeviceRuntimeStatus deviceRuntimeStatusOf(DeviceHomeDevice device) {
  final bool isCollar = device.type == DeviceKind.collar;
  final bool online = device.onlineStatus == DeviceOnlineStatus.online;
  final int? battery = device.batteryPercent;
  return DeviceRuntimeStatus(
    networkType: isCollar
        ? DeviceNetworkType.cellular4g
        : DeviceNetworkType.wifi,
    signalLevel: online ? (isCollar ? 4 : 3) : 0,
    charging: online && battery != null && battery > 0 && battery < 100,
  );
}
