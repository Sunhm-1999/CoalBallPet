import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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
import '../care_quick_types.dart';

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

String careEntryPetLabel(
  CareEntry entry,
  Iterable<HomePet> pets,
  PetArchiveCalendarMessages messages,
) {
  if (entry.petIds.isEmpty) return messages.unassignedPetLabel;
  final namesById = <String, String>{
    for (final pet in pets)
      if (pet.name.trim().isNotEmpty) pet.petId: pet.name.trim(),
  };
  final names = <String>[
    for (final id in entry.petIds)
      if (namesById[id] != null) namesById[id]!,
  ];
  return names.isEmpty
      ? messages.unassignedPetLabel
      : messages.joinNames(names);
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

typedef CareTypeVisual = ({IconData icon, Color soft, Color ink});

/// 固定枚举类型的图标配色；图标形状沿用 [careEntryTypeIcon]。
CareTypeVisual careTypeVisual(CareEntryType type) {
  final icon = careEntryTypeIcon(type);
  return switch (type) {
    CareEntryType.vaccine => (
      icon: icon,
      soft: PetArchiveVisuals.vaccineSoft,
      ink: PetArchiveVisuals.vaccineInk,
    ),
    CareEntryType.deworming => (
      icon: icon,
      soft: PetArchiveVisuals.dewormingSoft,
      ink: PetArchiveVisuals.dewormingInk,
    ),
    CareEntryType.medical => (
      icon: icon,
      soft: PetArchiveVisuals.medicalSoft,
      ink: PetArchiveVisuals.medicalInk,
    ),
    CareEntryType.medication => (
      icon: icon,
      soft: PetArchiveVisuals.medicationSoft,
      ink: PetArchiveVisuals.medicationInk,
    ),
    CareEntryType.weight || CareEntryType.grooming => (
      icon: icon,
      soft: PetArchiveVisuals.weightSoft,
      ink: PetArchiveVisuals.weightInk,
    ),
    CareEntryType.other => (
      icon: icon,
      soft: PetColors.surfaceMuted,
      ink: PetColors.textSecondary,
    ),
  };
}

/// 快捷记录的类型图标配色：无类型用中性标签，内置项沿用固定类型配色，
/// 约会用日历爱心，自定义类型统一用默认标签图标。
CareTypeVisual careQuickTypeVisual(String? quickTypeId) {
  if (quickTypeId == null || quickTypeId == careQuickTypeNoneId) {
    return (
      icon: LucideIcons.tag,
      soft: PetColors.surfaceMuted,
      ink: PetColors.textSecondary,
    );
  }
  if (quickTypeId == careQuickTypeDateId) {
    return (
      icon: LucideIcons.calendarHeart,
      soft: PetArchiveVisuals.dateSoft,
      ink: PetArchiveVisuals.dateInk,
    );
  }
  final builtin = CareEntryType.fromWireName(quickTypeId);
  if (builtin != null) return careTypeVisual(builtin);
  return (
    icon: LucideIcons.tag,
    soft: PetArchiveVisuals.customTypeSoft,
    ink: PetArchiveVisuals.customTypeInk,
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
  const CareTypeBadge({required this.type, this.quickTypeId, super.key});

  final CareEntryType type;
  final String? quickTypeId;

  @override
  Widget build(BuildContext context) {
    final visual = quickTypeId == null
        ? careTypeVisual(type)
        : careQuickTypeVisual(quickTypeId);
    return Container(
      width: PetArchiveCalendarStyle.tileAvatar,
      height: PetArchiveCalendarStyle.tileAvatar,
      decoration: BoxDecoration(
        color: visual.soft,
        borderRadius: BorderRadius.circular(PetRadius.sm),
      ),
      child: Icon(
        visual.icon,
        size: PetArchiveCalendarStyle.icon,
        color: visual.ink,
      ),
    );
  }
}

class CareEntryTile extends StatelessWidget {
  const CareEntryTile({
    required this.entry,
    required this.messages,
    required this.onTap,
    this.petLabel,
    this.showDate = true,
    this.showChevron = true,
    super.key,
  });

  final CareEntry entry;
  final PetArchiveCalendarMessages messages;
  final VoidCallback onTap;
  final String? petLabel;
  final bool showDate;
  final bool showChevron;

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
    final metaParts = <String>[
      if (petLabel != null && petLabel!.trim().isNotEmpty) petLabel!.trim(),
      messages.entryTypeLabel(entry),
      if (when.isNotEmpty) when,
    ];
    final meta = metaParts.join(' · ');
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
              CareTypeBadge(type: entry.type, quickTypeId: entry.quickTypeId),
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
              if (showChevron) ...[
                const SizedBox(width: PetArchiveCalendarStyle.tightGap),
                const Icon(
                  LucideIcons.chevronRight,
                  size: PetArchiveCalendarStyle.icon,
                  color: PetColors.textTertiary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 宠物多选标签里的「家里的小事」。
class CarePetNoneChoice extends StatelessWidget {
  const CarePetNoneChoice({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.sm,
        feedback: PetPressFeedback.subtle,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.quickPetChipMinHeight,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: PetArchiveCalendarStyle.smallGap,
          ),
          decoration: PetArchiveCalendarStyle.fieldDecoration(
            color: selected ? PetColors.peach : PetColors.surface,
            border: selected ? PetColors.coral : PetColors.surfaceBorder,
            radius: PetRadius.sm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.house,
                size: PetArchiveCalendarStyle.iconSmall,
                color: selected ? PetColors.coralDeep : PetColors.textSecondary,
              ),
              const SizedBox(width: PetArchiveCalendarStyle.tightGap),
              ExcludeSemantics(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PetTypography.caption.copyWith(
                    color: selected
                        ? PetColors.coralDeep
                        : PetColors.textSecondary,
                    fontWeight: selected
                        ? PetTextWeight.bold
                        : PetTextWeight.medium,
                  ),
                ),
              ),
              if (selected) ...[
                const SizedBox(width: PetArchiveCalendarStyle.tinyGap),
                const Icon(
                  LucideIcons.circleCheck,
                  size: PetArchiveCalendarStyle.iconSmall,
                  color: PetColors.coralDeep,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 可勾选的宠物标签：零只、一只、多只都可以。
class CarePetChoiceChip extends StatelessWidget {
  const CarePetChoiceChip({
    required this.pet,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final HomePet pet;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: pet.name,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.sm,
        feedback: PetPressFeedback.subtle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.quickPetChipMinHeight,
            maxWidth: PetArchiveCalendarStyle.quickPetChipMaxWidth,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: PetArchiveCalendarStyle.smallGap,
            ),
            decoration: PetArchiveCalendarStyle.fieldDecoration(
              color: selected ? PetColors.peach : PetColors.surface,
              border: selected ? PetColors.coral : PetColors.surfaceBorder,
              radius: PetRadius.sm,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PetRowAvatar(
                  size: PetArchiveCalendarStyle.quickPetAvatarSize,
                  asset: carePetAvatarAsset(pet),
                  networkUrl: pet.avatarUrl,
                  paw: pet.species == HomePetSpecies.unknown,
                ),
                const SizedBox(width: PetArchiveCalendarStyle.tightGap),
                Flexible(
                  child: ExcludeSemantics(
                    child: Text(
                      pet.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PetTypography.caption.copyWith(
                        color: selected
                            ? PetColors.coralDeep
                            : PetColors.textSecondary,
                        fontWeight: selected
                            ? PetTextWeight.bold
                            : PetTextWeight.medium,
                      ),
                    ),
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: PetArchiveCalendarStyle.tinyGap),
                  const Icon(
                    LucideIcons.circleCheck,
                    size: PetArchiveCalendarStyle.iconSmall,
                    color: PetColors.coralDeep,
                  ),
                ],
              ],
            ),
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
