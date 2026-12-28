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
import 'device_home_copy.dart';
import 'device_home_models.dart';
import 'device_runtime_status.dart';
import 'device_signal_indicator.dart';
import 'device_status_dot.dart';

/// 产品展示区：左侧官方产品大图，右侧官方产品名 + 在线状态 + 信号 + 电池。
///
/// 2026-12-28 用户口径：去掉白色卡片背景和边框；产品大图在左、主打高清，
/// 右侧只留官方产品名、当前是否在线、Wi-Fi / 4G 信号，并在状态行内放电池组件。
/// 代际、固件版本、自定义设备名不再出现在这里（固件版本只在设备设置页展示）。
class DeviceHomeStage extends ConsumerWidget {
  const DeviceHomeStage({super.key, required this.device});

  final DeviceHomeDevice device;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final DeviceMessageCatalog messages = ref.watch(deviceMessagesProvider);
    final String productName = deviceProductName(messages, device.type);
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
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                flex: 5,
                child: SizedBox(
                  height: imageHeight,
                  child: Center(
                    child: _StageProduct(device: device, height: imageHeight),
                  ),
                ),
              ),
              const SizedBox(width: DeviceHomeStageMetrics.infoGap),
              Expanded(
                flex: 6,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: PetTextSize.page,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.heavy,
                        color: PetColors.text,
                      ),
                    ),
                    const SizedBox(height: PetSpacing.s3),
                    Wrap(
                      spacing: DeviceHomeStageMetrics.statusGap,
                      runSpacing: DeviceHomeStageMetrics.statusWrapGap,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            DeviceStatusDot(
                              status: device.onlineStatus,
                              size: 7,
                            ),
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
                                  color: deviceStatusTextColor(
                                    device.onlineStatus,
                                  ),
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
                                runtime.networkType ==
                                DeviceNetworkType.cellular4g,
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
                ),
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
