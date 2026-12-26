import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../app/providers/pet_archive_calendar_providers.dart';
import '../data/pet_sex.dart';
import '../home/home_models.dart';
import '../pet_archive_calendar/care_archive_actions.dart';
import '../pet_archive_calendar/care_archive_messages.dart';
import '../pet_archive_calendar/care_archive_models.dart';
import '../pet_archive_calendar/care_archive_queries.dart';
import '../pet_archive_calendar/widgets/care_page_widgets.dart';
import '../pet_archive_calendar/widgets/pet_archive_detail_frame.dart';
import '../pet_archive_calendar/widgets/pet_identity_card.dart';
import '../theme/pet_archive_calendar_tokens.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_flat_button.dart';
import '../widgets/pet_pressable.dart';
import 'care_module_page.dart';
import 'profile_page.dart';

/// 身份卡详情：8 个字段、绝育扩展信息与编辑入口。
class PetIdentityDetailPage extends ConsumerWidget {
  const PetIdentityDetailPage({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final homeMessages = ref.watch(homeMessagesProvider);
    final pets = ref.watch(homePetsProvider);
    HomePet? pet;
    for (final item in pets) {
      if (item.petId == petId) {
        pet = item;
        break;
      }
    }
    if (pet == null) {
      return PetArchiveDetailFrame(
        title: messages.identityTitle,
        messages: homeMessages,
        child: Center(
          child: Padding(
            padding: PetArchiveCalendarStyle.pagePadding,
            child: CareEmptyState(
              icon: LucideIcons.pawPrint,
              title: messages.addPetTitle,
              hint: messages.addPetHint,
            ),
          ),
        ),
      );
    }
    final state = ref.watch(careArchiveProvider);
    final today = ref.watch(careTodayProvider);
    final Widget body;
    if (state.phase == CareArchivePhase.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (state.phase == CareArchivePhase.error) {
      body = Center(
        child: Padding(
          padding: PetArchiveCalendarStyle.pagePadding,
          child: CareEmptyState(
            icon: LucideIcons.circleAlert,
            title: messages.loadFailed,
            hint: messages.localOnlyNote,
            actionLabel: messages.retry,
            onAction: () =>
                unawaited(ref.read(careArchiveProvider.notifier).retry()),
          ),
        ),
      );
    } else {
      body = _IdentityDetailBody(pet: pet, data: state.value, today: today);
    }
    return PetArchiveDetailFrame(
      title: messages.identityTitle,
      messages: homeMessages,
      child: body,
    );
  }
}

class _IdentityDetailBody extends ConsumerWidget {
  const _IdentityDetailBody({
    required this.pet,
    required this.data,
    required this.today,
  });

  final HomePet pet;
  final CareArchiveData data;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final neuter = data.neuters[pet.petId] ?? PetNeuterInfo.unknown;
    final weight = latestWeightEntry(data.entries, pet.petId);
    final weightLabel = weight?.details.weightKg != null
        ? messages.weightValue(weight!.details.weightKg!)
        : pet.weightKg != null
        ? '${messages.weightValue(pet.weightKg!)} · ${messages.profileWeightTag}'
        : messages.weightUnrecorded;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        PetArchiveVisuals.archivePageGutter,
        PetArchiveCalendarStyle.smallGap,
        PetArchiveVisuals.archivePageGutter,
        bottom + PetArchiveCalendarStyle.sectionGap,
      ),
      children: [
        PetIdentityCard(
          pet: pet,
          messages: messages,
          neuter: neuter,
          today: today,
        ),
        const SizedBox(height: PetArchiveCalendarStyle.blockGap),
        Semantics(
          header: true,
          child: Text(
            messages.identityDetailsTitle,
            style: PetTypography.section,
          ),
        ),
        const SizedBox(height: PetArchiveCalendarStyle.smallGap),
        Container(
          padding: PetArchiveCalendarStyle.cardPadding,
          decoration: PetArchiveVisuals.healthCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _IdentityDetailRow(
                label: messages.identityPhotoLabel,
                value: messages.identityPhotoValue,
              ),
              _IdentityDetailRow(
                label: messages.identityNameLabel,
                value: pet.name,
              ),
              _IdentityDetailRow(
                label: messages.identitySpeciesBreedLabel,
                value: careSpeciesBreedLabel(pet, messages),
                onAdd:
                    pet.species == HomePetSpecies.unknown ||
                        (pet.breed?.trim().isEmpty ?? true)
                    ? () => _editBaseProfile(context, ref, pet)
                    : null,
                addLabel: messages.missingFieldAction,
              ),
              _IdentityDetailRow(
                label: messages.identitySexLabel,
                value: careSexLabel(pet.sex, messages),
                onAdd: pet.sex == PetSex.unknown
                    ? () => _editBaseProfile(context, ref, pet)
                    : null,
                addLabel: messages.missingFieldAction,
              ),
              _IdentityDetailRow(
                label: messages.identityBirthdayLabel,
                value: messages.birthdayLabel(pet.birthDate, today),
                onAdd: pet.birthDate == null
                    ? () => _editBaseProfile(context, ref, pet)
                    : null,
                addLabel: messages.missingFieldAction,
              ),
              _IdentityDetailRow(
                label: messages.identityNeuterLabel,
                value: messages.neuterStatusLabel(neuter.status),
                onAdd: () => _editNeuter(context, ref, pet, neuter, messages),
                addLabel: messages.edit,
              ),
              if (neuter.status == CareNeuterStatus.yes)
                _IdentityDetailRow(
                  label: messages.neuterDateLabel,
                  value: neuter.date == null
                      ? messages.noNeuterDate
                      : messages.dateFull(neuter.date!),
                ),
              _IdentityDetailRow(
                label: messages.identityWeightLabel,
                value: weightLabel,
                onTap: () => _openWeightModule(context, pet),
                trailing: const Icon(
                  LucideIcons.chevronRight,
                  size: PetArchiveCalendarStyle.iconSmall,
                  color: PetColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: PetArchiveCalendarStyle.blockGap),
        PetFlatButton(
          label: messages.identityEditAction,
          onTap: () => _editBaseProfile(context, ref, pet),
          expand: true,
          icon: const Icon(
            LucideIcons.pencil,
            size: PetArchiveCalendarStyle.iconSmall,
            color: PetColors.onCoral,
          ),
        ),
        const SizedBox(height: PetArchiveCalendarStyle.smallGap),
        PetFlatButton(
          label: messages.identityNeuterEditAction,
          onTap: () => _editNeuter(context, ref, pet, neuter, messages),
          tone: PetFlatButtonTone.secondary,
          expand: true,
        ),
        const SizedBox(height: PetArchiveCalendarStyle.blockGap),
        CareLocalOnlyNote(messages: messages),
      ],
    );
  }

  Future<void> _editBaseProfile(
    BuildContext context,
    WidgetRef ref,
    HomePet pet,
  ) async {
    selectCarePet(ref, pet);
    await Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => ProfilePage(
          openPetDetail: true,
          hidePetDetailWeight: true,
          homePets: List<HomePet>.of(ref.read(homePetsProvider)),
        ),
      ),
    );
  }

  Future<void> _editNeuter(
    BuildContext context,
    WidgetRef ref,
    HomePet pet,
    PetNeuterInfo neuter,
    PetArchiveCalendarMessages messages,
  ) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      barrierColor: PetColors.modalScrim,
      builder: (_) => _NeuterSheet(petId: pet.petId, initial: neuter),
    );
    if (saved == true && context.mounted) {
      showFurballToast(context, message: messages.identitySaved);
    }
  }

  void _openWeightModule(BuildContext context, HomePet pet) {
    Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) =>
            CareModulePage(petId: pet.petId, type: CareEntryType.weight),
      ),
    );
  }
}

