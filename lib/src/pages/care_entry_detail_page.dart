import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../app/providers/pet_archive_calendar_providers.dart';
import '../home/home_models.dart';
import '../pet_archive_calendar/care_archive_messages.dart';
import '../pet_archive_calendar/care_archive_models.dart';
import '../pet_archive_calendar/care_archive_queries.dart';
import '../pet_archive_calendar/widgets/care_page_widgets.dart';
import '../pet_archive_calendar/widgets/care_photo_view.dart';
import '../theme/pet_archive_calendar_tokens.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/furball_confirm_dialog.dart';
import '../widgets/furball_toast.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_flat_button.dart';
import '../widgets/pet_row_avatar.dart';
import 'care_calendar_page.dart';
import 'care_entry_form_page.dart';

/// 照护事项详情：档案记录与日历事项共用这一页、同一条数据。
class CareEntryDetailPage extends ConsumerWidget {
  const CareEntryDetailPage({required this.entryId, super.key});

  final String entryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final homeMessages = ref.watch(homeMessagesProvider);
    final state = ref.watch(careArchiveProvider);
    final today = ref.watch(careTodayProvider);
    final entry = state.value.entryById(entryId);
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
    } else if (entry == null) {
      body = _MissingEntry(
        messages: messages,
        onBack: () => Navigator.of(context).pop(),
      );
    } else {
      final pets = <HomePet>[
        for (final item in ref.watch(homePetsProvider))
          if (entry.petIds.contains(item.petId)) item,
      ];
      body = _DetailBody(
        entry: entry,
        pets: pets,
        data: state.value,
        today: today,
        messages: messages,
      );
    }
    return HomeDetailFrame(
      title: messages.detailTitle,
      messages: homeMessages,
      child: body,
    );
  }
}

class _MissingEntry extends StatelessWidget {
  const _MissingEntry({required this.messages, required this.onBack});

