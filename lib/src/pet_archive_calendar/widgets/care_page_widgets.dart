import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers/navigation_providers.dart';
import '../../app/providers/pet_archive_calendar_providers.dart';
import '../../data/pet_sex.dart';
import '../../home/home_models.dart';
import '../../theme/pet_archive_calendar_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../../widgets/pet_flat_button.dart';
import '../../widgets/pet_pressable.dart';
import '../../widgets/pet_row_avatar.dart';
import '../care_archive_actions.dart';
import '../care_archive_messages.dart';
import '../care_archive_models.dart';

String carePetAvatarAsset(HomePet pet) {
  return switch (pet.species) {
    HomePetSpecies.cat => PetAssets.petCat,
    HomePetSpecies.dog => PetAssets.petSamoyed,
    HomePetSpecies.unknown => PetAssets.petSamoyed,
  };
}

HomePetSpeciesLabel careSpeciesLabel(HomePetSpecies species) {
  return switch (species) {
    HomePetSpecies.dog => HomePetSpeciesLabel.dog,
    HomePetSpecies.cat => HomePetSpeciesLabel.cat,
    HomePetSpecies.unknown => HomePetSpeciesLabel.unknown,
  };
}

String careSpeciesBreedLabel(HomePet pet, PetArchiveCalendarMessages messages) {
  final species = switch (pet.species) {
    HomePetSpecies.dog => messages.speciesLabel(HomePetSpeciesLabel.dog),
    HomePetSpecies.cat => messages.speciesLabel(HomePetSpeciesLabel.cat),
    HomePetSpecies.unknown => null,
  };
  final breed = pet.breed?.trim() ?? '';
  if (species == null) return messages.notFilled;
  return '$species · ${breed.isEmpty ? messages.notFilled : breed}';
}

String careSexLabel(PetSex sex, PetArchiveCalendarMessages messages) {
  return switch (sex) {
    PetSex.male => messages.sexMale,
    PetSex.female => messages.sexFemale,
    PetSex.unknown => messages.sexUnknown,
  };
}

IconData careEntryTypeIcon(CareEntryType type) {
  return switch (type) {
    CareEntryType.vaccine => LucideIcons.syringe,
    CareEntryType.deworming => LucideIcons.worm,
    CareEntryType.medical => LucideIcons.hospital,
    CareEntryType.medication => LucideIcons.pill,
    CareEntryType.weight => LucideIcons.weight,
    CareEntryType.grooming => LucideIcons.showerHead,
    CareEntryType.other => LucideIcons.notebookText,
  };
}

/// 档案与日历顶部的当前宠物切换条。
class CarePetSwitcher extends ConsumerWidget {
  const CarePetSwitcher({super.key});

