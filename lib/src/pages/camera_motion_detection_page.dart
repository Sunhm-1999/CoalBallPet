import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_models.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'camera_motion_detection_controller_notifier.dart';
import 'devices_common.dart';

/// 摄像机「移动侦测」入口：由设备主页常用功能打开，保留原设备设置里的开关。
class CameraMotionDetectionPage extends ConsumerWidget {
  const CameraMotionDetectionPage({
    super.key,
    required this.device,
    required this.safeBottom,
    required this.onClose,
  });

  final DeviceSummary? device;
  final double safeBottom;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    final key = cameraMotionDetectionKey(device);
    final enabled = ref.watch(cameraMotionDetectionStateProvider(key));
    final notifier = ref.read(cameraMotionDetectionStateProvider(key).notifier);
    return DeviceFeatureModalShell(
      safeBottom: safeBottom,
      onClose: onClose,
      title: messages.motionDetectionTitle,
      child: DeviceCarePanel(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  messages.motionDetectionDetail,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              DevicePrototypeSwitch(
                value: enabled,
                onChanged: notifier.setEnabled,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
