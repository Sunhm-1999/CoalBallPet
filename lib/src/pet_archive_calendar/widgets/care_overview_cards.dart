import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../home/home_models.dart';
import '../../theme/pet_archive_calendar_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../widgets/pet_pressable.dart';
import '../care_archive_messages.dart';
import '../care_archive_models.dart';
import '../care_archive_queries.dart';
import 'care_page_widgets.dart';

({Color soft, Color ink}) _typePalette(CareEntryType type) {
  return switch (type) {
    CareEntryType.vaccine => (
      soft: PetArchiveVisuals.vaccineSoft,
      ink: PetArchiveVisuals.vaccineInk,
    ),
    CareEntryType.deworming => (
      soft: PetArchiveVisuals.dewormingSoft,
      ink: PetArchiveVisuals.dewormingInk,
    ),
    CareEntryType.medical => (
      soft: PetArchiveVisuals.medicalSoft,
      ink: PetArchiveVisuals.medicalInk,
    ),
    CareEntryType.medication => (
      soft: PetArchiveVisuals.medicationSoft,
      ink: PetArchiveVisuals.medicationInk,
    ),
    CareEntryType.weight || CareEntryType.grooming || CareEntryType.other => (
      soft: PetArchiveVisuals.weightSoft,
      ink: PetArchiveVisuals.weightInk,
    ),
  };
}

class _TypeGlyph extends StatelessWidget {
  const _TypeGlyph({required this.type});

  final CareEntryType type;

  @override
  Widget build(BuildContext context) {
    final palette = _typePalette(type);
    return Container(
      width: PetArchiveVisuals.healthIconSize,
      height: PetArchiveVisuals.healthIconSize,
      decoration: BoxDecoration(color: palette.soft, shape: BoxShape.circle),
      child: Icon(
        careEntryTypeIcon(type),
        size: PetArchiveVisuals.healthIconGlyph,
        color: palette.ink,
      ),
    );
  }
}

/// 「健康信息」里通栏的体重卡。
class CareWeightOverviewCard extends StatelessWidget {
  const CareWeightOverviewCard({
    required this.pet,
    required this.latest,
    required this.messages,
    required this.onTap,
    super.key,
  });

  final HomePet pet;
  final CareEntry? latest;
  final PetArchiveCalendarMessages messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final latestKg = latest?.details.weightKg;
    final kg = latestKg ?? pet.weightKg;
    final valueLabel = kg == null
        ? messages.weightUnrecorded
        : messages.weightValue(kg);
    final String meta;
    if (latestKg != null) {
      final date = latest?.displayDate ?? latest?.updatedAt;
      meta = date == null
          ? messages.latestLabel
          : '${messages.latestLabel} · ${messages.dateShortWithYear(date)}';
    } else if (kg != null) {
      meta = messages.profileWeightTag;
    } else {
      meta = messages.noRecordsYet;
    }
    final title = messages.moduleTitle(CareEntryType.weight);
    return PetPressable(
      onTap: onTap,
      semanticLabel: '$title，$valueLabel，$meta',
      borderRadius: PetRadius.card,
      clip: false,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: PetArchiveVisuals.healthWeightMinHeight,
        ),
        padding: PetArchiveCalendarStyle.compactCardPadding,
        decoration: PetArchiveVisuals.healthCardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                const _TypeGlyph(type: CareEntryType.weight),
                const SizedBox(width: PetSpacing.s1),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PetArchiveVisuals.healthCardTitleStyle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: PetSpacing.s1),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                valueLabel,
                maxLines: 1,
                style: PetArchiveVisuals.healthWeightValueStyle,
              ),
            ),
            const SizedBox(height: PetArchiveVisuals.healthMetaGap),
            Text(
              meta,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: PetArchiveVisuals.healthMetaStyle,
            ),
          ],
        ),
      ),
    );
  }
}

/// 「健康信息」2×2 网格里的单类照护卡。
///
/// 整卡进入对应模块；右上角独立的加号只负责「记一笔」，避免整卡点击与加号
/// 互相抢手势。当前/下次摘要都从现有照护数据推导，不新增业务状态。
class CareModuleOverviewCard extends StatelessWidget {
  const CareModuleOverviewCard({
    required this.petId,
    required this.type,
    required this.data,
    required this.messages,
    required this.today,
    required this.onOpen,
    required this.onAdd,
    super.key,
  });