  final PetArchiveCalendarMessages messages;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: PetArchiveCalendarStyle.pagePadding,
        child: CareEmptyState(
          icon: LucideIcons.calendarX,
          title: messages.entryNotFound,
          hint: messages.localOnlyNote,
          actionLabel: messages.close,
          onAction: onBack,
        ),
      ),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({
    required this.entry,
    required this.pets,
    required this.data,
    required this.today,
    required this.messages,
  });

  final CareEntry entry;
  final List<HomePet> pets;
  final CareArchiveData data;
  final DateTime today;
  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final series = data.seriesById(entry.seriesId);
    final date = entry.displayDate;
    final isPlanned = entry.state == CareEntryState.planned;
    final isCompleted = entry.state == CareEntryState.completed;
    final hasPendingReminders =
        isPlanned && hasActiveReminders(<CareEntry>[entry], null);
    final photo = entry.details.photoPath?.trim() ?? '';
    return ListView(
      padding: EdgeInsets.fromLTRB(
        PetArchiveCalendarStyle.pageGutter,
        PetArchiveCalendarStyle.smallGap,
        PetArchiveCalendarStyle.pageGutter,
        bottom + PetArchiveCalendarStyle.sectionGap,
      ),
      children: [
        _EntryPetsRow(entry: entry, pets: pets, messages: messages),
        const SizedBox(height: PetArchiveCalendarStyle.blockGap),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CareTypeBadge(type: entry.type, quickTypeId: entry.quickTypeId),
            const SizedBox(width: PetArchiveCalendarStyle.smallGap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    messages.entryTypeLabel(entry),
                    style: PetTypography.caption,
                  ),
                  const SizedBox(height: PetArchiveCalendarStyle.tightGap),
                  Text(
                    messages.entryTitle(entry),
                    style: PetTypography.pageTitle,
                  ),
                ],
              ),
            ),
            const SizedBox(width: PetArchiveCalendarStyle.smallGap),
            careEntryStatusChip(entry, messages, today),
          ],
        ),
        if (isCompleted && entry.cameFromAppointment) ...[
          const SizedBox(height: PetArchiveCalendarStyle.smallGap),
          _SourceChip(
            label: messages.sourceAppointmentLabel(entry.plannedDate!),
          ),
        ],
        const SizedBox(height: PetArchiveCalendarStyle.blockGap),
        _DetailSection(
          children: [
            _DetailValueRow(
              label: messages.fieldLabelForDetail(
                isPlanned ? messages.planDateLabel : messages.recordDateLabel,
              ),
              value: date == null
                  ? messages.notFilled
                  : messages.dateTimeFull(date, entry.displayMinutes),
            ),
            if (entry.cameFromAppointment &&
                entry.plannedDate != null &&
                isCompleted)
              _DetailValueRow(
                label: messages.fieldLabelForDetail(messages.planDateLabel),
                value: messages.dateTimeFull(
                  entry.plannedDate!,
                  entry.plannedMinutes,
                ),
              ),
            if (isPlanned) ...[
              _DetailValueRow(
                label: messages.fieldLabelForDetail(messages.timeLabelText),
                value: entry.plannedMinutes == null
                    ? messages.allDay
                    : messages.timeLabel(entry.plannedMinutes!),
              ),
              if (entry.details.location.trim().isNotEmpty)
                _DetailValueRow(
                  label: messages.fieldLabelForDetail(messages.locationLabel),
                  value: entry.details.location.trim(),
                ),
            ],
            ..._healthOrExtraRows(entry, messages),
          ],
        ),
        if (photo.isNotEmpty) ...[
          const SizedBox(height: PetArchiveCalendarStyle.blockGap),
          CarePhotoView(path: photo, messages: messages),
        ],
        if (isPlanned) ...[
          const SizedBox(height: PetArchiveCalendarStyle.blockGap),
          _DetailSection(
            title: messages.reminderTitle,
            children: [
              Text(
                messages.reminderSummary(
                  entry.remindersEnabled,
                  entry.reminderMinutesBefore,
                ),
                style: PetTypography.body,
              ),
              if (entry.remindersEnabled && entry.plannedMinutes == null) ...[
                const SizedBox(height: PetArchiveCalendarStyle.tightGap),
                Text(messages.reminderNoTimeNote, style: PetTypography.caption),
              ],
            ],
          ),
          CareNotificationStatusBanner(
            hasPendingReminders: hasPendingReminders,
          ),
        ],
        if (series != null) ...[
          const SizedBox(height: PetArchiveCalendarStyle.blockGap),
          _DetailSection(
            title: messages.repeatTitle,
            children: [
              Text(
                messages.seriesRepeatSummary(series),
                style: PetTypography.body,
              ),
              if (isPlanned) ...[
                const SizedBox(height: PetArchiveCalendarStyle.tightGap),
                Text(
                  messages.seriesEditScopeHint,
                  style: PetTypography.caption,
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: PetArchiveCalendarStyle.blockGap),
        if (isPlanned) ..._plannedActions(context, ref),
        if (isCompleted) ..._completedActions(context, ref),
      ],
    );
  }

  List<Widget> _healthOrExtraRows(
    CareEntry entry,
    PetArchiveCalendarMessages messages,
  ) {
    final d = entry.details;
    final rows = <Widget>[];
    void add(String label, String value) {
      if (value.trim().isEmpty) return;
      rows.add(
        _DetailValueRow(
          label: messages.fieldLabelForDetail(label),
          value: value.trim(),
        ),
      );
    }

    add(messages.customTitleLabel, d.customTitle);
    if (entry.state == CareEntryState.completed && entry.type.isHealth) {
      switch (entry.type) {
        case CareEntryType.vaccine:
          add(messages.vaccineNameLabel, d.vaccineName);
          add(messages.doseNumberLabel, d.doseNumber);
          add(messages.clinicLabel, d.clinic);
          add(messages.batchNumberLabel, d.batchNumber);
        case CareEntryType.deworming:
          if (d.dewormingKind != null) {
            add(
              messages.dewormingKindLabelText,
              messages.dewormingKindLabel(d.dewormingKind!),
            );
          }
          add(messages.medicineNameLabel, d.medicineName);
          add(messages.dosageLabel, d.dosage);
        case CareEntryType.medical:
          add(messages.clinicLabel, d.clinic);
          add(messages.doctorLabel, d.doctor);
          add(messages.complaintLabel, d.complaint);
          add(messages.diagnosisLabel, d.diagnosis);
          add(messages.prescriptionLabel, d.prescription);
          if (d.cost != null) {
            add(messages.costLabel, messages.costValue(d.cost!));
          }
        case CareEntryType.medication:
          add(messages.medicineNameLabel, d.medicineName);
          add(messages.dosageLabel, d.dosage);
          add(messages.usageLabel, d.usage);
          if (d.medicationEndDate != null) {
            add(
              messages.medicationEndDateLabel,
              messages.dateFull(d.medicationEndDate!),
            );
          }
        case CareEntryType.weight:
          if (d.weightKg != null) {
            add(messages.weightLabelText, messages.weightValue(d.weightKg!));
          }
        case CareEntryType.grooming:
        case CareEntryType.other:
          break;
      }
    } else if (entry.type == CareEntryType.grooming && d.groomingKind != null) {
      add(
        messages.groomingKindLabelText,
        messages.groomingKindLabel(d.groomingKind!),
      );
    }
    add(messages.noteLabel, d.note);
    return rows;
  }

  List<Widget> _plannedActions(BuildContext context, WidgetRef ref) {
    final series = data.seriesById(entry.seriesId);
    final isSeries = series != null;
    return [
      PetFlatButton(
        label: messages.markCompleteAction,
        onTap: () => _openForm(context, complete: true),
        expand: true,
        height: PetSizes.controlLarge,
      ),
      const SizedBox(height: PetArchiveCalendarStyle.smallGap),
      if (!isSeries || series.active) ...[
        PetFlatButton(
          label: isSeries
              ? messages.editSeriesAction
              : messages.editAppointmentAction,
          onTap: () => _openForm(context, complete: false),
          tone: PetFlatButtonTone.secondary,
          expand: true,
          height: PetArchiveCalendarStyle.touchTarget,
        ),
        const SizedBox(height: PetArchiveCalendarStyle.smallGap),
      ],
      if (isSeries) ...[
        PetFlatButton(
          label: messages.skipOccurrenceAction,
          onTap: () => _skipOccurrence(context, ref),
          tone: PetFlatButtonTone.soft,
          expand: true,
          height: PetArchiveCalendarStyle.touchTarget,
        ),
        if (series.active) ...[
          const SizedBox(height: PetArchiveCalendarStyle.smallGap),
          PetFlatButton(
            label: messages.endRepeatAction,
            onTap: () => _endRepeat(context, ref),
            tone: PetFlatButtonTone.soft,
            expand: true,
            height: PetArchiveCalendarStyle.touchTarget,
          ),
        ],
      ] else ...[
        PetFlatButton(
          label: messages.cancelAppointmentAction,
          onTap: () => _cancelAppointment(context, ref),
          tone: PetFlatButtonTone.dangerGhost,
          expand: true,
          height: PetArchiveCalendarStyle.touchTarget,
        ),
      ],
      const SizedBox(height: PetArchiveCalendarStyle.smallGap),
      PetFlatButton(
        label: isSeries
            ? messages.deleteSeriesAction
            : messages.deleteAppointmentAction,
        onTap: () => _delete(context, ref, series: series),
        tone: PetFlatButtonTone.dangerGhost,
        expand: true,
        height: PetArchiveCalendarStyle.touchTarget,
      ),
    ];
  }

  List<Widget> _completedActions(BuildContext context, WidgetRef ref) {
    return [
      PetFlatButton(
        label: messages.editRecordAction,
        onTap: () => _openForm(context, complete: false),
        expand: true,
        height: PetSizes.controlLarge,
      ),
      const SizedBox(height: PetArchiveCalendarStyle.smallGap),
      PetFlatButton(
        label: messages.viewInCalendar,
        onTap: () => _openInCalendar(context),
        tone: PetFlatButtonTone.secondary,
        expand: true,
        height: PetArchiveCalendarStyle.touchTarget,
      ),
      const SizedBox(height: PetArchiveCalendarStyle.smallGap),
      if (entry.type.isHealth) ...[
        PetFlatButton(
          label: messages.bookInCalendar,
          onTap: () => _bookAgain(context),
          tone: PetFlatButtonTone.soft,
          expand: true,
          height: PetArchiveCalendarStyle.touchTarget,
        ),
        const SizedBox(height: PetArchiveCalendarStyle.smallGap),
      ],
      PetFlatButton(
        label: messages.deleteRecordAction,
        onTap: () => _delete(context, ref, series: null),
        tone: PetFlatButtonTone.dangerGhost,
        expand: true,
        height: PetArchiveCalendarStyle.touchTarget,
      ),
    ];
  }

  void _openForm(BuildContext context, {required bool complete}) {
    Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) =>
            CareEntryFormPage(entryId: entry.id, completePlanned: complete),
      ),
    );
  }

  void _openInCalendar(BuildContext context) {
    final date = entry.displayDate;
    Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => CareCalendarPage(initialDate: date),
      ),
    );
  }

  void _bookAgain(BuildContext context) {
    Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => CareEntryFormPage(
          petId: entry.petId,
          initialType: entry.type,
          startAsAppointment: true,
        ),
      ),
    );
  }

  Future<void> _skipOccurrence(BuildContext context, WidgetRef ref) async {
    final ok = await showFurballConfirmDialog(
      context,
      title: messages.skipOccurrenceTitle,
      message: messages.skipOccurrenceBody,
      cancelLabel: messages.cancel,
      confirmLabel: messages.skipOccurrenceAction,
    );
    if (!context.mounted || !ok) return;
    final saved = await ref
        .read(careArchiveProvider.notifier)
        .skipOccurrence(entry.id);
    if (!context.mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      showFurballToast(context, message: messages.saveFailed);
    }
  }

  Future<void> _cancelAppointment(BuildContext context, WidgetRef ref) async {
    final ok = await showFurballConfirmDialog(
      context,
      title: messages.cancelAppointmentTitle,
      message: messages.cancelAppointmentBody,
      cancelLabel: messages.cancel,
      confirmLabel: messages.cancelAppointmentAction,
      danger: true,
    );
    if (!context.mounted || !ok) return;
    final saved = await ref
        .read(careArchiveProvider.notifier)
        .cancelAppointment(entry.id);
    if (!context.mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      showFurballToast(context, message: messages.saveFailed);
    }
  }

  Future<void> _endRepeat(BuildContext context, WidgetRef ref) async {
    final ok = await showFurballConfirmDialog(
      context,
      title: messages.endRepeatTitle,
      message: messages.endRepeatBody,
      cancelLabel: messages.cancel,
      confirmLabel: messages.endRepeatAction,
    );
    if (!context.mounted || !ok) return;
    final saved = await ref
        .read(careArchiveProvider.notifier)
        .endRepeatFromOccurrence(entry.id);
    if (!context.mounted) return;
    if (saved) {
      showFurballToast(context, message: messages.repeatEndedToast);
    } else {
      showFurballToast(context, message: messages.saveFailed);
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref, {
    required CareSeries? series,
  }) async {
    final deletingSeries =
        series != null && entry.state == CareEntryState.planned;
    final ok = await showFurballConfirmDialog(
      context,
      title: deletingSeries
          ? messages.deleteSeriesTitle
          : entry.state == CareEntryState.completed
          ? messages.deleteRecordTitle
          : messages.deleteAppointmentTitle,
      message: deletingSeries
          ? messages.deleteSeriesBody
          : entry.state == CareEntryState.completed
          ? messages.deleteRecordBody
          : messages.deleteAppointmentBody,
      cancelLabel: messages.cancel,
      confirmLabel: deletingSeries
          ? messages.deleteSeriesAction
          : messages.delete,
      danger: true,
    );
    if (!context.mounted || !ok) return;
    final saved = deletingSeries
        ? await ref.read(careArchiveProvider.notifier).deleteSeries(series.id)
        : await ref.read(careArchiveProvider.notifier).deleteEntry(entry.id);
    if (!context.mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      showFurballToast(context, message: messages.saveFailed);
    }
  }
}

