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
import '../pet_archive_calendar/widgets/care_weight_chart.dart';
import '../theme/pet_archive_calendar_tokens.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/furball_toast.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_flat_button.dart';
import '../widgets/pet_row_avatar.dart';
import 'care_entry_detail_page.dart';
import 'care_entry_form_page.dart';

/// 五类健康档案模块的记录列表页；体重模块带折线图与「比上次」。
class CareModulePage extends ConsumerWidget {
  const CareModulePage({required this.petId, required this.type, super.key});

  final String petId;
  final CareEntryType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    assert(type.isHealth);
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
      return HomeDetailFrame(
        title: messages.moduleTitle(type),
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
      body = _ModuleBody(
        pet: pet,
        type: type,
        data: state.value,
        messages: messages,
      );
    }
    return HomeDetailFrame(
      title: messages.moduleTitle(type),
      messages: homeMessages,
      child: body,
    );
  }
}

class _ModuleBody extends ConsumerWidget {
  const _ModuleBody({
    required this.pet,
    required this.type,
    required this.data,
    required this.messages,
  });

  final HomePet pet;
  final CareEntryType type;
  final CareArchiveData data;
  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ascending = weightEntriesAscending(data.entries, pet.petId);
    final records = completedHealthEntries(
      data.entries,
      petId: pet.petId,
      type: type,
    );
    final bottom = MediaQuery.paddingOf(context).bottom;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            PetArchiveCalendarStyle.pageGutter,
            PetArchiveCalendarStyle.smallGap,
            PetArchiveCalendarStyle.pageGutter,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PetLine(pet: pet, messages: messages),
                const SizedBox(height: PetArchiveCalendarStyle.smallGap),
                CareLocalOnlyNote(messages: messages),
                const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                if (hasActiveReminders(data.entries, pet.petId))
                  const CareNotificationStatusBanner(hasPendingReminders: true),
                _ModuleActions(pet: pet, type: type, messages: messages),
                if (type == CareEntryType.weight && ascending.isNotEmpty) ...[
                  const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                  _WeightSummary(entries: ascending, messages: messages),
                  const SizedBox(height: PetArchiveCalendarStyle.smallGap),
                  Container(
                    padding: PetArchiveCalendarStyle.compactCardPadding,
                    decoration: PetArchiveCalendarStyle.cardDecoration(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          messages.moduleWeightTrendTitle,
                          style: PetTypography.cardTitle,
                        ),
                        const SizedBox(
                          height: PetArchiveCalendarStyle.smallGap,
                        ),
                        CareWeightChart(entries: ascending, messages: messages),
                      ],
                    ),
                  ),
                ],
                if (records.isNotEmpty) ...[
                  const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                  CareSectionHeader(title: messages.moduleRecordsTitle),
                ] else ...[
                  const SizedBox(height: PetArchiveCalendarStyle.blockGap),
                ],
              ],
            ),
          ),
        ),
        if (records.isEmpty)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              PetArchiveCalendarStyle.pageGutter,
              0,
              PetArchiveCalendarStyle.pageGutter,
              bottom + PetArchiveCalendarStyle.sectionGap,
            ),
            sliver: SliverToBoxAdapter(
              child: CareEmptyState(
                icon: careEntryTypeIcon(type),
                title: messages.moduleEmptyTitle(type),
                hint: messages.moduleEmptyHint(type),
                actionLabel: messages.recordOne,
                onAction: () => _openForm(context, asAppointment: false),
              ),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              PetArchiveCalendarStyle.pageGutter,
              0,
              PetArchiveCalendarStyle.pageGutter,
              bottom + PetArchiveCalendarStyle.sectionGap,
            ),
            sliver: SliverList.builder(
              itemCount: records.length,
              itemBuilder: (context, index) {
                final entry = records[index];
                return Padding(
                  padding: const EdgeInsets.only(
                    bottom: PetArchiveCalendarStyle.smallGap,
                  ),
                  child: CareEntryTile(
                    entry: entry,
                    messages: messages,
                    onTap: () => _openDetail(context, ref, entry),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  void _openForm(BuildContext context, {required bool asAppointment}) {
    Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => CareEntryFormPage(
          petId: pet.petId,
          initialType: type,
          startAsAppointment: asAppointment,
        ),
      ),
    );
  }

  void _openDetail(BuildContext context, WidgetRef ref, CareEntry entry) {
    unawaited(_openDetailAndHandleResult(context, ref, entry));
  }

  Future<void> _openDetailAndHandleResult(
    BuildContext context,
    WidgetRef ref,
    CareEntry entry,
  ) async {
    final result = await Navigator.of(context).push<CareEntryDetailResult>(
      petSlideRoute<CareEntryDetailResult>(
        pageBuilder: (_) => CareEntryDetailPage(entryId: entry.id),
      ),
    );
    if (!context.mounted || result != CareEntryDetailResult.duplicated) return;
    showFurballToast(
      context,
      message: ref
          .read(petArchiveCalendarMessagesProvider)
          .duplicateScheduleToast,
    );
  }
}

class _PetLine extends StatelessWidget {
  const _PetLine({required this.pet, required this.messages});

  final HomePet pet;
  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        PetRowAvatar(
          size: PetArchiveCalendarStyle.rowAvatar,
          asset: carePetAvatarAsset(pet),
          networkUrl: pet.avatarUrl,
          paw: pet.species == HomePetSpecies.unknown,
        ),
        const SizedBox(width: PetArchiveCalendarStyle.smallGap),
        Expanded(
          child: Text(
            pet.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PetTypography.cardTitle,
          ),
        ),
      ],
    );
  }
}

