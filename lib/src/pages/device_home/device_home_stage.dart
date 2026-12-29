import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers/app_providers.dart';
import '../../device/device_messages.dart';
import '../../device/device_models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import 'device_battery_indicator.dart';
import 'device_home_info.dart';
import 'device_home_models.dart';
import 'device_runtime_status.dart';
import 'device_signal_indicator.dart';
import 'device_status_dot.dart';

/// 产品展示区：上方居中官方产品大图，下方在线状态 + 信号 + 电池。
///
/// 2026-12-28 用户口径：去掉白色卡片背景和边框，主打高清；这里只留当前是否在线、
/// Wi-Fi / 4G 信号，并在状态行内放电池组件。
/// 代际、固件版本、自定义设备名不再平铺在这里；设备编号、产品型号与固件版本统一
/// 收进产品图右上角信息入口的气泡卡片（见 `device_home_info.dart`）。
///
/// 2026-12-29 用户口径：产品大图放中间，不再左右分栏挤压图片；信息组随图片居中。
/// 2026-12-29 用户口径：去掉产品图下方的设备名称标题。
/// 2026-12-29 用户口径：产品图旁增加信息 icon，点击查看设备基础信息。
class DeviceHomeStage extends ConsumerWidget {
  const DeviceHomeStage({super.key, required this.device});

  final DeviceHomeDevice device;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final DeviceMessageCatalog messages = ref.watch(deviceMessagesProvider);
    final bool online = device.onlineStatus == DeviceOnlineStatus.online;
    final DeviceRuntimeStatus runtime = deviceRuntimeStatusOf(device);
    final DateTime? seenAt = device.lastSeenAt;
    final String status = messages.onlineStatus(device.onlineStatus);
    // 在线只写「在线」；离线补上次在线时间：「离线，11 天前在线」。
    final String statusText =
        device.onlineStatus == DeviceOnlineStatus.offline && seenAt != null
        ? l10n.deviceHomeStatusWithTime(
            status,
            messages.relativeReportedAt(DateTime.now(), seenAt),
          )
        : status;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PetSizes.pageGutter,
        4,
        PetSizes.pageGutter,
        0,
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double imageHeight =
              (constraints.maxWidth * DeviceHomeStageMetrics.imageHeightFactor)
                  .clamp(
                    DeviceHomeStageMetrics.imageMinHeight,
                    DeviceHomeStageMetrics.imageMaxHeight,
                  )
                  .toDouble();
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(
                width: double.infinity,
                height: imageHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Center(
                      child: _StageProduct(device: device, height: imageHeight),
                    ),
                    Positioned(
                      top: 0,
                      right: 0,
                      child: DeviceHomeInfoButton(
                        device: device,
                        messages: messages,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DeviceHomeStageMetrics.infoGap),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: DeviceHomeStageMetrics.statusGap,
                runSpacing: DeviceHomeStageMetrics.statusWrapGap,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      DeviceStatusDot(status: device.onlineStatus, size: 7),
                      const SizedBox(
                        width: DeviceHomeStageMetrics.statusDotGap,
                      ),
                      Flexible(
                        child: Text(
                          statusText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: PetTextSize.label,
                            height: PetTextHeight.single,
                            fontWeight: PetTextWeight.bold,
                            color: deviceStatusTextColor(device.onlineStatus),
                          ),
                        ),
                      ),
                    ],
                  ),
                  DeviceSignalIndicator(
                    networkType: runtime.networkType,
                    level: runtime.signalLevel,
                    online: online,
                    semanticLabel: messages.signalSemantics(
                      cellular:
                          runtime.networkType == DeviceNetworkType.cellular4g,
                      level: runtime.signalLevel,
                    ),
                  ),
                  DeviceBatteryIndicator(
                    percent: device.batteryPercent,
                    charging: online && runtime.charging,
                    online: online,
                    semanticLabel: messages.batterySemantics(
                      percent: device.batteryPercent,
                      charging: online && runtime.charging,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StageProduct extends StatelessWidget {
  const _StageProduct({required this.device, required this.height});

  final DeviceHomeDevice device;
  final double height;

  static const List<double> _grayscale = <double>[
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];

  @override
  Widget build(BuildContext context) {
    final Widget image = Image.asset(
      device.heroAsset,
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, _, _) => const Icon(
        LucideIcons.monitorSmartphone,
        size: PetImageSize.thumbnail,
        color: PetColors.textTertiary,
      ),
    );
    if (device.onlineStatus != DeviceOnlineStatus.offline) return image;
    // 离线：降饱和 + 降透明度；在线保持原始高清彩色。
    return Opacity(
      opacity: 0.56,
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix(_grayscale),
        child: image,
      ),
    );
  }
}
