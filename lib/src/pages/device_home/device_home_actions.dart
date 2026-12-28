import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../device/device_messages.dart';
import '../../device/device_models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../devices_common_types.dart';
import 'device_home_models.dart';
import 'device_home_sections.dart';

/// 设备主页「常用功能」：按设备类型给 2–4 个高频动作，末尾是「设备设置」与
/// 独立成项的「解绑设备 / 退出共享」。
///
/// v2 的取舍是「少而深」：只留动词型高频入口，设置是功能盘最后一格（不再用整行
/// 长条，也不再放同名不同页的「全部功能」）。点击全部复用当前设备页已有的功能
/// 页与设置页，不新建一套详情。
List<DeviceHomeAction> buildDeviceHomeActions({
  required BuildContext context,
  required DeviceHomeDevice device,
  required DeviceMessageCatalog messages,
  required void Function(DeviceKind type, String label, DeviceSummary? device)
  onOpenFeature,
  required void Function(DeviceKind type, DeviceSummary? device) onOpenDetail,
  required void Function(DeviceKind type, DeviceSummary? device) onOpenSettings,
  required ValueChanged<DeviceHomeDevice> onUnbind,
}) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final List<DeviceHomeAction> actions = <DeviceHomeAction>[];

  void feature(String featureLabel, IconData icon, String displayLabel) {
    actions.add(
      DeviceHomeAction(
        icon: icon,
        label: displayLabel,
        onTap: () => onOpenFeature(device.type, featureLabel, device.device),
      ),
    );
  }

  void detail(IconData icon, String displayLabel) {
    actions.add(
      DeviceHomeAction(
        icon: icon,
        label: displayLabel,
        onTap: () => onOpenDetail(device.type, device.device),
      ),
    );
  }

  switch (device.type) {
    case DeviceKind.collar:
      feature('实时定位', LucideIcons.mapPin, l10n.deviceHomeActionLocate);
      feature('运动轨迹', LucideIcons.route, l10n.deviceHomeActionTrack);
      feature('安全围栏', LucideIcons.fence, l10n.deviceHomeActionFence);
      detail(LucideIcons.thermometer, l10n.deviceHomeActionTemperature);
    case DeviceKind.feeder:
      feature('立即喂食', LucideIcons.utensils, l10n.deviceHomeActionFeedNow);
      feature('喂食计划', LucideIcons.calendar, l10n.deviceHomeActionFeedPlan);
      feature(
        '喂食记录',
        LucideIcons.receiptText,
        l10n.deviceHomeActionFeedRecords,
      );
      if (device.hasCamera) {
        detail(LucideIcons.video, l10n.deviceHomeActionLive);
      }
    case DeviceKind.water:
      detail(LucideIcons.droplet, l10n.deviceHomeActionWaterDetail);
      feature(
        '饮水记录',
        LucideIcons.receiptText,
        l10n.deviceHomeActionWaterRecords,
      );
    case DeviceKind.litter:
      feature(
        '立即清理',
        LucideIcons.brushCleaning,
        l10n.deviceHomeActionLitterClean,
      );
      feature(
        '清理计划',
        LucideIcons.notebookPen,
        l10n.deviceHomeActionLitterPlans,
      );
      feature(
        '如厕记录',
        LucideIcons.receiptText,
        l10n.deviceHomeActionLitterRecords,
      );
    case DeviceKind.camera:
      detail(LucideIcons.video, l10n.deviceHomeActionLive);
      feature('消息', LucideIcons.bell, l10n.deviceHomeActionMessages);
      feature('回看', LucideIcons.history, l10n.deviceHomeActionPlayback);
      feature('全能AI', LucideIcons.sparkles, l10n.deviceHomeActionAi);
  }

  // 设置固定在最后一格，与功能格同款。
  actions.add(
    DeviceHomeAction(
      icon: LucideIcons.slidersHorizontal,
      label: l10n.deviceHomeActionSettings,
      onTap: () => onOpenSettings(device.type, device.device),
    ),
  );
  actions.add(
    DeviceHomeAction(
      icon: LucideIcons.unlink,
      label: device.isOwner
          ? messages.unbindDeviceAction
          : messages.leaveShareAction,
      onTap: () => onUnbind(device),
    ),
  );
  return actions;
}
