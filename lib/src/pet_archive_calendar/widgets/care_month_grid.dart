import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/pet_archive_calendar_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../../widgets/pet_pressable.dart';
import '../care_archive_messages.dart';
import '../care_archive_models.dart';
import '../care_archive_queries.dart';

/// 月历网格：周一开头；预约用空心圆点、记录用实心圆点；选中日有明显边界。
class CareMonthGrid extends StatelessWidget {
  const CareMonthGrid({
    required this.year,
    required this.month,
    required this.selectedDay,
    required this.today,
    required this.entries,
    required this.petId,
    required this.messages,
    required this.onSelected,
    super.key,
  });

  final int year;
  final int month;
  final DateTime selectedDay;
  final DateTime today;
  final List<CareEntry> entries;
  final String petId;
  final PetArchiveCalendarMessages messages;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final cellHeight = math.max(
      PetArchiveCalendarStyle.monthCellExtent,
      textScaler.scale(PetTextSize.body) + PetSpacing.s5,
    );
    final headerHeight = math.max(
      PetArchiveCalendarStyle.monthWeekHeaderExtent,
      textScaler.scale(PetTextSize.caption) + PetSpacing.s3,
    );
    final firstWeekday = DateTime(year, month, 1).weekday - DateTime.monday;
    final totalDays = daysInMonth(year, month);
    final cells = <DateTime?>[
      for (var index = 0; index < firstWeekday; index++) null,
      for (var day = 1; day <= totalDays; day++) DateTime(year, month, day),
    ];
    final weekCount = (cells.length / PetArchiveCalendarStyle.daysPerWeek)
        .ceil();
    // 每个星期行固定取 7 格，月末不足一整周时补上空白占位。
    cells.addAll(
      List<DateTime?>.filled(
        weekCount * PetArchiveCalendarStyle.daysPerWeek - cells.length,
        null,
      ),
    );
    return Column(
      children: [
        Row(
          children: [
            for (
              var index = 0;
              index < PetArchiveCalendarStyle.daysPerWeek;
              index++
            )
              Expanded(
                child: SizedBox(
                  height: headerHeight,
                  child: Center(
                    child: Text(
                      messages.weekdayHeader(index),
                      style: PetTypography.caption.copyWith(
                        color: PetColors.textTertiary,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: PetArchiveCalendarStyle.monthGridTopGap),
        for (var week = 0; week < weekCount; week++)
          Row(
            children: [
              for (
                var weekday = 0;
                weekday < PetArchiveCalendarStyle.daysPerWeek;
                weekday++
              )
                Expanded(
                  child: _DayCell(
                    day:
                        cells[week * PetArchiveCalendarStyle.daysPerWeek +
                            weekday],
                    height: cellHeight,
                    selectedDay: selectedDay,
                    today: today,
                    entries: entries,
                    petId: petId,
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

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.height,
    required this.selectedDay,
    required this.today,
    required this.entries,
    required this.petId,
    required this.messages,
    required this.onSelected,
  });

  final DateTime? day;
  final double height;
  final DateTime selectedDay;
  final DateTime today;
  final List<CareEntry> entries;
  final String petId;
  final PetArchiveCalendarMessages messages;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final date = day;
    if (date == null) return SizedBox(height: height);
    final selected = isSameLocalDay(date, selectedDay);
    final isToday = isSameLocalDay(date, today);
    final marks = calendarDayMarks(entries, petId: petId, day: date);
    final foreground = selected
        ? PetColors.coralDeep
        : isToday
        ? PetColors.coral
        : PetColors.text;
    return Semantics(
      button: true,
      selected: selected,
      label: messages.calendarDaySemantic(
        date,
        hasPlan: marks.planned,
        hasRecord: marks.completed,
      ),
      child: PetPressable(
        onTap: () => onSelected(date),
        borderRadius: PetRadius.control,
        feedback: PetPressFeedback.subtle,
        child: SizedBox(
          height: height,
          child: Center(
            child: Container(
              width: PetArchiveCalendarStyle.monthCellExtent,
              height: PetArchiveCalendarStyle.monthCellExtent,
              decoration: BoxDecoration(
                color: selected ? PetColors.peach : Colors.transparent,
                borderRadius: BorderRadius.circular(PetRadius.sm),
                border: selected
                    ? Border.all(
                        color: PetColors.coral,
                        width: PetArchiveCalendarStyle.selectedCellBorderWidth,
                      )
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${date.day}',
                      style: PetTypography.body.copyWith(
                        color: foreground,
                        fontWeight: selected || isToday
                            ? PetTextWeight.heavy
                            : PetTextWeight.regular,
                        height: PetTextHeight.single,
                      ),
                    ),
                  ),
                  const SizedBox(height: PetArchiveCalendarStyle.markGap),
                  SizedBox(
                    height: PetArchiveCalendarStyle.statusDot,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (marks.completed)
                          const _CalendarDot(
                            color: PetColors.coral,
                            filled: true,
                          ),
                        if (marks.completed && marks.planned)
                          const SizedBox(
                            width: PetArchiveCalendarStyle.markGap,
                          ),
                        if (marks.planned)
                          const _CalendarDot(
                            color: PetColors.warning,
                            filled: false,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarDot extends StatelessWidget {
  const _CalendarDot({required this.color, required this.filled});

  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: PetArchiveCalendarStyle.statusDot,
      height: PetArchiveCalendarStyle.statusDot,
      decoration: BoxDecoration(
        color: filled ? color : Colors.transparent,
        shape: filled ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: filled
            ? null
            : BorderRadius.circular(PetArchiveCalendarStyle.markRadius),
        border: filled
            ? null
            : Border.all(
                color: color,
                width: PetArchiveCalendarStyle.markBorderWidth,
              ),
      ),
    );
  }
}
