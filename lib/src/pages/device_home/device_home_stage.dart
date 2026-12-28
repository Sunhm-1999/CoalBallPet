import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers/app_providers.dart';
import '../../device/device_messages.dart';
import '../../device/device_models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../devices_common_types.dart';
import 'battery_gauge_icon.dart';
import 'device_home_copy.dart';
import 'device_home_models.dart';
import 'device_status_dot.dart';

/// 产品舞台：官方大图 + 身份 + 状态 + 电量 / 固件浮标。
///
/// 结构来自 v2 的设备主页：设备名与代际、在线状态、官方产品图和电量浮标同屏，
/// 产品图是页面上主要的彩色来源；离线时降饱和，形状仍保留。
class DeviceHomeStage extends ConsumerWidget {
  const DeviceHomeStage({super.key, required this.device});

  final DeviceHomeDevice device;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final DeviceMessageCatalog messages = ref.watch(deviceMessagesProvider);
    final String productName = deviceProductName(l10n, device.type);
    final String rawName = device.displayName.trim();
    final String title = rawName.isEmpty ? productName : rawName;
    final bool showSubtitle = !deviceIsDefaultProductName(title, productName);
    final int? battery = device.batteryPercent;
    return Container(
      height: 210,
      margin: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.cardLarge),
        boxShadow: PetShadows.xs,
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            left: 16,
            right: 16,
            top: 14,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: PetTextSize.pageTitle,
                                height: 1.25,
                                fontWeight: FontWeight.w700,
                                color: PetColors.text,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const _GenerationChip(generation: 1),
                        ],
                      ),
                      if (showSubtitle) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(
                          productName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: PetTextSize.micro,
                            height: 1.3,
                            fontWeight: FontWeight.w500,
                            color: PetColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 176),
                  child: _StatusPill(device: device, messages: messages),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 58,
            bottom: 40,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: _StageProduct(device: device),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 10,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                _StageChip(
                  icon: BatteryGaugeIcon(
                    value: battery ?? 0,
                    color: battery == null
                        ? PetColors.textTertiary
                        : battery <= 20
                        ? PetColors.danger
                        : PetColors.textSecondary,
                    semanticLabel: l10n.deviceHomeBattery,
                  ),
                  label: battery == null ? '—' : '$battery%',
                ),
                if (device.firmwareVersion.isNotEmpty)
                  _StageChip(
                    icon: const Icon(
                      LucideIcons.memoryStick,
                      size: PetIconSize.inline,
                      color: PetColors.textSecondary,
                    ),
                    label: 'v${device.firmwareVersion}',
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StageProduct extends StatelessWidget {
  const _StageProduct({required this.device});

  final DeviceHomeDevice device;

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
    final double heroHeight = switch (device.type) {
      DeviceKind.collar => 116,
      DeviceKind.feeder => 130,
      DeviceKind.water => 116,
      DeviceKind.litter => 108,
      DeviceKind.camera => 122,
    };
    final Widget image = Image.asset(
      device.heroAsset,
      height: heroHeight,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const Icon(
        LucideIcons.monitorSmartphone,
        size: PetImageSize.thumbnail,
        color: PetColors.textTertiary,
      ),
    );
    if (device.onlineStatus != DeviceOnlineStatus.offline) return image;
    return Opacity(
      opacity: 0.66,
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix(_grayscale),
        child: image,
      ),
    );
  }
}

class _GenerationChip extends StatelessWidget {
  const _GenerationChip({required this.generation});

  final int generation;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: PetColors.coralSoft,
        borderRadius: BorderRadius.circular(PetRadius.round),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: Text(
        l10n.deviceHomeGeneration(generation),
        style: const TextStyle(
          fontSize: PetTextSize.micro,
          height: 1.4,
          fontWeight: FontWeight.w700,
          color: PetColors.textSecondary,
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.device, required this.messages});

  final DeviceHomeDevice device;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final DateTime? seenAt = device.lastSeenAt;
    final String status = messages.onlineStatus(device.onlineStatus);
    // 在线只写状态；离线才补「N 小时前上报」，避免「在线 · 3 小时前」自相矛盾。
    final String text =
        device.onlineStatus == DeviceOnlineStatus.offline && seenAt != null
        ? l10n.deviceHomeStatusWithTime(
            status,
            messages.relativeReportedAt(DateTime.now(), seenAt),
          )
        : status;
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.round),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          DeviceStatusDot(status: device.onlineStatus, size: 6),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: PetTextSize.micro,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: PetColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StageChip extends StatelessWidget {
  const _StageChip({required this.icon, this.label});

  final Widget icon;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          icon,
          if (label != null) ...<Widget>[
            const SizedBox(width: 5),
            Text(
              label!,
              style: const TextStyle(
                fontSize: PetTextSize.micro,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: PetColors.text,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