class _IdentityDetailRow extends StatelessWidget {
  const _IdentityDetailRow({
    required this.label,
    required this.value,
    this.onAdd,
    this.addLabel,
    this.onTap,
    this.trailing,
  });

  final String label;
  final String value;
  final VoidCallback? onAdd;
  final String? addLabel;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final content = ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: PetArchiveCalendarStyle.touchTarget,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: PetArchiveCalendarStyle.smallGap,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: PetArchiveCalendarStyle.identityDetailLabelWidth,
              child: Text(
                label,
                style: PetTypography.caption.copyWith(
                  color: PetColors.textTertiary,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: PetArchiveCalendarStyle.fieldValueStyle,
              ),
            ),
            if (onAdd != null) ...[
              const SizedBox(width: PetArchiveCalendarStyle.tightGap),
              PetPressable(
                onTap: onAdd,
                borderRadius: PetRadius.control,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: PetArchiveCalendarStyle.touchTarget,
                    minWidth: PetArchiveCalendarStyle.touchTarget,
                  ),
                  child: Center(
                    child: Text(
                      addLabel ?? '',
                      style: PetArchiveCalendarStyle.sectionActionStyle,
                    ),
                  ),
                ),
              ),
            ],
            ?trailing,
          ],
        ),
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      button: true,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.control,
        child: content,
      ),
    );
  }
}