class _ModuleActions extends StatelessWidget {
  const _ModuleActions({
    required this.pet,
    required this.type,
    required this.messages,
  });

  final HomePet pet;
  final CareEntryType type;
  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: PetFlatButton(
            label: messages.recordOne,
            onTap: () => Navigator.of(context).push<void>(
              petSlideRoute<void>(
                pageBuilder: (_) => CareEntryFormPage(
                  petId: pet.petId,
                  initialType: type,
                  startAsAppointment: false,
                ),
              ),
            ),
            expand: true,
            height: PetArchiveCalendarStyle.touchTarget,
          ),
        ),
        const SizedBox(width: PetArchiveCalendarStyle.smallGap),
        Expanded(
          child: PetFlatButton(
            label: messages.bookOne,
            onTap: () => Navigator.of(context).push<void>(
              petSlideRoute<void>(
                pageBuilder: (_) => CareEntryFormPage(
                  petId: pet.petId,
                  initialType: type,
                  startAsAppointment: true,
                ),
              ),
            ),
            tone: PetFlatButtonTone.secondary,
            expand: true,
            height: PetArchiveCalendarStyle.touchTarget,
          ),
        ),
      ],
    );
  }
}

class _WeightSummary extends StatelessWidget {
  const _WeightSummary({required this.entries, required this.messages});

  final List<CareEntry> entries;
  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context) {
    final latest = entries.last;
    final latestValue = latest.details.weightKg;
    if (latestValue == null) return const SizedBox.shrink();
    final previous = entries.length > 1 ? entries[entries.length - 2] : null;
    final previousValue = previous?.details.weightKg;
    final date = latest.actualDate ?? latest.plannedDate;
    return Container(
      padding: PetArchiveCalendarStyle.cardPadding,
      decoration: PetArchiveCalendarStyle.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(messages.latestLabel, style: PetTypography.caption),
          const SizedBox(height: PetArchiveCalendarStyle.tightGap),
          Text(
            messages.weightValue(latestValue),
            style: PetTypography.numberLarge,
          ),
          const SizedBox(height: PetArchiveCalendarStyle.smallGap),
          Wrap(
            spacing: PetArchiveCalendarStyle.smallGap,
            runSpacing: PetArchiveCalendarStyle.tightGap,
            children: [
              if (date != null)
                Text(messages.dateFull(date), style: PetTypography.caption),
              Text(
                previousValue == null
                    ? messages.weightFirstRecord
                    : messages.weightDelta(latestValue - previousValue),
                style: PetTypography.caption.copyWith(
                  color: PetColors.textSecondary,
                  fontWeight: PetTextWeight.medium,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