  Future<void> _pickPet(
    BuildContext context,
    WidgetRef ref, {
    required List<HomePet> pets,
    required HomePet pet,
    required PetArchiveCalendarMessages messages,
  }) async {
    final selected = await _showPetPicker(
      context,
      pets: pets,
      selectedId: pet.petId,
      messages: messages,
    );
    if (selected != null) selectCarePet(ref, selected);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = ref.watch(careCurrentPetProvider);
    final pets = ref.watch(homePetsProvider);
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    if (pet == null) return const SizedBox.shrink();
    final canSwitch = pets.length > 1;
    return Semantics(
      button: canSwitch,
      label: canSwitch
          ? '${messages.changePetSemantic} · ${pet.name}'
          : messages.fieldSemantic(messages.identityNameLabel, pet.name),
      child: PetPressable(
        onTap: canSwitch
            ? () async {
                await _pickPet(
                  context,
                  ref,
                  pets: pets,
                  pet: pet,
                  messages: messages,
                );
              }
            : null,
        borderRadius: PetArchiveCalendarStyle.cardRadius,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.touchTarget,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: PetArchiveCalendarStyle.smallGap,
            vertical: PetArchiveCalendarStyle.smallGap,
          ),
          decoration: PetArchiveCalendarStyle.cardDecoration(
            color: PetColors.surface,
          ),
          child: Row(
            children: [
              PetRowAvatar(
                size: PetArchiveCalendarStyle.rowAvatar,
                asset: carePetAvatarAsset(pet),
                networkUrl: pet.avatarUrl,
                paw: pet.species == HomePetSpecies.unknown,
              ),
              const SizedBox(width: PetArchiveCalendarStyle.smallGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      pet.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PetTypography.cardTitle,
                    ),
                    Text(
                      careSpeciesBreedLabel(pet, messages),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PetTypography.caption,
                    ),
                  ],
                ),
              ),
              if (canSwitch) ...[
                const SizedBox(width: PetArchiveCalendarStyle.smallGap),
                const Icon(
                  LucideIcons.chevronDown,
                  size: PetArchiveCalendarStyle.icon,
                  color: PetColors.textSecondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Future<HomePet?> _showPetPicker(
  BuildContext context, {
  required List<HomePet> pets,
  required String selectedId,
  required PetArchiveCalendarMessages messages,
}) {
  return showModalBottomSheet<HomePet>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    builder: (sheetContext) {
      final bottom = MediaQuery.paddingOf(sheetContext).bottom;
      final maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.62;
      return SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight, maxWidth: 600),
            child: Container(
              decoration: const BoxDecoration(
                color: PetColors.surface,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(PetRadius.feature),
                ),
              ),
              padding: EdgeInsets.fromLTRB(
                PetArchiveCalendarStyle.pageGutter,
                PetArchiveCalendarStyle.smallGap,
                PetArchiveCalendarStyle.pageGutter,
                PetArchiveCalendarStyle.blockGap + bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          messages.changePet,
                          style: PetTypography.section,
                        ),
                      ),
                      Semantics(
                        button: true,
                        label: messages.close,
                        child: PetPressable(
                          onTap: () => Navigator.of(sheetContext).pop(),
                          borderRadius: PetRadius.round,
                          child: const SizedBox.square(
                            dimension: PetArchiveCalendarStyle.touchTarget,
                            child: Icon(
                              LucideIcons.x,
                              size: PetArchiveCalendarStyle.icon,
                              color: PetColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: PetArchiveCalendarStyle.smallGap),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: pets.length,
                      itemBuilder: (context, index) {
                        final pet = pets[index];
                        final selected = pet.petId == selectedId;
                        return Padding(
                          padding: const EdgeInsets.only(
                            bottom: PetArchiveCalendarStyle.smallGap,
                          ),
                          child: Semantics(
                            selected: selected,
                            button: true,
                            label: pet.name,
                            child: PetPressable(
                              onTap: () => Navigator.of(sheetContext).pop(pet),
                              borderRadius: PetArchiveCalendarStyle.cardRadius,
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: PetArchiveCalendarStyle
                                      .entryTileMinHeight,
                                ),
                                padding: const EdgeInsets.all(
                                  PetArchiveCalendarStyle.smallGap,
                                ),
                                decoration:
                                    PetArchiveCalendarStyle.fieldDecoration(
                                      color: selected
                                          ? PetColors.peach
                                          : PetColors.surface,
                                      border: selected
                                          ? PetColors.coral
                                          : PetColors.surfaceBorder,
                                    ),
                                child: Row(
                                  children: [
                                    PetRowAvatar(
                                      size: PetArchiveCalendarStyle.rowAvatar,
                                      asset: carePetAvatarAsset(pet),
                                      networkUrl: pet.avatarUrl,
                                      paw:
                                          pet.species == HomePetSpecies.unknown,
                                    ),
                                    const SizedBox(
                                      width: PetArchiveCalendarStyle.smallGap,
                                    ),
                                    Expanded(
                                      child: Text(
                                        pet.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: PetTypography.cardTitle,
                                      ),
                                    ),
                                    if (selected)
                                      const Icon(
                                        LucideIcons.circleCheck,
                                        size: PetArchiveCalendarStyle.icon,
                                        color: PetColors.coral,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class CareLocalOnlyNote extends StatelessWidget {
  const CareLocalOnlyNote({required this.messages, super.key});

  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(LucideIcons.lock, size: 16, color: PetColors.textTertiary),
        const SizedBox(width: PetArchiveCalendarStyle.tightGap),
        Flexible(
          child: Text(
            messages.localOnlyNote,
            textAlign: TextAlign.center,
            style: PetTypography.caption,
          ),
        ),
      ],
    );
  }
}

class CareEmptyState extends StatelessWidget {
  const CareEmptyState({
    required this.icon,
    required this.title,
    required this.hint,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final String hint;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(PetArchiveCalendarStyle.blockGap),
      decoration: PetArchiveCalendarStyle.cardDecoration(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: PetArchiveCalendarStyle.iconLarge * 2,
            color: PetColors.coral,
          ),
          const SizedBox(height: PetArchiveCalendarStyle.smallGap),
          Text(
            title,
            textAlign: TextAlign.center,
            style: PetTypography.section,
          ),
          const SizedBox(height: PetArchiveCalendarStyle.tightGap),
          Text(hint, textAlign: TextAlign.center, style: PetTypography.caption),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: PetArchiveCalendarStyle.blockGap),
            PetFlatButton(label: actionLabel!, onTap: onAction, expand: true),
          ],
        ],
      ),
    );
  }
}

class CareNoPetView extends ConsumerWidget {
  const CareNoPetView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: PetArchiveCalendarStyle.pageGutter,
      ),
      child: Column(
        children: [
          const SizedBox(height: PetArchiveCalendarStyle.blockGap),
          CareEmptyState(
            icon: LucideIcons.pawPrint,
            title: messages.addPetTitle,
            hint: messages.addPetHint,
            actionLabel: messages.addPetAction,
            onAction: () => addCarePet(context, ref),
          ),
          const SizedBox(height: PetArchiveCalendarStyle.blockGap),
          CareLocalOnlyNote(messages: messages),
        ],
      ),
    );
  }
}

class CareSectionHeader extends StatelessWidget {
  const CareSectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: PetArchiveCalendarStyle.sectionHeaderHeight,
      ),
      child: Row(
        children: [
          Expanded(child: Text(title, style: PetTypography.section)),
          if (actionLabel != null && onAction != null)
            PetPressable(
              onTap: onAction,
              borderRadius: PetRadius.control,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PetArchiveCalendarStyle.smallGap,
                  vertical: PetArchiveCalendarStyle.smallGap,
                ),
                child: Text(
                  actionLabel!,
                  style: PetArchiveCalendarStyle.sectionActionStyle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class CareTypeBadge extends StatelessWidget {
  const CareTypeBadge({required this.type, super.key});

  final CareEntryType type;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: PetArchiveCalendarStyle.tileAvatar,
      height: PetArchiveCalendarStyle.tileAvatar,
      decoration: BoxDecoration(
        color: PetColors.peach,
        borderRadius: BorderRadius.circular(PetRadius.sm),
      ),
      child: Icon(
        careEntryTypeIcon(type),
        size: PetArchiveCalendarStyle.icon,
        color: PetColors.coralDeep,
      ),
    );
  }
}

class CareStatusChip extends StatelessWidget {
  const CareStatusChip({
    required this.label,
    required this.foreground,
    required this.background,
    super.key,
  });

  final String label;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: PetArchiveCalendarStyle.statusChipPadding,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(PetArchiveCalendarStyle.chipRadius),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: PetArchiveCalendarStyle.statusChipMaxWidth,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: PetTypography.caption.copyWith(
              color: foreground,
              fontWeight: PetTextWeight.bold,
              height: PetTextHeight.single,
            ),
          ),
        ),
      ),
    );
  }
}

