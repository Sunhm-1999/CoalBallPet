import 'package:flutter/material.dart';

import '../../device/device_models.dart';
import '../../theme/pet_tokens.dart';

/// 设备可达性颜色：只用于状态点，文案色走 [deviceStatusTextColor]。
Color deviceStatusColor(DeviceOnlineStatus status) => switch (status) {
  DeviceOnlineStatus.online => PetColors.success,
  DeviceOnlineStatus.sleep => PetColors.info,
  DeviceOnlineStatus.offline => PetColors.textSecondary,
  DeviceOnlineStatus.unknown => PetColors.textTertiary,
};

/// 设备可达性文案色：正常态安静，只有休眠保留蓝色。
Color deviceStatusTextColor(DeviceOnlineStatus status) => switch (status) {
  DeviceOnlineStatus.sleep => PetColors.info,
  DeviceOnlineStatus.online ||
  DeviceOnlineStatus.offline ||
  DeviceOnlineStatus.unknown => PetColors.textSecondary,
};

/// 设备在线状态点：颜色 + 形状双编码，色盲用户也能区分四种状态。
///
/// 在线 / 休眠实心（绿 / 蓝），离线空心环，未知环心点；7dp，实心点带一圈
/// 2.5dp 的淡光晕。设备卡、设备设置页、项圈设置页共用，避免三处各写一套。
class DeviceStatusDot extends StatelessWidget {
  const DeviceStatusDot({required this.status, this.size = 7, super.key});

  final DeviceOnlineStatus status;
  final double size;

  @override
  Widget build(BuildContext context) {
    final Color color = deviceStatusColor(status);
    final Widget dot = switch (status) {
      DeviceOnlineStatus.online || DeviceOnlineStatus.sleep => DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: color.withValues(alpha: 0.16),
              spreadRadius: size * 0.36,
            ),
          ],
        ),
      ),
      DeviceOnlineStatus.offline => DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 1.4),
        ),
      ),
      DeviceOnlineStatus.unknown => DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 1.2),
        ),
        child: Center(
          child: SizedBox.square(
            dimension: size * 0.34,
            child: DecoratedBox(
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ),
        ),
      ),
    };
    return SizedBox.square(dimension: size, child: dot);
  }
}