class _NeuterSheet extends ConsumerStatefulWidget {
  const _NeuterSheet({required this.petId, required this.initial});

  final String petId;
  final PetNeuterInfo initial;

  @override
  ConsumerState<_NeuterSheet> createState() => _NeuterSheetState();
}

class _NeuterSheetState extends ConsumerState<_NeuterSheet> {
  late CareNeuterStatus _status;
  DateTime? _date;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _status = widget.initial.status;
    _date = widget.initial.date;
  }

  Future<void> _pickDate(PetArchiveCalendarMessages messages) async {
    final today = ref.read(careTodayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      firstDate: DateTime(2000),
      lastDate: today,
      helpText: messages.neuterDateLabel,
      cancelText: messages.cancel,
      confirmText: messages.confirm,
    );
    if (picked != null && mounted) {
      setState(() => _date = dateOnly(picked));
    }
  }

  Future<void> _save(PetArchiveCalendarMessages messages) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final saved = await ref
        .read(careArchiveProvider.notifier)
        .setNeuter(
          petId: widget.petId,
          status: _status,
          date: _status == CareNeuterStatus.yes ? _date : null,
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (saved) {
      Navigator.of(context).pop(true);
    } else {
      showFurballToast(context, message: messages.saveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: PetBottomSheetSurface(
            padding: EdgeInsets.fromLTRB(
              PetArchiveCalendarStyle.pageGutter,
              PetArchiveCalendarStyle.smallGap,
              PetArchiveCalendarStyle.pageGutter,
              PetArchiveCalendarStyle.blockGap + bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          messages.neuterSheetTitle,
                          style: PetTypography.section,
                        ),
                      ),
                      Semantics(
                        button: true,
                        label: messages.close,
                        child: PetPressable(
                          onTap: () => Navigator.of(context).pop(),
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
                  Text(messages.neuterSheetHint, style: PetTypography.caption),
                  const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                  Row(
                    children: [
                      for (final status in CareNeuterStatus.values) ...[
                        if (status != CareNeuterStatus.values.first)
                          const SizedBox(
                            width: PetArchiveCalendarStyle.smallGap,
                          ),
                        Expanded(
                          child: PetPressable(
                            onTap: () => setState(() {
                              _status = status;
                              if (status != CareNeuterStatus.yes) _date = null;
                            }),
                            borderRadius: PetArchiveCalendarStyle.fieldRadius,
                            semanticLabel: messages.neuterStatusLabel(status),
                            child: Container(
                              constraints: const BoxConstraints(
                                minHeight: PetArchiveCalendarStyle.touchTarget,
                              ),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                horizontal: PetArchiveCalendarStyle.tightGap,
                              ),
                              decoration:
                                  PetArchiveCalendarStyle.fieldDecoration(
                                    color: _status == status
                                        ? PetColors.peach
                                        : PetColors.surface,
                                    border: _status == status
                                        ? PetColors.coral
                                        : PetColors.surfaceBorder,
                                  ),
                              child: Text(
                                messages.neuterStatusLabel(status),
                                textAlign: TextAlign.center,
                                style: PetTypography.label.copyWith(
                                  color: _status == status
                                      ? PetColors.coralDeep
                                      : PetColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (_status == CareNeuterStatus.yes) ...[
                    const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                    Text(messages.neuterDateLabel, style: PetTypography.label),
                    const SizedBox(height: PetArchiveCalendarStyle.smallGap),
                    Row(
                      children: [
                        Expanded(
                          child: PetFlatButton(
                            label: _date == null
                                ? messages.noNeuterDate
                                : messages.dateFull(_date!),
                            onTap: () => _pickDate(messages),
                            tone: PetFlatButtonTone.secondary,
                            height: PetArchiveCalendarStyle.touchTarget,
                            expand: true,
                          ),
                        ),
                        if (_date != null) ...[
                          const SizedBox(
                            width: PetArchiveCalendarStyle.smallGap,
                          ),
                          PetPressable(
                            onTap: () => setState(() => _date = null),
                            borderRadius: PetRadius.control,
                            semanticLabel: messages.clearNeuterDate,
                            child: const SizedBox.square(
                              dimension: PetArchiveCalendarStyle.touchTarget,
                              child: Icon(
                                LucideIcons.x,
                                size: PetArchiveCalendarStyle.icon,
                                color: PetColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                  const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                  PetFlatButton(
                    label: messages.save,
                    onTap: _submitting ? null : () => _save(messages),
                    loading: _submitting,
                    expand: true,
                    height: PetSizes.controlLarge,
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
