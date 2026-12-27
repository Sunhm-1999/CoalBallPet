import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/pet_archive_calendar_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../../widgets/pet_pressable.dart';
import '../care_archive_messages.dart';
import '../care_archive_models.dart';
import '../care_archive_queries.dart';

/// 煤球小日子的月历：周一开头，按当月实际周数铺满整周，前后月补位日期灰显。
///
/// 所有宠物的事项一起显示；每格最多显示两条事项标题，多余用「+N」收尾。没有事项
/// 的月份保持单行日期格的紧凑高度，让展开后的空态落在月历下方，而不是被月历挤出首屏。
class CareMonthGrid extends StatelessWidget {
  const CareMonthGrid({
    required this.year,
    required this.month,
    required this.selectedDay,
    required this.today,
    required this.entries,
    required this.messages,
    required this.onSelected,
    super.key,
  });

  final int year;
  final int month;
  final DateTime selectedDay;
  final DateTime today;
  final List<CareEntry> entries;
  final PetArchiveCalendarMessages messages;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final firstDay = DateTime(year, month);
    final leading = firstDay.weekday - DateTime.monday;
    final firstCell = DateTime(year, month, 1 - leading);
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final weekCount =
        (leading + daysInMonth + PetArchiveCalendarStyle.daysPerWeek - 1) ~/
        PetArchiveCalendarStyle.daysPerWeek;
    final textScaler = MediaQuery.textScalerOf(context);
    final headerHeight = math.max(
      PetArchiveCalendarStyle.monthViewHeaderHeight,
      textScaler.scale(PetTextSize.caption) * PetTextHeight.single +
          PetArchiveCalendarStyle.smallGap,
    );
    final eventHeight = math.max(
      PetArchiveCalendarStyle.monthEventMinHeight,
      textScaler.scale(PetTextSize.micro) * PetTextHeight.single +
          PetArchiveCalendarStyle.tightGap,
    );
    var maxVisibleEntries = 0;
    for (var day = 1; day <= daysInMonth; day++) {
      final count = entriesOnDay(
        entries,
        day: DateTime(year, month, day),
      ).length;
      maxVisibleEntries = math.max(maxVisibleEntries, math.min(count, 2));
    }
    final cellHeight = math.max(
      PetArchiveCalendarStyle.monthViewCellHeight,
      PetArchiveCalendarStyle.monthDateBadgeSize +
          PetArchiveCalendarStyle.tinyGap * 3 +
          eventHeight * maxVisibleEntries,
    );
    return Column(
      children: [
        ExcludeSemantics(
          child: SizedBox(
            height: headerHeight,
            child: Row(
              children: [
                for (
                  var index = 0;
                  index < PetArchiveCalendarStyle.daysPerWeek;
                  index++
                )
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          messages.weekdayHeader(index),
                          style: PetTypography.caption.copyWith(
                            color: PetColors.textTertiary,
                            fontWeight: PetTextWeight.medium,
                            height: PetTextHeight.single,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        for (var week = 0; week < weekCount; week++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (
                var weekday = 0;
                weekday < PetArchiveCalendarStyle.daysPerWeek;
                weekday++
              )
                Expanded(
                  child: _MonthDayCell(
                    date: DateTime(
                      firstCell.year,
                      firstCell.month,
                      firstCell.day +
                          week * PetArchiveCalendarStyle.daysPerWeek +
                          weekday,
                    ),
                    height: cellHeight,
                    eventHeight: eventHeight,
                    displayedMonth: firstDay,
                    selectedDay: selectedDay,
                    today: today,
                    entries: entries,
                    messages: messages,
                    onSelected: onSelected,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _MonthDayCell extends StatelessWidget {
  const _MonthDayCell({
    required this.date,
    required this.height,
    required this.eventHeight,
    required this.displayedMonth,
    required this.selectedDay,
    required this.today,
    required this.entries,
    required this.messages,
    required this.onSelected,
  });

  final DateTime date;
  final double height;
  final double eventHeight;
  final DateTime displayedMonth;
  final DateTime selectedDay;
  final DateTime today;
  final List<CareEntry> entries;
  final PetArchiveCalendarMessages messages;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final selected = isSameLocalDay(date, selectedDay);
    final isToday = isSameLocalDay(date, today);
    final inDisplayedMonth =
        date.year == displayedMonth.year && date.month == displayedMonth.month;
    final dayEntries = entriesOnDay(entries, day: date);
    final hasPlan = dayEntries.any((entry) => entry.isPlanned);
    final hasRecord = dayEntries.any((entry) => entry.isCompleted);
    final visibleEntries = dayEntries.length > 2
        ? dayEntries.take(1).toList()
        : dayEntries.take(2).toList();
    final hiddenCount = dayEntries.length - visibleEntries.length;
    final foreground = selected
        ? PetColors.onCoral
        : isToday
        ? PetColors.coralDeep
        : inDisplayedMonth
        ? PetColors.text
        : PetColors.textTertiary;
    final semanticDate = isToday
        ? '${messages.dayLabel(date, today)}，${messages.calendarDaySemantic(date, hasPlan: hasPlan, hasRecord: hasRecord)}'
        : messages.calendarDaySemantic(
            date,
            hasPlan: hasPlan,
            hasRecord: hasRecord,
          );
    return Semantics(
      button: true,
      selected: selected,
      label: semanticDate,
      child: PetPressable(
        onTap: () => onSelected(date),
        borderRadius: PetRadius.xs2,
        feedback: PetPressFeedback.subtle,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: PetArchiveCalendarStyle.monthCellPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: PetArchiveCalendarStyle.monthDateBadgeSize,
                    height: PetArchiveCalendarStyle.monthDateBadgeSize,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected
                          ? PetColors.coralDeep
                          : isToday
                          ? PetColors.peach
                          : Colors.transparent,
                      shape: BoxShape.circle,
                      border: isToday && !selected
                          ? Border.all(color: PetColors.coralLine)
                          : null,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${date.day}',
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: PetTypography.caption.copyWith(
                          color: foreground,
                          fontWeight: selected || isToday
                              ? PetTextWeight.heavy
                              : PetTextWeight.regular,
                          height: PetTextHeight.single,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: PetArchiveCalendarStyle.tinyGap),
                if (inDisplayedMonth)
                  for (final entry in visibleEntries)
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: PetArchiveCalendarStyle.tinyGap,
                      ),
                      child: _MonthEventPill(
                        entry: entry,
                        title: messages.entryTitle(entry),
                        height: eventHeight,
                      ),
                    ),
                if (inDisplayedMonth && hiddenCount > 0)
                  Container(
                    height: eventHeight,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(
                      horizontal: PetSpacing.s1,
                    ),
                    decoration: BoxDecoration(
                      color: PetColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(
                        PetArchiveCalendarStyle.monthEventRadius,
                      ),
                    ),
                    child: Text(
                      '+$hiddenCount',
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: PetTypography.caption.copyWith(
                        color: PetColors.textSecondary,
                        fontSize: PetTextSize.micro,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthEventPill extends StatelessWidget {
  const _MonthEventPill({
    required this.entry,
    required this.title,
    required this.height,
  });

  final CareEntry entry;
  final String title;
  final double height;

  @override
  Widget build(BuildContext context) {
    final planned = entry.isPlanned;
    return Container(
      height: height,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s1),
      decoration: BoxDecoration(
        color: planned ? PetColors.peach : PetColors.successSoft,
        borderRadius: BorderRadius.circular(
          PetArchiveCalendarStyle.monthEventRadius,
        ),
      ),
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: PetTypography.caption.copyWith(
          color: planned ? PetColors.coralDeep : PetColors.success,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.single,
          fontWeight: PetTextWeight.medium,
        ),
      ),
    );
  }
}
