import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/pet_archive_calendar_providers.dart';
import '../home/home_messages.dart';
import '../pet_archive_calendar/care_archive_messages.dart';
import '../pet_archive_calendar/care_archive_models.dart';
import '../pet_archive_calendar/care_archive_queries.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'pet_chevron.dart';
import 'pet_pressable.dart';

/// 一周日期格的尺寸与状态点。
const double _weekCellHeight = PetSizes.controlLarge + PetSpacing.s3;
const double _weekDotSize = 4;
const double _statusDotSize = 6;
const double _statusMinHeight = 16;

/// 卡片内容区宽度低于该值时，右侧插画使用紧凑档。
const double _compactCardContentWidth = 280;

/// 右侧插画素材（531×384）的宽高比。
const double _illustrationAspectRatio = 531 / 384;

/// 首页「指尖时光」入口卡。
///
/// 标题下是一周日期：今天高亮，有照护记录的日期下方加一个小圆点；再根据当前宠物
/// 今天/下一件的照护数据给一行状态。标题与说明右侧是书写黑猫插画，周历与状态行
/// 占满整宽。整卡仍然只进入现有照护日历页。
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
    final archiveState = ref.watch(careArchiveProvider);
    final currentPet = ref.watch(careCurrentPetProvider);
    final archive = archiveState.phase == CareArchivePhase.ready
        ? archiveState.value
        : null;
    final petId = currentPet?.petId;

    final weekStart = DateTime(
      today.year,
      today.month,
      today.day - (today.weekday - 1),
    );
    final weekDays = List<DateTime>.generate(
      7,
      (index) =>
          DateTime(weekStart.year, weekStart.month, weekStart.day + index),
    );
    final markedDays = <bool>[
      for (final day in weekDays)
        archive != null &&
            petId != null &&
            calendarDayMarks(archive.entries, petId: petId, day: day).completed,
    ];

    String? status;
    if (archive != null && petId != null) {
      final todayRecords = entriesOnDay(
        archive.entries,
        petId: petId,
        day: today,
        filter: CareCalendarFilter.records,
      ).length;
      if (todayRecords > 0) {
        status = messages.fingertipRecordsToday(todayRecords);
      } else {
        final todayPlans = entriesOnDay(
          archive.entries,
          petId: petId,
          day: today,
          filter: CareCalendarFilter.plans,
        ).length;
        if (todayPlans > 0) {
          status = messages.fingertipPlansToday(todayPlans);
        } else {
          final upcoming = upcomingAppointments(
            archive.entries,
            petId: petId,
            today: today,
            limit: 1,
          );
          if (upcoming.isNotEmpty) {
            final nextDate = upcoming.first.plannedDate!;
            final dateLabel = nextDate.year == today.year
                ? calendarMessages.dateShort(nextDate)
                : calendarMessages.dateShortWithYear(nextDate);
            status = messages.fingertipNext(dateLabel);
          } else {
            status = messages.fingertipEmpty;
          }
        }
      }
    }

    return PetPressable(
      key: const ValueKey('home-fingertip-moments-card'),
      onTap: onTap,
      borderRadius: PetRadius.card,
      semanticLabel: messages.fingertipMomentsSemantic,
      feedback: PetPressFeedback.subtle,
      clip: false,
      child: Container(
        decoration: PetCardDecoration.surface(),
        padding: const EdgeInsets.all(PetSpacing.s4),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final illustrationHeight =
                constraints.maxWidth < _compactCardContentWidth
                ? PetImageSize.card
                : PetImageSize.illustration;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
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
                            style: PetTypography.caption.copyWith(
                              color: PetColors.homeEntryCardCaption,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: PetSpacing.s2),
                    _FingertipMomentsIllustration(height: illustrationHeight),
                  ],
                ),
                const SizedBox(height: PetSpacing.s3),
                _WeekStrip(
                  days: weekDays,
                  today: today,
                  markedDays: markedDays,
                  messages: calendarMessages,
                ),
                const SizedBox(height: PetSpacing.s2),
                Row(
                  children: [
                    Expanded(child: _FingertipStatus(text: status)),
                    const SizedBox(width: PetSpacing.s2),
                    const ExcludeSemantics(
                      child: PetChevron(
                        height: 16,
                        color: PetColors.homeEntryCardChevron,
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 右侧书写黑猫插画，按高度等比完整显示；只作装饰，语义由整卡承担。
class _FingertipMomentsIllustration extends StatelessWidget {
  const _FingertipMomentsIllustration({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      PetAssets.fingertipMomentsMascot,
      height: height,
      cacheWidth: (height * _illustrationAspectRatio * 4).round(),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
  }
}

/// 周一到周日的一周日期格。
///
/// 日期只是这张入口卡的时间提示，真正的月历与记录在照护日历页里；读屏由整卡的
/// 语义承担，本周小点不单独朗读。
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.days,
    required this.today,
    required this.markedDays,
    required this.messages,
  });

  final List<DateTime> days;
  final DateTime today;
  final List<bool> markedDays;
  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context) {
    final todayKey = localDayKey(today);
    return ExcludeSemantics(
      child: Row(
        children: [
          for (var index = 0; index < days.length; index++) ...[
            if (index > 0) const SizedBox(width: PetSpacing.s1),
            Expanded(
              child: _WeekDay(
                weekday: messages.weekdayHeader((index + 1) % 7),
                day: '${days[index].day}',
                isToday: localDayKey(days[index]) == todayKey,
                marked: markedDays[index],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WeekDay extends StatelessWidget {
  const _WeekDay({
    required this.weekday,
    required this.day,
    required this.isToday,
    required this.marked,
  });

  final String weekday;
  final String day;
  final bool isToday;
  final bool marked;

  @override
  Widget build(BuildContext context) {
    final weekdayStyle = PetTypography.label.copyWith(
      color: isToday
          ? PetColors.onCoral.withValues(alpha: 0.9)
          : PetColors.textTertiary,
    );
    final dayStyle = PetTypography.body.copyWith(
      color: isToday ? PetColors.onCoral : PetColors.textSecondary,
      fontWeight: isToday ? PetTextWeight.heavy : PetTextWeight.bold,
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _weekCellHeight),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: PetSpacing.s2),
        decoration: isToday
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(PetRadius.sm),
                // 高亮格里有 12 / 14sp 文字，用深一档的品牌蓝保证白字对比度。
                color: PetColors.coralDeep,
                boxShadow: PetShadows.xs,
              )
            : null,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(weekday, maxLines: 1, style: weekdayStyle),
            const SizedBox(height: PetSpacing.s1),
            Text(day, maxLines: 1, style: dayStyle),
            if (marked) ...[
              const SizedBox(height: PetSpacing.s1),
              Container(
                width: _weekDotSize,
                height: _weekDotSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isToday ? PetColors.onCoral : PetColors.coral,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 今天有记录 / 今天有安排 / 下次 / 今天还没有记录；加载中不显示但保留行高。
class _FingertipStatus extends StatelessWidget {
  const _FingertipStatus({required this.text});

  final String? text;

  @override
  Widget build(BuildContext context) {
    final value = text;
    if (value == null) {
      return const SizedBox(height: _statusMinHeight);
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _statusMinHeight),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(top: PetSpacing.s1 / 2),
              child: Container(
                width: _statusDotSize,
                height: _statusDotSize,
                decoration: const BoxDecoration(
                  color: PetColors.coral,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          const SizedBox(width: PetSpacing.s1),
          Expanded(
            child: Text(
              value,
              style: PetTypography.label.copyWith(color: PetColors.coralDeep),
            ),
          ),
        ],
      ),
    );
  }
}
