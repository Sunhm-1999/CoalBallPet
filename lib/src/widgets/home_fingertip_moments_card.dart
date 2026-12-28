import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/pet_archive_calendar_providers.dart';
import '../home/home_messages.dart';
import '../pet_archive_calendar/care_archive_messages.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'pet_chevron.dart';
import 'pet_pressable.dart';

/// 首页「指尖时光」入口卡。
///
/// 原顶栏照护日历按钮收进这张整宽卡片：左侧是今天的迷你日历页，点击整卡仍进入
/// 现有照护日历页。日期随 [careTodayProvider] 午夜刷新，不在这里另起一套时钟。
class HomeFingertipMomentsCard extends ConsumerWidget {
  const HomeFingertipMomentsCard({
    required this.messages,
    required this.onTap,
    super.key,
  });

  final HomeMessageCatalog messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(careTodayProvider);
    final calendarMessages = ref.watch(petArchiveCalendarMessagesProvider);
    return PetPressable(
      key: const ValueKey('home-fingertip-moments-card'),
      onTap: onTap,
      borderRadius: PetRadius.card,
      semanticLabel: messages.fingertipMomentsSemantic,
      feedback: PetPressFeedback.subtle,
      clip: false,
      child: Container(
        decoration: PetCardDecoration.surface(),
        clipBehavior: Clip.antiAlias,
        padding: const EdgeInsets.all(PetSpacing.s4),
        child: Row(
          children: [
            _TodayCalendarPage(today: today, messages: calendarMessages),
            const SizedBox(width: PetSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    messages.fingertipMomentsTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: PetTypography.pageTitle,
                  ),
                  const SizedBox(height: PetSpacing.s1),
                  Text(
                    messages.fingertipMomentsSubtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: PetTypography.caption.copyWith(
                      color: PetColors.homeEntryCardCaption,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: PetSpacing.s2),
            ExcludeSemantics(
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: PetColors.homeEntryAskSoft,
                  shape: BoxShape.circle,
                ),
                child: const PetChevron(height: 14, color: PetColors.coralDeep),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TodayCalendarPage extends StatelessWidget {
  const _TodayCalendarPage({required this.today, required this.messages});

  final DateTime today;
  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 64,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: PetColors.surface,
          borderRadius: BorderRadius.circular(PetRadius.sm),
          border: Border.all(color: PetColors.homeEntryAskFieldBorder),
          boxShadow: PetShadows.xs,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 22,
              alignment: Alignment.center,
              color: PetColors.coralDeep,
              child: Text(
                messages.monthShort(today),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PetTypography.micro.copyWith(
                  color: PetColors.onCoral,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: PetSpacing.s1),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${today.day}',
                    style: PetTypography.numberLarge.copyWith(
                      color: PetColors.coralDeep,
                    ),
                  ),
                  const SizedBox(height: PetSpacing.s1),
                  Text(
                    messages.weekdayShort(today.weekday - 1),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PetTypography.micro.copyWith(
                      color: PetColors.homeEntryCardCaption,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
