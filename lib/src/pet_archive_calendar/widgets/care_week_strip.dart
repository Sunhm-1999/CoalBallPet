import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/pet_archive_calendar_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../../widgets/pet_pressable.dart';
import '../care_archive_messages.dart';
import '../care_archive_models.dart';
import '../care_archive_queries.dart';

/// 煤球小日子默认视图的一周日期条：周一开头，7 列都可点。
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
      textScaler.scale(PetTextSize.caption) * PetTextHeight.single +
          textScaler.scale(PetTextSize.body) * PetTextHeight.single +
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
    final labelDate = isToday ? '${messages.dayLabel(date, today)}，' : '';
    final label =
        '$labelDate${messages.calendarDaySemantic(date, hasPlan: marks.planned, hasRecord: marks.completed)}';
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
                  messages.weekdayHeader(date.weekday - DateTime.monday),
                  maxLines: 1,
                  style: PetTypography.caption.copyWith(
                    color: selected || isToday
                        ? PetColors.coralDeep
                        : PetColors.textTertiary,
                    fontWeight: PetTextWeight.medium,
                    height: PetTextHeight.single,
                  ),
                ),
              ),
              const SizedBox(height: PetArchiveCalendarStyle.tinyGap),
              ExcludeSemantics(
                child: Container(
                  width: PetArchiveCalendarStyle.weekDateCircleSize,
                  height: PetArchiveCalendarStyle.weekDateCircleSize,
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
                      style: PetTypography.body.copyWith(
                        color: selected
                            ? PetColors.onCoral
                            : isToday
                            ? PetColors.coralDeep
                            : PetColors.text,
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
              SizedBox(
                height: PetArchiveCalendarStyle.statusDot,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (marks.completed)
                      const _WeekMark(color: PetColors.success, filled: true),
                    if (marks.completed && marks.planned)
                      const SizedBox(width: PetArchiveCalendarStyle.markGap),
                    if (marks.planned)
                      const _WeekMark(color: PetColors.coral, filled: false),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeekMark extends StatelessWidget {
  const _WeekMark({required this.color, required this.filled});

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