  final String petId;
  final CareEntryType type;
  final CareArchiveData data;
  final PetArchiveCalendarMessages messages;
  final DateTime today;
  final VoidCallback onOpen;
  final VoidCallback onAdd;

  String _summary(CareEntry entry) {
    final title = messages.entryTitle(entry).trim();
    final module = messages.moduleTitle(entry.type).trim();
    if (title.isEmpty) return module;
    if (title == module) return messages.stateLabel(entry.state);
    return title;
  }

  String _datedLabel(String label, DateTime? date) {
    if (date == null) return label;
    return '$label · ${messages.dateShortWithYear(date)}';
  }

  @override
  Widget build(BuildContext context) {
    final latest = latestCompletedHealthEntry(
      data.entries,
      petId: petId,
      type: type,
    );
    final next = nextPlannedForType(
      data.entries,
      petId: petId,
      type: type,
      today: today,
    );
    final summary = latest != null
        ? _summary(latest)
        : next != null
        ? _summary(next)
        : messages.noRecordsYet;
    final metaLines = <String>[];
    if (latest != null) {
      metaLines.add(
        _datedLabel(
          messages.latestLabel,
          latest.displayDate ?? latest.updatedAt,
        ),
      );
    }
    if (next != null) {
      final nextTitle = _summary(next);
      metaLines.add(
        _datedLabel(
          latest != null && nextTitle != summary
              ? '${messages.nextLabel} · $nextTitle'
              : messages.nextLabel,
          next.plannedDate ?? next.actualDate,
        ),
      );
    }
    if (latest == null && next == null) {
      metaLines.add(messages.noUpcomingAppointment);
    }

    final title = messages.moduleTitle(type);
    final cardSemantic = <String>[title, summary, ...metaLines].join('，');

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        PetPressable(
          onTap: onOpen,
          semanticLabel: cardSemantic,
          borderRadius: PetRadius.card,
          clip: false,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: PetArchiveVisuals.healthCardMinHeight,
            ),
            padding: PetArchiveCalendarStyle.compactCardPadding,
            decoration: PetArchiveVisuals.healthCardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    _TypeGlyph(type: type),
                    const SizedBox(width: PetSpacing.s1),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(
                          right: PetArchiveVisuals.healthAddContentReserve,
                        ),
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: Text(
                            title,
                            maxLines: 1,
                            softWrap: false,
                            style: PetArchiveVisuals.healthCardTitleStyle,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: PetSpacing.s1),
                Text(
                  summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PetArchiveVisuals.healthSummaryStyle,
                ),
                if (metaLines.isNotEmpty) ...<Widget>[
                  const SizedBox(height: PetArchiveVisuals.healthMetaGap),
                  for (
                    var index = 0;
                    index < metaLines.length;
                    index++
                  ) ...<Widget>[
                    if (index > 0)
                      const SizedBox(height: PetArchiveVisuals.healthMetaGap),
                    Text(
                      metaLines[index],
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PetArchiveVisuals.healthMetaStyle,
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        Positioned(
          top: PetArchiveVisuals.healthAddInset,
          right: PetArchiveVisuals.healthAddInset,
          child: _OverviewAddButton(
            semanticLabel: '${messages.recordOne} · $title',
            onTap: onAdd,
          ),
        ),
      ],
    );
  }
}

class _OverviewAddButton extends StatelessWidget {
  const _OverviewAddButton({required this.semanticLabel, required this.onTap});

  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      onTap: onTap,
      borderRadius: PetRadius.round,
      semanticLabel: semanticLabel,
      child: SizedBox.square(
        dimension: PetArchiveVisuals.healthAddTouchSize,
        child: Center(
          child: Container(
            width: PetArchiveVisuals.healthAddVisualSize,
            height: PetArchiveVisuals.healthAddVisualSize,
            decoration: const BoxDecoration(
              color: PetColors.surfaceMuted,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              LucideIcons.plus,
              size: PetArchiveVisuals.healthAddGlyphSize,
              color: PetColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
