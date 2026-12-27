import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/pet_archive_calendar_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../../widgets/pet_pressable.dart';
import '../care_archive_messages.dart';
import '../care_archive_models.dart';
import '../care_archive_queries.dart';
import '../care_calendar_day_meta.dart';
import 'care_rest_day_badge.dart';

/// 煤球小日子的月历：周日开头，按当月实际周数铺满整周，前后月补位日期灰显。
///
/// 日期下方固定展示农历日 / 节气 / 节日；当天用「今」和浅蓝圆框标记，有事项的日期
/// 在底部展示灰色圆点。所有宠物的事项一起显示。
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

  TextStyle _weekdayStyle(int index) {
    final isWeekend =
        index == 0 || index == PetArchiveCalendarStyle.daysPerWeek - 1;
    return PetArchiveCalendarStyle.calendarWeekdayStyle.copyWith(
      color: isWeekend ? PetColors.honey : PetColors.textTertiary,
    );
  }

  @override
  Widget build(BuildContext context) {
    final firstDay = DateTime(year, month);
    final leading = firstDay.weekday % PetArchiveCalendarStyle.daysPerWeek;
    final firstCell = DateTime(year, month, 1 - leading);
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final weekCount =
        (leading + daysInMonth + PetArchiveCalendarStyle.daysPerWeek - 1) ~/
        PetArchiveCalendarStyle.daysPerWeek;
    final textScaler = MediaQuery.textScalerOf(context);
    final headerHeight = math.max(
      PetArchiveCalendarStyle.monthViewHeaderHeight,
      textScaler.scale(PetArchiveCalendarStyle.calendarWeekdayFontSize) *
              PetTextHeight.single +
          PetArchiveCalendarStyle.smallGap,
    );
    final lunarHeight =
        textScaler.scale(PetArchiveCalendarStyle.calendarLunarFontSize) *
        PetTextHeight.single;
    final cellHeight = math.max(
      PetArchiveCalendarStyle.monthViewCellHeight,
      PetArchiveCalendarStyle.monthDateBadgeSize +
          PetArchiveCalendarStyle.tinyGap * 2 +
          lunarHeight +
          PetArchiveCalendarStyle.statusDot,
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
                          style: _weekdayStyle(index),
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
                    lunarHeight: lunarHeight,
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
    required this.lunarHeight,
    required this.displayedMonth,
    required this.selectedDay,
    required this.today,
    required this.entries,
    required this.messages,
    required this.onSelected,
  });

  final DateTime date;
  final double height;
  final double lunarHeight;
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
    final marks = calendarDayMarks(entries, day: date);
    final hasEntries = marks.planned || marks.completed;
    final meta = careCalendarDayMeta(date);
    final selectedFill = selected && !isToday;
    final foreground = selectedFill
        ? PetColors.onCoral
        : isToday
        ? PetColors.coralDeep
        : inDisplayedMonth
        ? PetColors.text
        : PetColors.textTertiary;
    final semanticDate = isToday
        ? '${messages.dayLabel(date, today)}，${messages.calendarDaySemantic(date, hasPlan: marks.planned, hasRecord: marks.completed, isRestDay: meta.isRestDay)}'
        : messages.calendarDaySemantic(
            date,
            hasPlan: marks.planned,
            hasRecord: marks.completed,
            isRestDay: meta.isRestDay,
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
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: PetArchiveCalendarStyle.monthDateBadgeSize,
                        height: PetArchiveCalendarStyle.monthDateBadgeSize,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selectedFill
                              ? PetColors.coral
                              : isToday
                              ? PetColors.coralSoft
                              : Colors.transparent,
                          shape: BoxShape.circle,
                          border: isToday
                              ? Border.all(
                                  color: PetColors.coralLine,
                                  width: PetArchiveCalendarStyle
                                      .calendarTodayBorderWidth,
                                )
                              : null,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isToday ? messages.todayMark : '${date.day}',
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            style: PetArchiveCalendarStyle.calendarDateStyle
                                .copyWith(
                                  color: foreground,
                                  fontWeight: isToday || selected
                                      ? PetTextWeight.heavy
                                      : PetTextWeight.medium,
                                ),
                          ),
                        ),
                      ),
                      if (meta.isRestDay)
                        Positioned(
                          top: PetArchiveCalendarStyle.calendarRestBadgeTop,
                          right: PetArchiveCalendarStyle.calendarRestBadgeRight,
                          child: CareRestDayBadge(mark: messages.restDayMark),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: PetArchiveCalendarStyle.tinyGap),
                SizedBox(
                  height: lunarHeight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      meta.label,
                      maxLines: 1,
                      style: PetArchiveCalendarStyle.calendarLunarStyle
                          .copyWith(
                            color: meta.emphasized && inDisplayedMonth
                                ? PetArchiveCalendarStyle.calendarMetaAccent
                                : PetColors.textTertiary,
                          ),
                    ),
                  ),
                ),
                const SizedBox(height: PetArchiveCalendarStyle.tinyGap),
                SizedBox(
                  height: PetArchiveCalendarStyle.statusDot,
                  child: hasEntries
                      ? Center(
                          child: Container(
                            width: PetArchiveCalendarStyle.statusDot,
                            height: PetArchiveCalendarStyle.statusDot,
                            decoration: const BoxDecoration(
                              color: PetColors.textTertiary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
