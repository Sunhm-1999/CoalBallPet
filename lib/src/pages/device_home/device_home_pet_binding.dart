import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers/app_providers.dart';
import '../../app/providers/navigation_providers.dart';
import '../../device/device_models.dart';
import '../../home/home_models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../../widgets/pet_row_avatar.dart';
import '../devices_collar_pet_binding_entry.dart';
import '../devices_common_types.dart';
import 'device_home_models.dart';

/// 项圈主页的「绑定宠物」行：显示当前绑定的是哪只宠物，点整行进换绑流程。
///
/// 只给项圈用：其他设备没有 `petId`，绑宠物的概念不成立。绑定成功后设备清单会
/// 自动刷新，主页舞台下面这一行随之更新。
class DeviceHomePetBinding extends ConsumerWidget {
  const DeviceHomePetBinding({
    super.key,
    required this.device,
    required this.onOpenSettings,
  });

  final DeviceHomeDevice device;
  final void Function(DeviceKind type, DeviceSummary? device) onOpenSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String petId = (device.petId ?? '').trim();
    final bool bound = petId.isNotEmpty;
    HomePet? pet;
    for (final HomePet item in ref.watch(homePetsProvider)) {
      if (item.petId.trim() == petId) {
        pet = item;
        break;
      }
    }
    final String value = bound
        ? (pet?.name ?? l10n.deviceHomePetUnknown)
        : l10n.deviceHomePetUnbound;
    final String action = bound
        ? l10n.deviceHomePetChange
        : l10n.deviceHomePetBind;

    return Container(
      height: 58,
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: () => unawaited(
              openCollarPetBindingEntry(
                context: context,
                ref: ref,
                device: device.device,
                messages: ref.read(deviceMessagesProvider),
                onNotice: (String text) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                    ..clearSnackBars()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(text),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                },
                onOpenSettings: () =>
                    onOpenSettings(device.type, device.device),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: <Widget>[
                  _PetAvatar(bound: bound, pet: pet),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          l10n.deviceHomePetBinding,
                          style: const TextStyle(
                            fontSize: PetTextSize.micro,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                            color: PetColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: PetTextSize.label,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            color: PetColors.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    action,
                    style: const TextStyle(
                      fontSize: PetTextSize.micro,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: PetColors.text,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    LucideIcons.chevronRight,
                    size: PetIconSize.small,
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

class _PetAvatar extends StatelessWidget {
  const _PetAvatar({required this.bound, required this.pet});

  final bool bound;
  final HomePet? pet;

  @override
  Widget build(BuildContext context) {
    final HomePet? value = pet;
    if (!bound || value == null) {
      return Container(
        width: 36,
        height: 36,
        decoration: const BoxDecoration(
          color: PetColors.coralSoft,
          shape: BoxShape.circle,
        ),
        child: const Icon(
          LucideIcons.pawPrint,
          size: PetIconSize.inline,
          color: PetColors.text,
        ),
      );
    }
    final bool cat = value.species == HomePetSpecies.cat;
    return PetRowAvatar(
      size: PetImageSize.avatarSmall,
      asset: cat ? PetAssets.petCat : PetAssets.petSamoyed,
      networkUrl: value.avatarUrl,
      imageKey: ValueKey<String>('device-home-pet-${value.petId}'),
    );
  }
}
