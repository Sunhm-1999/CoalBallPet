import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/pet_archive_calendar_providers.dart';
import '../pet_archive_calendar/care_archive_actions.dart';
import '../theme/pet_archive_calendar_tokens.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'pet_pressable.dart';

/// 毛球小屋上的两个同级常驻入口：宠物档案 / 照护日历（同尺寸、同视觉权重）。
class HomeArchiveCalendarEntries extends ConsumerWidget {
  const HomeArchiveCalendarEntries({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _HomeCareEntryCard(
              icon: LucideIcons.idCard,
              iconColor: PetColors.coralDeep,
              iconBackground: PetColors.peach,
              title: messages.archiveEntryTitle,
              hint: messages.archiveEntryHint,
              semanticLabel:
                  '${messages.archiveEntryTitle}，${messages.archiveEntryHint}',
              onTap: () => openPetArchivePage(context),
            ),
          ),
          const SizedBox(width: PetArchiveCalendarStyle.smallGap),
          Expanded(
            child: _HomeCareEntryCard(
              icon: LucideIcons.calendar,
              iconColor: PetColors.info,
              iconBackground: PetColors.infoSoft,
              title: messages.calendarEntryTitle,
              hint: messages.calendarEntryHint,
              semanticLabel:
                  '${messages.calendarEntryTitle}，${messages.calendarEntryHint}',
              onTap: () => openCareCalendarPage(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeCareEntryCard extends StatelessWidget {
  const _HomeCareEntryCard({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.title,
    required this.hint,
    required this.semanticLabel,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String title;
  final String hint;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetArchiveCalendarStyle.cardRadius,
        clip: false,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.entryCardHeight,
          ),
          padding: PetArchiveCalendarStyle.compactCardPadding,
          decoration: PetArchiveCalendarStyle.cardDecoration(shadow: true),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: PetArchiveCalendarStyle.tileAvatar,
                height: PetArchiveCalendarStyle.tileAvatar,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(PetRadius.sm),
                ),
                child: Icon(
                  icon,
                  size: PetArchiveCalendarStyle.icon,
                  color: iconColor,
                ),
              ),
              const SizedBox(height: PetArchiveCalendarStyle.smallGap),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: PetTypography.cardTitle,
              ),
              const SizedBox(height: PetArchiveCalendarStyle.tightGap),
              Text(
                hint,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: PetTypography.caption,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
