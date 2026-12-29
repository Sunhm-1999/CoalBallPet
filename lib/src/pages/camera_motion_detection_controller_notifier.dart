import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../device/device_models.dart';

/// 某台摄像机的「移动侦测」开关状态。
///
/// 沿用原设备设置页的本地 mock 语义，不写服务端；按设备维度保存，关闭入口后
/// 再打开仍保持本次会话里的选择。
final class CameraMotionDetectionControllerNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  void setEnabled(bool value) {
    if (state == value) return;
    state = value;
  }
}

final cameraMotionDetectionStateProvider =
    NotifierProvider.family<
      CameraMotionDetectionControllerNotifier,
      bool,
      String
    >((_) => CameraMotionDetectionControllerNotifier());

/// 移动侦测状态按设备区分：优先 deviceId，其次 license，预览态统一落到占位 key。
String cameraMotionDetectionKey(DeviceSummary? device) {
  final deviceId = device?.deviceId.trim() ?? '';
  if (deviceId.isNotEmpty) return deviceId;
  final license = device?.license?.trim() ?? '';
  if (license.isNotEmpty) return license;
  return 'preview-camera';
}
