import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../device/camera_ptz_controller_notifier.dart';

const _supportedDeviceIds = <String>[
  'camera',
  'feeder',
  'litter',
  'collar',
  'water',
];

final class DeviceInventoryState {
  const DeviceInventoryState({this.deviceCount = 0});

  final int deviceCount;

  Set<String> get deviceIds =>
      Set<String>.unmodifiable(_supportedDeviceIds.take(deviceCount));

  bool contains(String deviceId) {
    final index = _supportedDeviceIds.indexOf(deviceId);
    return index >= 0 && index < deviceCount;
  }
}

class DeviceInventoryNotifier extends Notifier<DeviceInventoryState> {
  @override
  DeviceInventoryState build() => const DeviceInventoryState();

  void reset({int deviceCount = 0}) {
    state = DeviceInventoryState(deviceCount: deviceCount);
  }
}

final deviceInventoryStateProvider =
    NotifierProvider<DeviceInventoryNotifier, DeviceInventoryState>(
      DeviceInventoryNotifier.new,
    );

/// 摄像机云台方向控制器：按住 StartPTZ / 松开 StopPTZ / 超时重试 /
/// 离开页面补发 StopPTZ（见 [CameraPtzControllerNotifier]）。
final cameraPtzControllerProvider =
    NotifierProvider<CameraPtzControllerNotifier, CameraPtzControllerState>(
      CameraPtzControllerNotifier.new,
    );