CareStatusChip careEntryStatusChip(
  CareEntry entry,
  PetArchiveCalendarMessages messages,
  DateTime today,
) {
  if (entry.state == CareEntryState.planned && entry.isExpiredAt(today)) {
    return CareStatusChip(
      label: messages.overdueLabel,
      foreground: PetColors.danger,
      background: PetColors.dangerSoft,
    );
  }
  return switch (entry.state) {
    CareEntryState.planned => CareStatusChip(
      label: messages.stateLabel(CareEntryState.planned),
      foreground: PetColors.coralDeep,
      background: PetColors.peach,
    ),
    CareEntryState.completed => CareStatusChip(
      label: messages.stateLabel(CareEntryState.completed),
      foreground: PetColors.success,
      background: PetColors.successSoft,
    ),
    CareEntryState.cancelled => CareStatusChip(
      label: messages.stateLabel(CareEntryState.cancelled),
      foreground: PetColors.textSecondary,
      background: PetColors.surfaceMuted,
    ),
  };
}

class CareEntryTile extends StatelessWidget {
  const CareEntryTile({
    required this.entry,
    required this.messages,
    required this.today,
    required this.onTap,
    this.showDate = true,
    this.showStatus = true,
    super.key,
  });

  final CareEntry entry;
  final PetArchiveCalendarMessages messages;
  final DateTime today;
  final VoidCallback onTap;
  final bool showDate;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final date = entry.displayDate;
    final when = date == null
        ? ''
        : showDate
        ? messages.dateTimeLabel(date, entry.displayMinutes)
        : (entry.displayMinutes == null
              ? messages.allDay
              : messages.timeLabel(entry.displayMinutes!));
    final meta = when.isEmpty
        ? messages.typeLabel(entry.type)
        : '${messages.typeLabel(entry.type)} · $when';
    return Semantics(
      button: true,
      label: '${messages.entryTitle(entry)}，$meta',
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetArchiveCalendarStyle.cardRadius,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.entryTileMinHeight,
          ),
          padding: PetArchiveCalendarStyle.tilePadding,
          decoration: PetArchiveCalendarStyle.cardDecoration(),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CareTypeBadge(type: entry.type),
              const SizedBox(width: PetArchiveCalendarStyle.smallGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      messages.entryTitle(entry),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PetTypography.cardTitle,
                    ),
                    const SizedBox(height: PetArchiveCalendarStyle.tightGap),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PetTypography.caption,
                    ),
                  ],
                ),
              ),
              if (showStatus) ...[
                const SizedBox(width: PetArchiveCalendarStyle.smallGap),
                careEntryStatusChip(entry, messages, today),
              ],
              const SizedBox(width: PetArchiveCalendarStyle.tightGap),
              const Icon(
                LucideIcons.chevronRight,
                size: PetArchiveCalendarStyle.icon,
                color: PetColors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CareNotificationStatusBanner extends ConsumerWidget {
  const CareNotificationStatusBanner({
    required this.hasPendingReminders,
    super.key,
  });

  final bool hasPendingReminders;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!hasPendingReminders) return const SizedBox.shrink();
    final status = ref.watch(careNotificationStatusProvider);
    return status.when(
      loading: () => const SizedBox.shrink(),
      error: (Object _, StackTrace _) => const SizedBox.shrink(),
      data: (value) {
        if (!value.supported) return const SizedBox.shrink();
        final messages = ref.watch(petArchiveCalendarMessagesProvider);
        final needsPermission = !value.enabled;
        final needsExact = value.enabled && !value.exactAlarmsEnabled;
        if (!needsPermission && !needsExact) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.only(
            bottom: PetArchiveCalendarStyle.blockGap,
          ),
          padding: PetArchiveCalendarStyle.topBannerPadding,
          decoration: PetArchiveCalendarStyle.fieldDecoration(
            color: PetColors.dangerSoft,
            border: PetColors.surfaceBorder,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    LucideIcons.bellOff,
                    size: PetArchiveCalendarStyle.icon,
                    color: PetColors.danger,
                  ),
                  const SizedBox(width: PetArchiveCalendarStyle.smallGap),
                  Expanded(
                    child: Text(
                      needsPermission
                          ? messages.reminderOff
                          : messages.exactAlarmOffTitle,
                      style: PetTypography.cardTitle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: PetArchiveCalendarStyle.tightGap),
              Text(
                needsPermission
                    ? messages.goSystemSettingsHint
                    : messages.exactAlarmOffBody,
                style: PetTypography.caption,
              ),
              const SizedBox(height: PetArchiveCalendarStyle.smallGap),
              PetFlatButton(
                label: needsPermission
                    ? messages.openSystemSettings
                    : messages.exactAlarmAllow,
                onTap: () async {
                  final scheduler = ref.read(
                    careArchiveNotificationSchedulerProvider,
                  );
                  if (needsPermission) {
                    await scheduler.openNotificationSettings();
                  } else {
                    await scheduler.requestExactAlarmPermission();
                  }
                  ref.invalidate(careNotificationStatusProvider);
                },
                tone: PetFlatButtonTone.secondary,
                height: PetArchiveCalendarStyle.touchTarget,
                expand: true,
              ),
            ],
          ),
        );
      },
    );
  }
}