class _EntryPetsRow extends StatelessWidget {
  const _EntryPetsRow({
    required this.entry,
    required this.pets,
    required this.messages,
  });

  final CareEntry entry;
  final List<HomePet> pets;
  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context) {
    final label = careEntryPetLabel(entry, pets, messages);
    if (pets.isEmpty) {
      return Semantics(
        label: '${messages.assigneeLabel}，$label',
        child: Align(
          alignment: Alignment.centerLeft,
          child: _PetContextChipShell(icon: LucideIcons.house, label: label),
        ),
      );
    }
    return Semantics(
      label:
          '${messages.assigneeLabel}，${messages.joinNames(pets.map((pet) => pet.name))}',
      child: ExcludeSemantics(
        child: Wrap(
          spacing: PetArchiveCalendarStyle.smallGap,
          runSpacing: PetArchiveCalendarStyle.smallGap,
          children: [for (final pet in pets) _PetContextChip(pet: pet)],
        ),
      ),
    );
  }
}

class _PetContextChip extends StatelessWidget {
  const _PetContextChip({required this.pet});

  final HomePet pet;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: PetArchiveCalendarStyle.petContextChipMaxWidth,
      ),
      child: Container(
        constraints: const BoxConstraints(
          minHeight: PetArchiveCalendarStyle.touchTarget,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: PetArchiveCalendarStyle.smallGap,
          vertical: PetArchiveCalendarStyle.tinyGap,
        ),
        decoration: PetArchiveCalendarStyle.fieldDecoration(
          color: PetColors.surface,
          radius: PetRadius.round,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PetRowAvatar(
              size: PetArchiveCalendarStyle.petContextAvatarSize,
              asset: carePetAvatarAsset(pet),
              networkUrl: pet.avatarUrl,
              paw: pet.species == HomePetSpecies.unknown,
            ),
            const SizedBox(width: PetArchiveCalendarStyle.tightGap),
            Flexible(
              child: Text(
                pet.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PetTypography.label.copyWith(
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PetContextChipShell extends StatelessWidget {
  const _PetContextChipShell({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(
        minHeight: PetArchiveCalendarStyle.touchTarget,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: PetArchiveCalendarStyle.smallGap,
        vertical: PetArchiveCalendarStyle.tinyGap,
      ),
      decoration: PetArchiveCalendarStyle.fieldDecoration(
        color: PetColors.surface,
        radius: PetRadius.round,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: PetArchiveCalendarStyle.iconSmall,
            color: PetColors.textSecondary,
          ),
          const SizedBox(width: PetArchiveCalendarStyle.tightGap),
          Text(label, style: PetTypography.label),
        ],
      ),
    );
  }
}

class _SourceChip extends StatelessWidget {
  const _SourceChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: PetArchiveCalendarStyle.statusChipPadding,
        decoration: BoxDecoration(
          color: PetColors.peach,
          borderRadius: BorderRadius.circular(
            PetArchiveCalendarStyle.chipRadius,
          ),
        ),
        child: Text(
          label,
          style: PetTypography.caption.copyWith(
            color: PetColors.coralDeep,
            fontWeight: PetTextWeight.medium,
          ),
        ),
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.children, this.title});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: PetArchiveCalendarStyle.cardPadding,
      decoration: PetArchiveCalendarStyle.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(title!, style: PetTypography.cardTitle),
            const SizedBox(height: PetArchiveCalendarStyle.smallGap),
          ],
          ...children,
        ],
      ),
    );
  }
}

class _DetailValueRow extends StatelessWidget {
  const _DetailValueRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: PetArchiveCalendarStyle.tightGap,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: PetArchiveCalendarStyle.detailValueLabelWidth,
            child: Text(
              label,
              style: PetTypography.caption.copyWith(
                color: PetColors.textTertiary,
              ),
            ),
          ),
          Expanded(
            child: Text(value, style: PetArchiveCalendarStyle.fieldValueStyle),
          ),
        ],
      ),
    );
  }
}
