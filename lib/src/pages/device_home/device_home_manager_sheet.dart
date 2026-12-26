import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers/app_providers.dart';
import '../../device/device_messages.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../theme/pet_tokens.dart';
import 'device_home_copy.dart';
import 'device_home_models.dart';
import 'device_status_dot.dart';

/// 「全部设备」管理面板：一屏看完产品线、代际、在线状态，点任意一行切回它的主页。
class DeviceHomeManagerSheet extends ConsumerWidget {
  const DeviceHomeManagerSheet({
    super.key,
    required this.devices,
    required this.currentId,
    required this.onSelect,
    required this.onAdd,
  });

  final List<DeviceHomeDevice> devices;
  final String currentId;
  final ValueChanged<DeviceHomeDevice> onSelect;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final DeviceMessageCatalog messages = ref.watch(deviceMessagesProvider);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PetRadius.cardLarge),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: PetColors.surfaceBorder,
                  borderRadius: BorderRadius.circular(PetRadius.round),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Text(
                    l10n.deviceHomeAllDevices,
                    style: const TextStyle(
                      fontSize: 18,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: PetColors.text,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: onAdd,
                    style: TextButton.styleFrom(
                      foregroundColor: PetColors.text,
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(l10n.deviceHomeAddDevice),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: devices.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (BuildContext context, int index) {
                    final DeviceHomeDevice device = devices[index];
                    return _ManagerRow(
                      device: device,
                      messages: messages,
                      current: device.id == currentId,
                      onTap: () => onSelect(device),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ManagerRow extends StatelessWidget {
  const _ManagerRow({
    required this.device,
    required this.messages,
    required this.current,
    required this.onTap,
  });

  final DeviceHomeDevice device;
  final DeviceMessageCatalog messages;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String productName = deviceProductName(l10n, device.type);
    final String rawName = device.displayName.trim();
    final String title = rawName.isEmpty ? productName : rawName;
    final bool showProduct = !deviceIsDefaultProductName(title, productName);
    return Semantics(
      selected: current,
      button: true,
      child: Material(
        color: current ? PetColors.coralSoft : PetColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: current ? PetColors.text : PetColors.surfaceBorder,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: PetColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: PetColors.surfaceBorder),
                    ),
                    child: Image.asset(
                      device.heroAsset,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(
                        LucideIcons.monitorSmartphone,
                        size: 22,
                        color: PetColors.textTertiary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                            color: PetColors.text,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: <Widget>[
                            if (showProduct) ...<Widget>[
                              Flexible(
                                child: Text(
                                  productName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    height: 1.2,
                                    fontWeight: FontWeight.w500,
                                    color: PetColors.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              l10n.deviceHomeGeneration(1),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                height: 1.2,
                                fontWeight: FontWeight.w500,
                                color: PetColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      DeviceStatusDot(status: device.onlineStatus, size: 6),
                      const SizedBox(width: 4),
                      Text(
                        messages.onlineStatus(device.onlineStatus),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: PetColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: PetColors.textTertiary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
