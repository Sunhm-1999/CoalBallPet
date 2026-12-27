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

/// 煤球小日子默认视图的一周日期条：周日开头，7 列都可点。
class CareWeekStrip extends StatelessWidget {
  const CareWeekStrip({
    required this.weekStart,
    required this.selectedDay,
    required this.today,
    required this.entries,
    required this.messages,
    required this.onSelected,
    super.key,
  });

  final DateTime weekStart;
  final DateTime selectedDay;
  final DateTime today;
  final List<CareEntry> entries;
  final PetArchiveCalendarMessages messages;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final cellHeight = math.max(
      PetArchiveCalendarStyle.weekStripMinHeight,
      textScaler.scale(PetArchiveCalendarStyle.calendarWeekdayFontSize) *
              PetTextHeight.single +
          textScaler.scale(PetArchiveCalendarStyle.calendarLunarFontSize) *
              PetTextHeight.single +
          PetArchiveCalendarStyle.weekDateCircleSize +
          PetArchiveCalendarStyle.statusDot +
          PetArchiveCalendarStyle.tinyGap * 5,
    );
    return Row(
      children: [
        for (
          var index = 0;
          index < PetArchiveCalendarStyle.daysPerWeek;
          index++
        )
          Expanded(
            child: _WeekDayCell(
              date: weekStart.add(Duration(days: index)),
              height: cellHeight,
              selectedDay: selectedDay,
              today: today,
              entries: entries,
              messages: messages,
              onSelected: onSelected,
            ),
          ),
      ],
    );
  }
}

class _WeekDayCell extends StatelessWidget {
  const _WeekDayCell({
    required this.date,
    required this.height,
    required this.selectedDay,
    required this.today,
    required this.entries,
    required this.messages,
    required this.onSelected,
  });

  final DateTime date;
  final double height;
  final DateTime selectedDay;
  final DateTime today;
  final List<CareEntry> entries;
  final PetArchiveCalendarMessages messages;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final selected = isSameLocalDay(date, selectedDay);
    final isToday = isSameLocalDay(date, today);
    final marks = calendarDayMarks(entries, day: date);
    final hasEntries = marks.planned || marks.completed;
    final meta = careCalendarDayMeta(date);
    final selectedFill = selected && !isToday;
    final labelDate = isToday ? '${messages.dayLabel(date, today)}，' : '';
    final label =
        '$labelDate${messages.calendarDaySemantic(date, hasPlan: marks.planned, hasRecord: marks.completed, isRestDay: meta.isRestDay)}';
    final weekday = date.weekday % PetArchiveCalendarStyle.daysPerWeek;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: PetPressable(
        onTap: () => onSelected(date),
        borderRadius: PetRadius.control,
        feedback: PetPressFeedback.subtle,
        child: SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ExcludeSemantics(
                child: Text(
                  messages.weekdayHeader(weekday),
                  maxLines: 1,
                  style: PetArchiveCalendarStyle.calendarWeekdayStyle.copyWith(
                    color: weekday == 0 || weekday == 6
                        ? PetColors.honey
                        : PetColors.textTertiary,
                  ),
                ),
              ),
              const SizedBox(height: PetArchiveCalendarStyle.tinyGap),
              ExcludeSemantics(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: PetArchiveCalendarStyle.weekDateCircleSize,
                      height: PetArchiveCalendarStyle.weekDateCircleSize,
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
                                color: selectedFill
                                    ? PetColors.onCoral
                                    : isToday
                                    ? PetColors.coralDeep
                                    : PetColors.text,
                                fontWeight: selected || isToday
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
              ExcludeSemantics(
                child: SizedBox(
                  height:
                      MediaQuery.textScalerOf(
                        context,
                      ).scale(PetArchiveCalendarStyle.calendarLunarFontSize) *
                      PetTextHeight.single,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      meta.label,
                      maxLines: 1,
                      style: PetArchiveCalendarStyle.calendarLunarStyle
                          .copyWith(
                            color: meta.emphasized
                                ? PetArchiveCalendarStyle.calendarMetaAccent
                                : PetColors.textTertiary,
                          ),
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
    );
  }
}
