import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/pet_archive_calendar_providers.dart';
import '../home/home_models.dart';
import '../pet_archive_calendar/care_archive_messages.dart';
import '../pet_archive_calendar/care_archive_models.dart';
import '../pet_archive_calendar/care_archive_queries.dart';
import '../pet_archive_calendar/widgets/care_overview_cards.dart';
import '../pet_archive_calendar/widgets/care_page_widgets.dart';
import '../pet_archive_calendar/widgets/pet_archive_detail_frame.dart';
import '../pet_archive_calendar/widgets/pet_identity_card.dart';
import '../theme/pet_archive_calendar_tokens.dart';
import '../theme/pet_page_transitions.dart';
import '../widgets/furball_toast.dart';
import 'care_entry_form_page.dart';
import 'care_module_page.dart';
import 'pet_identity_detail_page.dart';

/// 宠物档案：当前宠物身份证 → 健康信息（体重 + 疫苗 / 驱虫 / 就医 / 用药）。
class PetArchivePage extends ConsumerWidget {
  const PetArchivePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final homeMessages = ref.watch(homeMessagesProvider);
    final pet = ref.watch(careCurrentPetProvider);
    final state = ref.watch(careArchiveProvider);
    final today = ref.watch(careTodayProvider);
    final Widget body;
    if (pet == null) {
      body = const _ArchiveNoPetBody();
    } else if (state.phase == CareArchivePhase.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (state.phase == CareArchivePhase.error) {
      body = _ArchiveLoadError(
        messages: messages,
        onRetry: () => ref.read(careArchiveProvider.notifier).retry(),
      );
    } else {
      final data = state.value;
      final weight = latestWeightEntry(data.entries, pet.petId);
      body = _ArchiveBody(pet: pet, data: data, today: today, weight: weight);
    }
    return PetArchiveDetailFrame(
      title: messages.archiveTitle,
      messages: homeMessages,
      child: body,
    );
  }
}

class _ArchiveNoPetBody extends StatelessWidget {
  const _ArchiveNoPetBody();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(
        top: PetArchiveCalendarStyle.smallGap,
        bottom: PetArchiveCalendarStyle.blockGap,
      ),
      children: const <Widget>[CareNoPetView()],
    );
  }
}

class _ArchiveLoadError extends StatelessWidget {
  const _ArchiveLoadError({required this.messages, required this.onRetry});

  final PetArchiveCalendarMessages messages;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: PetArchiveCalendarStyle.pagePadding,
      child: CareEmptyState(
        icon: LucideIcons.circleAlert,
        title: messages.loadFailed,
        actionLabel: messages.retry,
        onAction: onRetry,
      ),
    );
  }
}

class _ArchiveBody extends ConsumerWidget {
  const _ArchiveBody({
    required this.pet,
    required this.data,
    required this.today,
    required this.weight,
  });

  final HomePet pet;
  final CareArchiveData data;
  final DateTime today;
  final CareEntry? weight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final neuter = data.neuters[pet.petId] ?? PetNeuterInfo.unknown;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        PetArchiveVisuals.archivePageGutter,
        PetArchiveCalendarStyle.smallGap,
        PetArchiveVisuals.archivePageGutter,
        bottom + PetArchiveCalendarStyle.sectionGap,
      ),
      children: <Widget>[
        PetIdentityCard(
          pet: pet,
          messages: messages,
          neuter: neuter,
          today: today,
          onOpenDetails: () => _openIdentity(context),
        ),
        const SizedBox(height: PetArchiveCalendarStyle.blockGap),
        Semantics(
          header: true,
          child: Text(
            messages.healthInfoTitle,
            style: PetArchiveVisuals.healthSectionTitleStyle,
          ),
        ),
        const SizedBox(height: PetArchiveVisuals.healthSectionGap),
        CareWeightOverviewCard(
          pet: pet,
          latest: weight,
          messages: messages,
          onTap: () {
            unawaited(_openModule(context, CareEntryType.weight, messages));
          },
        ),
        const SizedBox(height: PetArchiveVisuals.healthCardGap),
        _CareOverviewGrid(
          petId: pet.petId,
          data: data,
          messages: messages,
          onOpen: (CareEntryType type) {
            unawaited(_openModule(context, type, messages));
          },
          onAdd: (CareEntryType type) {
            unawaited(_openRecordForm(context, type, messages));
          },
        ),
      ],
    );
  }

  void _openIdentity(BuildContext context) {
    Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => PetIdentityDetailPage(petId: pet.petId),
      ),
    );
  }

  Future<void> _openModule(
    BuildContext context,
    CareEntryType type,
    PetArchiveCalendarMessages messages,
  ) async {
    final result = await Navigator.of(context).push<bool>(
      petSlideRoute<bool>(
        pageBuilder: (_) => CareModulePage(petId: pet.petId, type: type),
      ),
    );
    if (!context.mounted || result != true) return;
    showFurballToast(context, message: messages.publishSuccess);
  }

  Future<void> _openRecordForm(
    BuildContext context,
    CareEntryType type,
    PetArchiveCalendarMessages messages,
  ) async {
    final result = await Navigator.of(context).push<bool>(
      petSlideRoute<bool>(
        pageBuilder: (_) => type == CareEntryType.weight
            ? CareEntryFormPage(petId: pet.petId, initialType: type)
            : CareModulePage(petId: pet.petId, type: type),
      ),
    );
    if (!context.mounted || result != true) return;
    showFurballToast(context, message: messages.publishSuccess);
  }
}

class _CareOverviewGrid extends StatelessWidget {
  const _CareOverviewGrid({
    required this.petId,
    required this.data,
    required this.messages,
    required this.onOpen,
    required this.onAdd,
  });

  final String petId;
  final CareArchiveData data;
  final PetArchiveCalendarMessages messages;
  final ValueChanged<CareEntryType> onOpen;
  final ValueChanged<CareEntryType> onAdd;

  static const List<CareEntryType> _types = <CareEntryType>[
    CareEntryType.vaccine,
    CareEntryType.deworming,
    CareEntryType.medical,
    CareEntryType.medication,
  ];

  Widget _card(CareEntryType type) {
    return CareModuleOverviewCard(
      petId: petId,
      type: type,
      data: data,
      messages: messages,
      onOpen: () => onOpen(type),
      onAdd: () => onAdd(type),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cards = _types.map(_card).toList(growable: false);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        if (textScale > PetArchiveVisuals.healthGridTextScaleBreakpoint ||
            constraints.maxWidth <
                PetArchiveVisuals.healthGridTwoColumnMinWidth) {
          return Column(
            children: <Widget>[
              for (var index = 0; index < cards.length; index++) ...<Widget>[
                if (index > 0)
                  const SizedBox(height: PetArchiveVisuals.healthCardGap),
                cards[index],
              ],
            ],
          );
        }
        Widget row(int first, int second) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: cards[first]),
                const SizedBox(width: PetArchiveVisuals.healthCardGap),
                Expanded(child: cards[second]),
              ],
            ),
          );
        }

        return Column(
          children: <Widget>[
            row(0, 1),
            const SizedBox(height: PetArchiveVisuals.healthCardGap),
            row(2, 3),
          ],
        );
      },
    );
  }
}
